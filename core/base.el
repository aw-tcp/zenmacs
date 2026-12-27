;;; base.el -*- lexical-binding: t; -*-
;; Generated from base.org -- do not edit.

(add-to-list 'custom-theme-load-path (locate-user-emacs-file "themes/"))
;; Read by the theme while it loads: code and tables stay monospaced inside
;; proportional text, and headings grow with their level.
(setq modus-themes-mixed-fonts t
      modus-themes-italic-constructs t ; Comments.
      modus-themes-bold-constructs t   ; Keywords.
      modus-themes-headings '((0 . (1.5)) (1 . (1.3)) (2 . (1.15)) (3 . (1.05))))
(if (not (and zen/palette-file (file-readable-p zen/palette-file)))
    (load-theme 'modus-vivendi t)
  (condition-case err
      (load-theme 'bark t)
    (error
     (display-warning 'bark (format "Using Modus Vivendi: %s" (error-message-string err)))
     (load-theme 'modus-vivendi t))))
(setq inhibit-startup-screen t
      initial-scratch-message nil
      use-short-answers t
      use-dialog-box nil
      use-file-dialog nil
      ring-bell-function #'ignore
      scroll-margin 0 ; Keep the margin from moving the window during pixel scrolling.
      scroll-conservatively 101
      mouse-wheel-progressive-speed nil)
(menu-bar-mode -1)
(blink-cursor-mode -1)
(global-hl-line-mode 1)
(context-menu-mode 1)

(setq-default cursor-in-non-selected-windows nil)

(keymap-global-set "<escape>" #'keyboard-escape-quit)
(keymap-global-set "C-+" #'text-scale-increase)
;; C-z hid the window, which C-x C-z does too.  Undo is what every other program has there.
(keymap-global-set "C-z" #'undo)
(keymap-global-set "C-S-z" #'undo-redo)

;; C-TAB cycles through windows; C-S-TAB cycles backwards.
(defun zen/other-window-reverse ()
  "Select the previous window."
  (interactive)
  (other-window -1))
(keymap-global-set "C-<tab>" #'other-window)
(keymap-global-set "C-S-<tab>" #'zen/other-window-reverse)
(keymap-global-set "C-S-<iso-lefttab>" #'zen/other-window-reverse)

(setq-default indent-tabs-mode nil tab-width 4 fill-column 80)
(setq delete-by-moving-to-trash t
      save-interprogram-paste-before-kill t
      isearch-lazy-count t)
(delete-selection-mode 1)
(electric-pair-mode 1)
;; Show the line of the opening parenthesis when it is off the screen.
(setopt show-paren-context-when-offscreen 'overlay)
;; Files saved with a shebang become executable.
(add-hook 'after-save-hook #'executable-make-buffer-file-executable-if-script-p)
;; After a command from a repeat map, its last key repeats it: C-x o o o.  Only
;; the keys of the map itself start a repetition, so my own bindings are left
;; alone and Meow's single letters keep working.
(setq repeat-exit-key "<escape>"
      repeat-exit-timeout 5)
(repeat-mode 1)
(electric-indent-mode 1)
(global-so-long-mode 1)
(global-auto-revert-mode 1)
(add-hook 'text-mode-hook #'visual-line-mode)

(let ((backups (locate-user-emacs-file "var/backups/"))
      (autosaves (locate-user-emacs-file "var/auto-saves/")))
  (with-file-modes #o700
    (make-directory backups t)
    (make-directory autosaves t))
  (setq backup-directory-alist `(("." . ,backups))
        auto-save-list-file-prefix (expand-file-name ".saves-" autosaves)
        auto-save-file-name-transforms `((".*" ,autosaves sha256))))
(setq backup-by-copying t vc-make-backup-files t
      version-control t kept-new-versions 5 delete-old-versions t)

(use-package emacs
  :ensure nil
  :custom
  (savehist-file (locate-user-emacs-file "var/history"))
  (save-place-file (locate-user-emacs-file "var/places"))
  (project-list-file (locate-user-emacs-file "var/projects.eld"))
  (enable-recursive-minibuffers t)
  (read-extended-command-predicate #'command-completion-default-include-p)
  (minibuffer-prompt-properties '(read-only t cursor-intangible t face minibuffer-prompt))
  (display-line-numbers-type 'relative)
  (display-line-numbers-width-start t)
  (display-line-numbers-grow-only t)
  (whitespace-style '(face tabs tab-mark trailing))
  (sgml-basic-offset 4)
  (c-ts-mode-indent-offset 4)
  (go-ts-mode-indent-offset 4))
(savehist-mode 1)
(save-place-mode 1)
(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)
(with-eval-after-load 'cursor-sensor
  (define-advice cursor-sensor-move-to-tangible (:before (window) first-time)
    "Give WINDOW a last position the first time it is seen.
Emacs compares with it without checking, and the prompt shown in a child
frame is a new window: the error stopped the rest of the redisplay hooks."
    (unless (window-parameter window 'cursor-intangible--last-point)
      (set-window-parameter window 'cursor-intangible--last-point
                            (window-point window)))))
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'prog-mode-hook #'whitespace-mode)
(add-hook 'prog-mode-hook #'hs-minor-mode)

(use-package dired
  :ensure nil
  :custom
  (dired-listing-switches "-Alhpv --group-directories-first")
  (dired-kill-when-opening-new-dired-buffer t)
  (dired-mouse-drag-files t)
  (dired-auto-revert-buffer t)
  (dired-dwim-target t)
  (dired-free-space nil)
  (dired-hide-details-hide-symlink-targets nil)
  (dired-vc-rename-file t)
  (dired-create-destination-dirs 'ask)
  (wdired-allow-to-change-permissions t)
  :hook (dired-mode . dired-hide-details-mode)
  :config
  ;; Repeat mode would take j for five seconds after C-x C-j and go up another
  ;; folder, instead of moving down.
  (put 'dired-jump 'repeat-map nil))

(setq tramp-persistency-file-name (locate-user-emacs-file "var/tramp")
      tramp-verbose 1                          ; Only errors.
      tramp-use-scp-direct-remote-copying t
      remote-file-name-inhibit-locks t)

(use-package recentf
  :ensure nil
  :demand t
  :custom
  (recentf-save-file (locate-user-emacs-file "var/recentf.eld"))
  (recentf-max-saved-items 200)
  (recentf-autosave-interval 300) ; Keep the list if Emacs crashes.
  (recentf-show-messages nil)
  (recentf-exclude (list (concat "\\`" (regexp-quote (expand-file-name (locate-user-emacs-file "var/"))))
                         (concat "\\`" (regexp-quote (expand-file-name (locate-user-emacs-file "elpaca/"))))
                         "\\`/tmp/" "/\\.git/" "/\\.authinfo"))
  :config
  (recentf-mode 1))

(editorconfig-mode 1)

(use-package treesit
  :ensure nil
  :custom
  (treesit-auto-install-grammar 'ask)
  (treesit-font-lock-level 4) ; Most detailed highlighting.
  (treesit-enabled-modes t)
  :config
  (dolist (source '((qmljs "https://github.com/yuja/tree-sitter-qmljs"
                           :commit "de96ed62abded51fcdfcbeaaa120e0dd0d20c697")
                    (rust "https://github.com/tree-sitter/tree-sitter-rust")
                    (lua "https://github.com/tree-sitter-grammars/tree-sitter-lua")))
    (add-to-list 'treesit-language-source-alist source)))
(use-package markdown-ts-mode
  :ensure nil
  :mode "\\.\\(?:md\\|markdown\\)\\'"
  ;; The sizes and colors of the Org headings.
  :custom-face
  (markdown-ts-heading-1 ((t (:inherit outline-1))))
  (markdown-ts-heading-2 ((t (:inherit outline-2))))
  (markdown-ts-heading-3 ((t (:inherit outline-3))))
  (markdown-ts-heading-4 ((t (:inherit outline-4))))
  (markdown-ts-heading-5 ((t (:inherit outline-5))))
  (markdown-ts-heading-6 ((t (:inherit outline-6))))
  :hook (markdown-ts-mode . zen/markdown-setup)
  :init
  (defun zen/markdown-setup ()
    "Center Markdown files and use a proportional font, as in Org."
    ;; Documentation popups use this mode too, without a file.
    (when buffer-file-name
      (olivetti-mode 1)
      (variable-pitch-mode 1))))

(use-package which-key
  :ensure nil
  :hook (elpaca-after-init . which-key-mode)
  :custom
  (which-key-idle-delay 0.4)
  (which-key-idle-secondary-delay 0.05)
  (which-key-dont-use-unicode nil)
  (which-key-separator " → ")
  (which-key-sort-order 'which-key-key-order-alpha)
  (which-key-sort-uppercase-first nil)
  (which-key-max-description-length 36)
  (which-key-add-column-padding 2)
  (which-key-side-window-max-height 0.4)
  (which-key-show-remaining-keys t)
  (which-key-compute-remaps t) ; Show the command that will actually run.
  :config
  (setq meow-keypad-describe-delay 0.4)
  ;; C-x group names, stored in the keymap so Meow shows them too.
  (dolist (group '(("4" . "other window") ("5" . "other frame")
                   ("a" . "abbrev") ("n" . "narrow")
                   ("p" . "project") ("r" . "register/bookmark")
                   ("t" . "tab") ("v" . "version control")
                   ("w" . "window") ("x" . "buffer")
                   ("RET" . "coding system")))
    (when-let* ((map (keymap-lookup ctl-x-map (car group)))
                ((keymapp map)))
      (keymap-set ctl-x-map (car group) (cons (cdr group) map)))))
