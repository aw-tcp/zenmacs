;;; mail.el -*- lexical-binding: t; -*-
;; Generated from mail.org -- do not edit.

(defvar aw/mail-address
  (string-trim (shell-command-to-string "git config --global user.email"))
  "My address.")

(defvar aw/mail-user (car (split-string aw/mail-address "@"))
  "My user name in the mail server.")

(defun aw/mail-password ()
  "Store the mail password in the system keyring."
  (interactive)
  (unless aw/mail-service (user-error "Set `aw/mail-service' in %s" aw/user-file))
  (let ((password (read-passwd (format "Mail password for %s: " aw/mail-user) t)))
    (with-temp-buffer
      (insert password)
      (if (zerop (call-process-region (point-min) (point-max) "secret-tool" nil nil nil
                                      "store" (concat "--label=" aw/mail-service)
                                      "service" aw/mail-service "user" aw/mail-user))
          (message "Password stored")
        (user-error "The keyring refused the password")))
    (clear-string password)
    (auth-source-forget-all-cached)))

(cl-defun aw/keyring-search (&key host user &allow-other-keys)
  "Find the password of USER for the mail server at HOST in the keyring."
  (when (and aw/mail-service
             (member aw/mail-host (ensure-list host))
             (or (memq user '(nil t)) (member aw/mail-user (ensure-list user))))
    (let ((password (with-temp-buffer
                      (when (zerop (call-process "secret-tool" nil '(t nil) nil "lookup"
                                                 "service" aw/mail-service "user" aw/mail-user))
                        (buffer-string)))))
      (when (and password (not (string-empty-p password)))
        (list (list :host aw/mail-host :port (format "%s" aw/mail-port) :user aw/mail-user
                    :secret (lambda () password)))))))

;; The built-in keyring support stops at the first damaged item.
(with-eval-after-load 'auth-source
  (add-to-list 'auth-source-backend-parser-functions
               (lambda (entry)
                 (when (eq entry 'aw/keyring)
                   (auth-source-backend :source "." :type 'keyring
                                        :search-function #'aw/keyring-search))))
  (when aw/mail-service (add-to-list 'auth-sources 'aw/keyring))
  (setq auth-source-save-behavior nil)) ; Never offer to write a password to disk.

(use-package mu4e
  :ensure nil
  :load-path "/usr/share/emacs/site-lisp/mu4e"
  :if (and aw/mail-service (locate-file "mu" exec-path))
  :commands (mu4e mu4e-compose-new)
  :custom
  (mail-user-agent 'mu4e-user-agent)
  (user-mail-address aw/mail-address)
  (mu4e-get-mail-command aw/mail-fetch-command)
  (mu4e-update-interval 600)
  (mu4e-hide-index-messages t)
  (mu4e-notification-support t)
  (mu4e-attachment-dir "~/Downloads/")
  (mu4e-maildir-shortcuts '((:maildir "/inbox" :key ?i)
                            (:maildir "/sent" :key ?s)
                            (:maildir "/archive" :key ?a)
                            (:maildir "/drafts" :key ?d)))
  (mu4e-headers-fields '((:human-date . 12) (:flags . 6) (:from-or-to . 24) (:subject)))
  (mu4e-headers-date-format "%Y-%m-%d")
  (mu4e-read-option-use-builtin nil)
  (mu4e-completing-read-function #'completing-read)
  (mu4e-confirm-quit nil)
  ;; Sending.
  (message-send-mail-function #'smtpmail-send-it)
  (smtpmail-smtp-server aw/mail-host)
  (smtpmail-smtp-service aw/mail-port)
  (smtpmail-stream-type aw/mail-stream-type)
  (smtpmail-smtp-user aw/mail-user)
  (message-kill-buffer-on-exit t)
  ;; Privacy: no machine name and no tracking images.
  (message-user-fqdn (cadr (split-string aw/mail-address "@")))
  (gnus-blocked-images ".")
  :hook (mu4e-view-mode . olivetti-mode)
  :init
  (with-eval-after-load 'meow
    (add-to-list 'meow-mode-state-list '(mu4e-compose-mode . insert)))
  (with-eval-after-load 'mu4e-draft
    (setq mu4e-user-agent-string nil))) ; Do not tell which program I use.

(with-eval-after-load 'smtpmail
  (define-advice smtpmail-fqdn (:override () anonymous)
    "Greet the server without the name of this machine."
    "localhost"))

(with-eval-after-load 'message
  (define-advice message-make-date (:override (&optional now) utc)
    "Write the date in UTC, so messages do not tell the time zone."
    (let ((system-time-locale "C"))
      (format-time-string "%a, %d %b %Y %T +0000" now t))))

(define-keymap :keymap aw/open-map
  "m" #'mu4e
  "w" #'mu4e-compose-new)
