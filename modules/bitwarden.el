;;; bitwarden.el -*- lexical-binding: t; -*-
;; Generated from bitwarden.org -- do not edit.

(defun zen/bitwarden--call (&rest args)
  "Return the output of `zen/bitwarden-program' with ARGS, or stop with its error."
  (unless (executable-find zen/bitwarden-program)
    (user-error "Install %s first" zen/bitwarden-program))
  (let ((errors (make-temp-file "zen-bitwarden-"))
        (default-directory temporary-file-directory) ; Never on a remote host.
        (coding-system-for-read 'utf-8))
    (unwind-protect
        (with-temp-buffer
          (unless (eq 0 (apply #'call-process zen/bitwarden-program nil (list t errors) nil args))
            (user-error "%s" (with-temp-buffer
                               (insert-file-contents errors)
                               (string-trim (buffer-string)))))
          (string-remove-suffix "\n" (buffer-string)))
      (delete-file errors))))

(defun zen/bitwarden--open-p ()
  "Return non-nil if the vault is open.  It never asks for the password."
  (and (executable-find zen/bitwarden-program)
       (let ((default-directory temporary-file-directory))
         (eq 0 (call-process zen/bitwarden-program nil nil nil "unlocked")))))

(defun zen/bitwarden--entries ()
  "Return the logins of the vault, without their passwords."
  (seq-filter (lambda (entry) (equal (alist-get 'type entry) "Login"))
              (json-parse-string (zen/bitwarden--call "list" "--raw")
                                 :object-type 'alist :array-type 'list :null-object nil)))

(defun zen/bitwarden-open ()
  "Open the vault, asking for the master password outside Emacs."
  (interactive)
  (zen/bitwarden--call "unlock")
  ;; The searches made while it was locked found nothing, and Emacs remembers that.
  (when (fboundp 'auth-source-forget-all-cached) (auth-source-forget-all-cached))
  (message "The vault is open"))

(defun zen/bitwarden-lock ()
  "Lock the vault."
  (interactive)
  (zen/bitwarden--call "lock")
  (when (fboundp 'auth-source-forget-all-cached) (auth-source-forget-all-cached))
  (message "The vault is locked"))

(defun zen/bitwarden-sync ()
  "Bring the changes of the vault from the server."
  (interactive)
  (zen/bitwarden--call "sync")
  (when (fboundp 'auth-source-forget-all-cached) (auth-source-forget-all-cached))
  (message "The vault is up to date"))

(defvar zen/bitwarden--clipboard nil "Process that offers the copied secret.")

(defun zen/bitwarden--clipboard-free-p (&rest _)
  "Return non-nil unless the clipboard holds a secret copied here."
  (not (process-live-p zen/bitwarden--clipboard)))
(add-function :before-while interprogram-paste-function #'zen/bitwarden--clipboard-free-p)

(defun zen/bitwarden--copy-command ()
  "Return the program that offers its input to the clipboard until it stops."
  (cond ((and (getenv "WAYLAND_DISPLAY") (executable-find "wl-copy"))
         '("wl-copy" "--foreground" "--sensitive"))
        ((and (getenv "DISPLAY") (executable-find "xclip"))
         '("xclip" "-selection" "clipboard" "-quiet"))
        (t (user-error "Install wl-copy, or xclip on X"))))

(defun zen/bitwarden--copy (text what)
  "Offer TEXT, called WHAT in the message, for `zen/bitwarden-seconds'."
  (when (string-empty-p text) (user-error "This entry has no %s" what))
  (let ((command (zen/bitwarden--copy-command))
        (default-directory temporary-file-directory))
    (when (process-live-p zen/bitwarden--clipboard)
      (delete-process zen/bitwarden--clipboard))
    (let ((process (make-process :name "zen-bitwarden" :command command :noquery t
                                 :connection-type 'pipe :coding 'utf-8
                                 :filter #'ignore :sentinel #'ignore)))
      (setq zen/bitwarden--clipboard process)
      (process-send-string process text)
      (process-send-eof process)
      (run-at-time zen/bitwarden-seconds nil
                   (lambda () (when (process-live-p process) (delete-process process))))
      (message "Copied the %s for %d seconds" what zen/bitwarden-seconds))))

(defun zen/bitwarden--choose (prompt)
  "Ask for an entry with PROMPT, opening the vault if needed."
  (unless (zen/bitwarden--open-p) (zen/bitwarden-open))
  (let ((table (make-hash-table :test #'equal)))
    (dolist (entry (zen/bitwarden--entries))
      (let* ((name (alist-get 'name entry))
             (user (alist-get 'user entry))
             (title (if user (format "%s  %s" name (propertize user 'face 'shadow)) name))
             (key title)
             (count 1))
        ;; Two entries may have the same name and user.
        (while (gethash key table)
          (setq key (format "%s  <%d>" title (cl-incf count))))
        (puthash key entry table)))
    ;; With t as the history, the choice is not written to disk.
    (gethash (completing-read prompt table nil t nil t) table)))

(defun zen/bitwarden-password ()
  "Copy the password of an entry."
  (interactive)
  (let ((entry (zen/bitwarden--choose "Password of: ")))
    (zen/bitwarden--copy (zen/bitwarden--call "get" (alist-get 'id entry)) "password")))

(defun zen/bitwarden-user ()
  "Copy the user name of an entry."
  (interactive)
  (zen/bitwarden--copy (or (alist-get 'user (zen/bitwarden--choose "User of: ")) "") "user"))

(defun zen/bitwarden-code ()
  "Copy the code of the two-step login of an entry."
  (interactive)
  (let ((entry (zen/bitwarden--choose "Code of: ")))
    (zen/bitwarden--copy (zen/bitwarden--call "code" (alist-get 'id entry)) "code")))

(defun zen/bitwarden--hosts (entry)
  "Return the name and the hosts of the addresses of ENTRY, in lower case."
  (mapcar #'downcase
          (cons (alist-get 'name entry)
                (delq nil (mapcar (lambda (uri)
                                    (if (string-match-p "://" uri)
                                        (url-host (url-generic-parse-url uri))
                                      uri))
                                  (alist-get 'uris entry))))))

(cl-defun zen/bitwarden-search (&key host user port max &allow-other-keys)
  "Find the logins for HOST and USER, for `auth-source'.
PORT is returned as it came and MAX limits the results."
  ;; Without a host, or with t, it would offer the whole vault.
  (when-let* ((hosts (mapcar #'downcase (seq-filter #'stringp (ensure-list host))))
              ((zen/bitwarden--open-p)))
    (let ((users (unless (memq user '(nil t)) (ensure-list user))))
      (seq-take
       (mapcar
        (lambda (entry)
          (let ((id (alist-get 'id entry)))
            (list :host (seq-find (lambda (host) (member host (zen/bitwarden--hosts entry))) hosts)
                  :user (alist-get 'user entry)
                  :port (if (consp port) (car port) port)
                  ;; Asked for only when used, so the cache holds no password.
                  :secret (lambda () (zen/bitwarden--call "get" id)))))
        (seq-filter (lambda (entry)
                      (and (seq-intersection hosts (zen/bitwarden--hosts entry))
                           (or (null users) (member (alist-get 'user entry) users))))
                    (with-demoted-errors "Bitwarden: %S" (zen/bitwarden--entries))))
       (or max 1)))))

(with-eval-after-load 'auth-source
  (require 'url-parse)
  (add-to-list 'auth-source-backend-parser-functions
               (lambda (entry)
                 (when (eq entry 'zen/bitwarden)
                   (auth-source-backend :source "." :type 'bitwarden
                                        :search-function #'zen/bitwarden-search))))
  (add-to-list 'auth-sources 'zen/bitwarden t) ; Last: the others are asked first.
  (setq auth-source-save-behavior nil)) ; Never offer to write a password to disk.

(defvar-keymap zen/bitwarden-map
  :doc "Bitwarden."
  "p" #'zen/bitwarden-password
  "u" #'zen/bitwarden-user
  "c" #'zen/bitwarden-code
  "o" #'zen/bitwarden-open
  "l" #'zen/bitwarden-lock
  "s" #'zen/bitwarden-sync)

(zen/leader-group "B" "bitwarden" zen/bitwarden-map)
