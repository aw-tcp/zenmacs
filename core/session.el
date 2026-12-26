;;; session.el -*- lexical-binding: t; -*-
;; Generated from session.org -- do not edit.

(setq server-client-instructions nil) ; No "When done with this frame..." message.

(defun aw/restart ()
  "Save and restart Emacs, then open a window once it is back."
  (interactive)
  (save-some-buffers)
  (when (yes-or-no-p "Restart Emacs? ")
    (when (bound-and-true-p easysession--session-loaded) (easysession-save))
    (when (daemonp)
      ;; Runs outside Emacs and waits for the new server to answer.
      (call-process
       "setsid" nil 0 nil "sh" "-c"
       (concat "sleep 1; for i in $(seq 40); do emacsclient "
               (when (stringp (daemonp))
                 (concat "-s " (shell-quote-argument (daemonp)) " "))
               "-c -n && exit; sleep 0.25; done")))
    (kill-emacs nil t)))

(defun aw/first-frame ()
  "Mix the colors again once there is a graphical screen to ask about them.
Without one, Emacs rounds every color to what a terminal can show."
  (when (display-graphic-p)
    (remove-hook 'server-after-make-frame-hook #'aw/first-frame)
    (aw/theme-extras)
    (aw/pulse-set-colors)))

(when (daemonp)
  (add-hook 'server-after-make-frame-hook #'aw/first-frame)
  (with-eval-after-load 'dashboard
    ;; Center the dashboard again when the window gets its real size.
    (add-hook 'window-size-change-functions #'dashboard-resize-on-hook 100))
  (setq initial-buffer-choice
        (lambda ()
          (dashboard-open)
          (get-buffer dashboard-buffer-name))))

(defvar aw/preload '(org org-agenda magit agent-shell helpful)
  "Packages still to be loaded while the daemon is idle.")

(defun aw/preload-next ()
  "Load the next package of `aw/preload', then wait for another pause."
  (when-let* ((library (pop aw/preload)))
    (with-demoted-errors "Preload: %S"
      (let ((inhibit-message t)) (require library nil t)))
    (when aw/preload
      (run-with-idle-timer (time-add (or (current-idle-time) 0) 1) nil
                           #'aw/preload-next))))

(when (daemonp)
  (add-hook 'elpaca-after-init-hook
            (lambda () (run-with-idle-timer 2 nil #'aw/preload-next))))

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
  (easysession-setup-load-predicate
   (lambda () (and (display-graphic-p) (not (frame-parameter nil 'aw-capture)))))
  (easysession-exclude-modes '(with-editor-mode org-agenda-mode))
  :hook (easysession-after-load . aw/session-to-dashboard)
  :init
  (defvar aw/session-layout nil
    "Windows of the restored session, kept behind the dashboard.")

  (defun aw/session-to-dashboard ()
    "Keep the restored windows aside and show the dashboard."
    (setq aw/session-layout (current-window-configuration))
    (let ((ignore-window-parameters t))
      (delete-other-windows))
    (dashboard-open))

  (defun aw/session-restore ()
    "Bring back the windows of the last session."
    (interactive)
    (if (and aw/session-layout
             (eq (window-configuration-frame aw/session-layout) (selected-frame)))
        (set-window-configuration aw/session-layout)
      (user-error "No session to restore in this window")))
  :config
  (easysession-setup))

(defun aw/capturing-p ()
  "Return non-nil while an Org capture into this buffer is unfinished."
  (let ((base (current-buffer)))
    (seq-some (lambda (buffer)
                (and (eq (buffer-base-buffer buffer) base)
                     (with-current-buffer buffer (bound-and-true-p org-capture-mode))))
              (buffer-list))))

(defun aw/auto-save-p ()
  "Return non-nil if the current buffer may save itself."
  (and buffer-file-name
       (buffer-modified-p)
       (not buffer-read-only)
       (not (file-remote-p buffer-file-name))
       (file-writable-p buffer-file-name)
       (file-exists-p buffer-file-name)
       (verify-visited-file-modtime)
       (not (buffer-base-buffer))
       (not (aw/capturing-p))
       (not (bound-and-true-p with-editor-mode))
       (not (string-suffix-p ".gpg" buffer-file-name))
       (not (aw/config-source-p))))

(defun aw/auto-save (&rest _)
  "Save the files that changed, without reformatting them."
  (unless (or (active-minibuffer-window) (bound-and-true-p completion-in-region-mode))
    (dolist (buffer (buffer-list))
      (with-current-buffer buffer
        (when (aw/auto-save-p)
          (let ((inhibit-message t)
                (apheleia-format-after-save-in-progress t))
            (with-demoted-errors "Auto save: %S" (save-buffer))))))))

(defun aw/auto-save-on-blur ()
  "Save when no Emacs window has the focus."
  (unless (seq-some #'frame-focus-state (frame-list))
    (aw/auto-save)))

(add-function :after after-focus-change-function #'aw/auto-save-on-blur)
(add-hook 'window-selection-change-functions #'aw/auto-save)

(defun aw/config-source-p ()
  "Return non-nil if this buffer is an Org file of the configuration."
  (and buffer-file-name
       (string-suffix-p ".org" buffer-file-name)
       (seq-some (lambda (folder)
                   (file-equal-p (file-name-directory buffer-file-name)
                                 (locate-user-emacs-file folder)))
                 '("core/" "modules/"))))

(defun aw/open-config ()
  "Open the personal settings."
  (interactive)
  (make-directory (file-name-directory aw/user-file) t)
  (find-file aw/user-file))

(defun aw/tangle-config ()
  "Write the Lisp of the configuration file just saved."
  (when (aw/config-source-p)
    (require 'ob-tangle)
    (org-babel-tangle)))
(add-hook 'after-save-hook #'aw/tangle-config)

(use-package org
  :ensure nil
  :defer t
  :custom
  (org-edit-src-content-indentation 0)
  (org-src-preserve-indentation t)
  (org-src-window-setup 'current-window))
