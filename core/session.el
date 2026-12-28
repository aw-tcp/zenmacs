;;; session.el -*- lexical-binding: t; -*-
;; Generated from session.org -- do not edit.

(setq server-client-instructions nil) ; No "When done with this frame..." message.

(defun zen/restart ()
  "Save and restart Emacs, then open a window once it is back."
  (interactive)
  (save-some-buffers)
  (when (yes-or-no-p "Restart Emacs? ")
    (when (and (bound-and-true-p easysession--session-loaded)
               (zen/session-worth-saving-p))
      (easysession-save))
    (when (daemonp)
      ;; Runs outside Emacs and waits for the new server to answer.
      (call-process
       "setsid" nil 0 nil "sh" "-c"
       (concat "sleep 1; for i in $(seq 40); do emacsclient "
               (when (stringp (daemonp))
                 (concat "-s " (shell-quote-argument (daemonp)) " "))
               "-c -n && exit; sleep 0.25; done")))
    (kill-emacs nil t)))

(defun zen/first-frame ()
  "Mix the colors again once there is a graphical screen to ask about them.
Without one, Emacs rounds every color to what a terminal can show."
  (when (display-graphic-p)
    (remove-hook 'server-after-make-frame-hook #'zen/first-frame)
    ;; The daemon may have started before the desktop could answer.
    (when (eq zen/appearance 'auto) (zen/follow-appearance (zen/ask-appearance)))
    (zen/theme-extras)
    (zen/pulse-set-colors)))

(when (daemonp)
  (add-hook 'server-after-make-frame-hook #'zen/first-frame)
  (with-eval-after-load 'dashboard
    ;; Center the dashboard again when the window gets its real size.
    (add-hook 'window-size-change-functions #'dashboard-resize-on-hook 100))
  (setq initial-buffer-choice
        (lambda ()
          (dashboard-open)
          (get-buffer dashboard-buffer-name))))

(defvar zen/preload '(org org-agenda magit agent-shell helpful)
  "Packages still to be loaded while the daemon is idle.")

(defun zen/preload-next ()
  "Load the next package of `zen/preload', then wait for another pause."
  (when-let* ((library (pop zen/preload)))
    (with-demoted-errors "Preload: %S"
      (let ((inhibit-message t)) (require library nil t)))
    (when zen/preload
      (run-with-idle-timer (time-add (or (current-idle-time) 0) 1) nil
                           #'zen/preload-next))))

(when (daemonp)
  (add-hook 'elpaca-after-init-hook
            (lambda () (run-with-idle-timer 2 nil #'zen/preload-next))))

(use-package easysession
  :ensure t
  :demand t
  :custom
  (easysession-directory (locate-user-emacs-file "var/sessions/"))
  (easysession-save-interval 300)
  (easysession-quiet t)
  (easysession-save-mode-lighter nil)
  (easysession-setup-load-session-including-geometry nil) ; The compositor places windows.
  (easysession-frameset-restore-force-current-display (daemonp))
  ;; With every window closed the daemon saved a session without any, and restoring it
  ;; deleted the first window opened.  Neither save such a session nor delete windows.
  (easysession-save-mode-predicate #'zen/session-worth-saving-p)
  (easysession-frameset-restore-cleanup-frames nil)
  (easysession-setup-load-predicate
   (lambda () (and (display-graphic-p) (not (frame-parameter nil 'zen-capture)))))
  (easysession-exclude-modes '(with-editor-mode org-agenda-mode))
  :hook (easysession-after-load . zen/session-to-dashboard)
  :init
  (defvar zen/session-layout nil
    "Windows of the restored session, kept behind the dashboard.")

  (defun zen/session-worth-saving-p ()
    "Return non-nil unless this is a daemon without windows."
    (or (not (daemonp)) (seq-some #'display-graphic-p (frame-list))))

  (defun zen/session-to-dashboard ()
    "Keep the restored windows aside and show the dashboard."
    (setq zen/session-layout (current-window-configuration))
    (let ((ignore-window-parameters t))
      (delete-other-windows))
    (dashboard-open))

  (defun zen/session-restore ()
    "Bring back the windows of the last session."
    (interactive)
    (if (and zen/session-layout
             (eq (window-configuration-frame zen/session-layout) (selected-frame)))
        (set-window-configuration zen/session-layout)
      (user-error "No session to restore in this window")))
  :config
  (easysession-setup))

(defun zen/capturing-p ()
  "Return non-nil while an Org capture into this buffer is unfinished."
  (let ((base (current-buffer)))
    (seq-some (lambda (buffer)
                (and (eq (buffer-base-buffer buffer) base)
                     (with-current-buffer buffer (bound-and-true-p org-capture-mode))))
              (buffer-list))))

(defun zen/auto-save-p ()
  "Return non-nil if the current buffer may save itself."
  (and buffer-file-name
       (buffer-modified-p)
       (not buffer-read-only)
       (not (file-remote-p buffer-file-name))
       (file-writable-p buffer-file-name)
       (file-exists-p buffer-file-name)
       (verify-visited-file-modtime)
       (not (buffer-base-buffer))
       (not (zen/capturing-p))
       (not (bound-and-true-p with-editor-mode))
       (not (string-suffix-p ".gpg" buffer-file-name))
       (not (zen/config-source-p))))

(defun zen/auto-save (&rest _)
  "Save the files that changed, without reformatting them."
  (unless (or (active-minibuffer-window) (bound-and-true-p completion-in-region-mode))
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (zen/auto-save-p)
          (let ((inhibit-message t)
                (apheleia-format-after-save-in-progress t))
            (with-demoted-errors "Auto save: %S" (save-buffer))))))))

(defun zen/auto-save-on-blur ()
  "Save when no Emacs window has the focus."
  (unless (seq-some #'frame-focus-state (frame-list))
    (zen/auto-save)))

(add-function :after after-focus-change-function #'zen/auto-save-on-blur)
(add-hook 'window-selection-change-functions #'zen/auto-save)

(defun zen/config-source-p ()
  "Return non-nil if this buffer is an Org file of the configuration."
  (and buffer-file-name
       (string-suffix-p ".org" buffer-file-name)
       (seq-some (lambda (folder)
                   (file-equal-p (file-name-directory buffer-file-name)
                                 (locate-user-emacs-file folder)))
                 '("core/" "modules/"))))

(defun zen/open-config ()
  "Open the personal settings, read before everything."
  (interactive)
  (zen/open-personal zen/user-file "Settings, read before everything"
                     ";; The variables are in core/startup.org, under \"Personal settings\".
;; (setq zen/modules '(prog git org terminal)
;;       zen/font-size 18)
"))

(defun zen/open-personal-config ()
  "Open the personal configuration, read after everything."
  (interactive)
  (zen/open-personal (zen/personal-config-file) "Packages and keys, read after everything"
                     ";; (use-package rainbow-mode :ensure t)
;; (keymap-set zen/open-map \"x\" #'my-command)   ; SPC o x
"))

(defun zen/open-personal (file title text)
  "Open the personal FILE.  A new one starts with TITLE and TEXT."
  (make-directory (file-name-directory file) t)
  (find-file file)
  (when (and (not (file-exists-p file)) (= (buffer-size) 0))
    (insert (format ";;; %s --- %s -*- lexical-binding: t; -*-\n\n%s\n"
                    (file-name-nondirectory file) title text))))

(defun zen/tangle-config ()
  "Write the Lisp of the configuration file just saved."
  (when (zen/config-source-p)
    (require 'ob-tangle)
    (org-babel-tangle)))
(add-hook 'after-save-hook #'zen/tangle-config)

(use-package org
  :ensure nil
  :defer t
  :custom
  (org-src-content-indentation 0)
  (org-src-preserve-indentation t)
  (org-src-window-setup 'current-window))

(defun zen/personal-config-file ()
  "Return the personal configuration, next to `zen/user-file'."
  (expand-file-name "config.el" (file-name-directory zen/user-file)))

(when (file-readable-p (zen/personal-config-file))
  (elpaca-wait)
  (setq zen/distribution-packages (mapcar #'car (elpaca--queued)))
  (zen/load-personal (zen/personal-config-file)))
