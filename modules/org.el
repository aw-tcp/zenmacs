;;; org.el -*- lexical-binding: t; -*-
;; Generated from org.org -- do not edit.

(use-package org-modern
  :ensure t
  :custom
  (org-hide-emphasis-markers t)
  (org-auto-align-tags nil)
  (org-tags-column 0)
  (org-startup-folded 'nofold) ; All open but the drawers, which are for Org.
  (org-modern-star 'replace) ; One icon per level: ◉ ○ ◈ ◇ ✳.
  (org-ellipsis " ▾") ; Marks folded headings, since the icons do not.
  ;; Tell my own states apart; TODO and DONE keep the colors of the theme.
  (org-modern-todo-faces
   '(("NEXT" :inherit success :inverse-video t :weight semibold)
     ("WAIT" :inherit warning :inverse-video t :weight semibold)
     ("DROP" :inherit shadow :strike-through t)))
  :hook ((org-mode . org-modern-mode)
         (org-mode . variable-pitch-mode)
         (org-agenda-finalize . org-modern-agenda)))

;; Show the hidden markers of the word under the cursor, to edit them.
(use-package org-appear
  :ensure t
  :hook (org-mode . org-appear-mode))

(use-package org
  :ensure nil
  :defer t
  :custom
  (org-directory zen/notes-directory)
  (org-agenda-files (list zen/notes-directory))
  (org-default-notes-file (concat zen/notes-directory "inbox.org"))
  (org-todo-keywords '((sequence "TODO(t)" "NEXT(n)" "WAIT(w@)" "|" "DONE(d)" "DROP(c)")))
  (org-log-done 'time)
  (org-log-into-drawer t)
  (org-bookmark-names-plist nil) ; Captures do not fill the bookmarks.
  (org-refile-targets '((org-agenda-files :maxlevel . 3)))
  (org-refile-use-outline-path 'file)
  (org-outline-path-complete-in-steps nil)
  (org-agenda-window-setup 'current-window)
  ;; Set by hand: Org picks plain ASCII when a daemon loads it without a screen.
  (org-agenda-block-separator "")
  (org-agenda-time-grid '((daily today require-timed) (800 1000 1200 1400 1600 1800 2000)
                          "" "┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄"))
  (org-agenda-current-time-string "◀─ now ──────────")
  (org-agenda-format-date "%A, %-d %B")
  (org-agenda-prefix-format '((agenda . "  %-10c %-12t%s") (todo . "  %-10c ")
                              (tags . "  %-10c ") (search . "  %-10c ")))
  (org-agenda-scheduled-leaders '("" "%d days late · "))
  (org-agenda-deadline-leaders '("due today · " "in %d days · " "%d days ago · "))
  (org-agenda-tags-column -92) ; Inside the text centered by Olivetti.
  (org-agenda-restore-windows-after-quit t)
  (org-agenda-skip-scheduled-if-done t)
  (org-agenda-skip-deadline-if-done t)
  (org-capture-templates
   '(("t" "Task" entry (file+headline "inbox.org" "Tasks")
      "* TODO %?\n%U\n%a" :prepend t)
     ("n" "Note" entry (file+headline "inbox.org" "Notes")
      "* %?\n%U\n%a" :prepend t)
     ("j" "Journal" entry (file+olp+datetree "journal.org")
      "* %<%H:%M> %?")
     ("q" "Quick task" entry (file+headline "inbox.org" "Tasks")
      "* TODO %?\n%U" :prepend t)))
  (org-agenda-custom-commands
   '(("d" "Today"
      ((agenda "" ((org-agenda-span 1)
                   (org-agenda-overriding-header "Today")
                   (org-deadline-warning-days 7)))
       (todo "NEXT" ((org-agenda-overriding-header "Next")))
       (todo "TODO" ((org-agenda-overriding-header "To do")
                     (org-agenda-skip-function
                      '(org-agenda-skip-entry-if 'scheduled 'deadline))))
       (todo "WAIT" ((org-agenda-overriding-header "Waiting")))))))
  :hook ((org-capture-mode . meow-insert-mode)
         (org-agenda-mode . olivetti-mode)
         (org-capture-after-finalize . zen/capture-close))
  :init
  (make-directory zen/notes-directory t))

(defun zen/agenda ()
  "Show what there is to do today."
  (interactive)
  (org-agenda nil "d"))

(defun zen/inbox ()
  "Open the inbox."
  (interactive)
  (find-file (concat zen/notes-directory "inbox.org")))

(defun zen/search-notes ()
  "Search the text of the notes."
  (interactive)
  (consult-ripgrep zen/notes-directory))

(defun zen/capture ()
  "Capture a task in the frame opened by the compositor."
  (interactive)
  (condition-case nil
      (progn
        (org-capture nil "q")
        (setq zen/quick-capture t)
        (delete-other-windows)
        (mode-line-invisible-mode 1))
    ((error quit) (delete-frame nil t)))
  nil)

(defun zen/capture-close ()
  "Close the frame made for `zen/capture'."
  (when (frame-parameter nil 'zen-capture)
    (set-frame-parameter nil 'zen-capture nil)
    (delete-frame nil t)))

(defvar-local zen/quick-capture nil
  "Non-nil in the buffer of a capture made by `zen/capture'.")

(defun zen/settle-captures ()
  "Settle quick captures whose window was closed from outside.
Keep what was written and drop an empty task."
  (dolist (buffer (buffer-list))
    (when (and (buffer-live-p buffer)
               (buffer-local-value 'zen/quick-capture buffer)
               (not (get-buffer-window buffer t)))
      (with-current-buffer buffer
        (setq zen/quick-capture nil)
        (with-demoted-errors "Capture: %S"
          (save-window-excursion
            (if (save-excursion
                  (goto-char (point-min))
                  (string-empty-p (string-trim (or (org-get-heading t t t t) ""))))
                (org-capture-kill)
              (org-capture-finalize))))))))

;; The frame of a dead terminal is already gone here, so look at the buffers.
(add-hook 'delete-frame-functions
          (lambda (_frame) (run-with-timer 0.1 nil #'zen/settle-captures)))

(use-package denote
  :ensure t
  :commands (denote-open-or-create denote-link denote-backlinks)
  :custom (denote-directory (expand-file-name "denote/" zen/notes-directory))
  :init (make-directory (expand-file-name "denote/" zen/notes-directory) t)
  :hook (dired-mode . denote-dired-mode-in-directories) ; Colors the parts of the names.
  :config
  (setq denote-dired-directories (list denote-directory))
  (denote-rename-buffer-mode 1)) ; The title, not the whole file name.

;; The prompts of Denote preview the note, as the other searches do.
(use-package consult-denote
  :ensure t
  :after denote
  :demand t
  :config (consult-denote-mode 1))

(with-eval-after-load 'org
  (setq org-confirm-babel-evaluate t
        org-export-use-babel nil)
  (org-babel-do-load-languages 'org-babel-load-languages
                               '((emacs-lisp . t) (python . t) (shell . t) (C . t)
                                 (sql . t) (sqlite . t))))

(defun zen/org-docx (output)
  "Convert the saved Org file to OUTPUT without running source blocks."
  (interactive "FWrite DOCX to: ")
  (unless (and (derived-mode-p 'org-mode) buffer-file-name
               (not (file-remote-p buffer-file-name)) (not (file-remote-p output))
               (not (buffer-modified-p)))
    (user-error "Save a local Org file first and choose a local destination"))
  (unless (executable-find "pandoc") (user-error "Install Pandoc first"))
  (unless (string-suffix-p ".docx" output t) (setq output (concat output ".docx")))
  (when (file-exists-p output) (user-error "Choose a new file name"))
  (unless (zerop (call-process "pandoc" nil "*Pandoc*" nil "--sandbox" "-f" "org"
                               "-t" "docx" "-o" (expand-file-name output) buffer-file-name))
    (user-error "See *Pandoc* for details")))

(defun zen/picture-folder ()
  "Return the folder for the pictures pasted in this file."
  (let ((engagement (locate-dominating-file default-directory "findings.org")))
    (if engagement
        (expand-file-name "evidence/" engagement)
      (expand-file-name "images/"))))

(defun zen/paste-picture ()
  "Paste the picture, or other media, of the clipboard and show it."
  (interactive)
  (let ((start (point)))
    (yank-media)
    (when (and (derived-mode-p 'org-mode) (> (point) start))
      (org-link-preview nil start (point)))))

(with-eval-after-load 'org
  (setq org-yank-image-save-method #'zen/picture-folder))
(define-keymap :keymap zen/insert-map
  "y" #'zen/paste-picture
  "c" #'zen/cite)

(use-package citar
  :ensure t
  :defer t
  :init
  (when zen/bibliography
    (setq citar-bibliography zen/bibliography
          org-cite-global-bibliography zen/bibliography
          org-cite-insert-processor 'citar
          org-cite-follow-processor 'citar
          org-cite-activate-processor 'citar)))

(defun zen/cite ()
  "Cite one of the references of `zen/bibliography'."
  (interactive)
  (unless zen/bibliography
    (user-error "Set `zen/bibliography' in your settings first: SPC f c"))
  (unless (derived-mode-p 'org-mode) (user-error "Citations are for Org files"))
  (call-interactively #'org-cite-insert))

(use-package verb
  :ensure t
  :defer t
  :init (keymap-set zen/open-map "v" (cons "request" verb-command-map)))

(defun zen/appointment (minutes _time _text)
  "Show a private reminder MINUTES before an appointment."
  (dolist (m (ensure-list minutes))
    (notifications-notify :title "Org agenda"
                          :body (if (equal m "0") "Appointment now"
                                  (format "Appointment in %s min" m))
                          :transient t)))

(defun zen/refresh-appointments ()
  "Refresh today's appointment list."
  (org-agenda-to-appt t))

(defun zen/agenda-saved ()
  "Update reminders after saving an agenda file."
  (when (and (derived-mode-p 'org-mode) buffer-file-name
             (not (file-remote-p buffer-file-name)) (org-agenda-file-p))
    (zen/refresh-appointments)))

(use-package appt
  :ensure nil
  :after org-agenda
  :config
  (when (and (getenv "DBUS_SESSION_BUS_ADDRESS") (require 'notifications nil t))
    (setq appt-display-diary nil appt-message-warning-time 10 appt-display-interval 10
          appt-disp-window-function #'zen/appointment appt-delete-window-function #'ignore)
    (appt-activate 1)
    (zen/refresh-appointments)
    (add-hook 'after-save-hook #'zen/agenda-saved)
    (run-at-time "00:01" 86400 #'zen/refresh-appointments)))

(define-keymap :keymap zen/open-map
  "a" #'zen/agenda
  "c" #'org-capture
  "i" #'zen/inbox
  "n" #'zen/search-notes
  "N" #'denote-open-or-create
  "L" #'denote-link
  "B" #'denote-backlinks)
