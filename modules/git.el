;;; git.el -*- lexical-binding: t; -*-
;; Generated from git.org -- do not edit.

(use-package magit
  :ensure t
  :defer t
  :custom
  (magit-define-global-key-bindings nil) ; Keys are defined under SPC v.
  (magit-display-buffer-function #'magit-display-buffer-same-window-except-diff-v1)
  (magit-diff-refine-hunk t)             ; Highlight the changed words.
  (magit-diff-fontify-hunk t)            ; Syntax colors in the current hunk.
  (magit-diff-specify-hunk-foreground nil) ; Let the syntax colors through.
  (magit-save-repository-buffers 'dontask)
  (magit-format-file-function #'magit-format-file-nerd-icons)
  :hook (git-commit-setup . meow-insert-mode) ; Start ready to type.
  :config
  (keymap-set magit-mode-map "C-k" #'magit-delete-thing))

(defun aw/conflicts ()
  "Go to a merge conflict and resolve it with single keys."
  (interactive)
  (require 'smerge-mode)
  (let ((start (save-excursion
                 (beginning-of-line)
                 (or (re-search-forward smerge-begin-re nil t)
                     (progn (goto-char (point-min))
                            (re-search-forward smerge-begin-re nil t))))))
    (unless start (user-error "No conflicts in this file"))
    (smerge-mode 1)
    ;; Stay when the cursor is already inside a conflict.
    (unless (ignore-errors (save-excursion (smerge-match-conflict)))
      (goto-char start)
      (beginning-of-line)))
  (letrec ((exit (set-transient-map
                  smerge-basic-map
                  (lambda ()
                    (and (not (eq this-command 'smerge-ediff))
                         (commandp (lookup-key smerge-basic-map
                                               (this-command-keys-vector)))))
                  (lambda () (remove-hook 'smerge-mode-hook check t))
                  "Conflict: n/p walk · u upper · l lower · a both · RET this one · E Ediff"))
           ;; The mode turns itself off after the last conflict: give the keys back,
           ;; and keep Repeat mode from holding them.
           (check (lambda ()
                    (unless smerge-mode
                      (funcall exit)
                      (setq this-command 'ignore real-this-command 'ignore)))))
    (add-hook 'smerge-mode-hook check nil t)))

(use-package ediff
  :ensure nil
  :defer t
  :custom
  (ediff-window-setup-function #'ediff-setup-windows-plain)
  (ediff-split-window-function #'split-window-horizontally)
  :hook (ediff-before-setup . aw/ediff-save-windows)
  :config
  ;; Late, after Ediff has closed its own buffers.
  (add-hook 'ediff-quit-hook #'aw/ediff-restore-windows 90)
  (add-hook 'ediff-suspend-hook #'aw/ediff-restore-windows 90))

(defvar aw/ediff-windows nil "Windows from before Ediff.")

(defun aw/ediff-save-windows ()
  "Remember the windows before Ediff takes the frame."
  (setq aw/ediff-windows (current-window-configuration)))

(defun aw/ediff-restore-windows ()
  "Bring back the windows from before Ediff."
  (when (and aw/ediff-windows
             (frame-live-p (window-configuration-frame aw/ediff-windows)))
    (set-window-configuration aw/ediff-windows))
  (setq aw/ediff-windows nil))

(use-package diff-hl
  :ensure t
  :demand t
  :custom
  (diff-hl-draw-borders t) ; Tells the ends of a change from its middle.
  (diff-hl-update-async t)
  :hook ((dired-mode . diff-hl-dired-mode)
         (magit-post-refresh . diff-hl-magit-post-refresh))
  :config
  ;; A slim bar with rounded ends instead of a solid block, and a small
  ;; arrow where lines were deleted.  Colors come from the theme.
  (defface aw/diff-insert '((t :inherit font-lock-string-face)) "Added lines.")
  (defface aw/diff-change '((t :inherit font-lock-function-name-face)) "Changed lines.")
  (defface aw/diff-delete '((t :inherit error)) "Deleted lines.")

  (defun aw/diff-face (type _pos)
    "Return the fringe face for a change of TYPE."
    (pcase type
      ('insert 'aw/diff-insert)
      ('delete 'aw/diff-delete)
      (_ 'aw/diff-change)))

  (defun aw/diff-bitmap (type pos)
    "Return the fringe bitmap for a change of TYPE at POS in its hunk."
    (cond ((eq type 'delete) 'aw/diff-arrow)
          ((eq pos 'top) 'aw/diff-top)
          ((eq pos 'bottom) 'aw/diff-bottom)
          (t 'aw/diff-bar)))

  (let* ((bar #b01110000)
         (tip #b00100000)
         ;; Taller than any line; the extra rows are cut off.
         (rows (make-list 98 bar)))
    (define-fringe-bitmap 'aw/diff-bar (vector bar) nil 8 '(center t))
    (define-fringe-bitmap 'aw/diff-top (vconcat (list 0 0 tip) rows) nil 8 'top)
    (define-fringe-bitmap 'aw/diff-bottom (vconcat rows (list tip 0 0)) nil 8 'bottom)
    (define-fringe-bitmap 'aw/diff-arrow
      [#b01000000 #b01100000 #b01110000 #b01111000 #b01110000 #b01100000 #b01000000]
      nil 8 'top))
  (setq diff-hl-fringe-bmp-function #'aw/diff-bitmap
        diff-hl-fringe-face-function #'aw/diff-face)
  (global-diff-hl-mode 1)
  (diff-hl-flydiff-mode 1)
  ;; Commits made outside Emacs do not touch the files, so look again when
  ;; coming back to Emacs.
  (defun aw/diff-hl-refresh ()
    "Update the change marks of the visible files."
    (when (frame-focus-state)
      (dolist (window (window-list))
        (with-current-buffer (window-buffer window)
          (when (and diff-hl-mode buffer-file-name
                     (not (file-remote-p buffer-file-name)))
            (vc-refresh-state)
            (diff-hl-update))))))
  (add-function :after after-focus-change-function #'aw/diff-hl-refresh))

;; Built-in version control keys stay available; these take priority.
(defvar-keymap aw/git-map
  :doc "Version control, with Magit."
  :parent (let ((map (copy-keymap vc-prefix-map)))
            (keymap-unset map "@" t) ; Same command as u.
            map)
  "v" #'magit-status
  "c" #'magit-dispatch
  "f" #'magit-file-dispatch
  "B" #'magit-blame-addition
  "L" #'magit-log-buffer-file
  "]" #'diff-hl-next-hunk
  "[" #'diff-hl-previous-hunk
  "*" #'diff-hl-show-hunk
  "n" #'diff-hl-revert-hunk
  "S" #'diff-hl-stage-dwim
  "e" #'aw/conflicts)

(use-package forge :ensure t :commands forge-dispatch)

(aw/leader-group "v" "version control" aw/git-map)
(define-keymap :keymap aw/open-map
  "f" #'forge-dispatch)
(with-eval-after-load 'project
  (add-to-list 'project-switch-commands '(magit-project-status "Git" ?v) t))
