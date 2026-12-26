;;; mail.el -*- lexical-binding: t; -*-
;; Generated from mail.org -- do not edit.

(defvar zen/mail-address
  (string-trim (shell-command-to-string "git config --global user.email"))
  "My address.")

(defvar zen/mail-user (car (split-string zen/mail-address "@"))
  "My user name in the mail server.")

(defun zen/mail-password ()
  "Store the mail password in the system keyring."
  (interactive)
  (unless zen/mail-service (user-error "Set `zen/mail-service' in %s" zen/user-file))
  (let ((password (read-passwd (format "Mail password for %s: " zen/mail-user) t)))
    (with-temp-buffer
      (insert password)
      (if (zerop (call-process-region (point-min) (point-max) "secret-tool" nil nil nil
                                      "store" (concat "--label=" zen/mail-service)
                                      "service" zen/mail-service "user" zen/mail-user))
          (message "Password stored")
        (user-error "The keyring refused the password")))
    (clear-string password)
    (auth-source-forget-all-cached)))

(cl-defun zen/keyring-search (&key host user &allow-other-keys)
  "Find the password of USER for the mail server at HOST in the keyring."
  (when (and zen/mail-service
             (member zen/mail-host (ensure-list host))
             (or (memq user '(nil t)) (member zen/mail-user (ensure-list user))))
    (let ((password (with-temp-buffer
                      (when (zerop (call-process "secret-tool" nil '(t nil) nil "lookup"
                                                 "service" zen/mail-service "user" zen/mail-user))
                        (buffer-string)))))
      (when (and password (not (string-empty-p password)))
        (list (list :host zen/mail-host :port (format "%s" zen/mail-port) :user zen/mail-user
                    :secret (lambda () password)))))))

;; The built-in keyring support stops at the first damaged item.
(with-eval-after-load 'auth-source
  (add-to-list 'auth-source-backend-parser-functions
               (lambda (entry)
                 (when (eq entry 'zen/keyring)
                   (auth-source-backend :source "." :type 'keyring
                                        :search-function #'zen/keyring-search))))
  (when zen/mail-service (add-to-list 'auth-sources 'zen/keyring))
  (setq auth-source-save-behavior nil)) ; Never offer to write a password to disk.

(use-package mu4e
  :ensure nil
  :load-path "/usr/share/emacs/site-lisp/mu4e"
  :if (and zen/mail-service (locate-file "mu" exec-path))
  :commands (mu4e mu4e-compose-new)
  :custom
  (mail-user-agent 'mu4e-user-agent)
  (user-mail-address zen/mail-address)
  (mu4e-get-mail-command zen/mail-fetch-command)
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
  (smtpmail-smtp-server zen/mail-host)
  (smtpmail-smtp-service zen/mail-port)
  (smtpmail-stream-type zen/mail-stream-type)
  (smtpmail-smtp-user zen/mail-user)
  (message-kill-buffer-on-exit t)
  ;; Privacy: no machine name and no tracking images.
  (message-user-fqdn (cadr (split-string zen/mail-address "@")))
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

(define-keymap :keymap zen/open-map
  "m" #'mu4e
  "w" #'mu4e-compose-new)
