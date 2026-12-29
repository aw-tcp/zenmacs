;;; keys.el -*- lexical-binding: t; -*-
;; Generated from keys.org -- do not edit.

(defvar-keymap zen/buffer-map
  :doc "Buffers."
  "b" #'consult-buffer
  "a" #'mode-line-other-buffer
  "o" #'consult-buffer-other-window
  "O" #'consult-buffer-other-frame
  "t" #'consult-buffer-other-tab
  "i" #'ibuffer
  "k" #'kill-current-buffer
  "r" #'revert-buffer-quick
  "s" #'scratch-buffer
  "h" #'dashboard-open
  "[" #'previous-buffer
  "]" #'next-buffer)

(defvar-keymap zen/file-map
  :doc "Files."
  "f" #'find-file
  "o" #'find-file-other-window
  "V" #'zen/dired-preview
  "O" #'find-file-other-frame
  "t" #'find-file-other-tab
  "p" #'consult-fd
  "r" #'consult-recent-file
  "s" #'save-buffer
  "S" #'save-some-buffers
  "w" #'write-file
  "R" #'rename-visited-file
  "x" #'zen/delete-file
  "y" #'zen/copy-path
  "Y" #'zen/copy-place
  "=" #'diff-buffer-with-file
  "d" #'dired-jump
  "D" #'consult-dir
  "u" #'sudo-edit
  "c" #'zen/open-config
  "C" #'zen/open-personal-config)

(defvar-keymap zen/search-map
  :doc "Search."
  "s" #'consult-ripgrep
  "w" #'zen/search-here
  "." #'vertico-repeat
  "g" #'consult-git-grep
  "l" #'consult-line
  "L" #'consult-line-multi
  "i" #'consult-imenu
  "I" #'consult-imenu-multi
  "o" #'consult-outline
  "k" #'consult-keep-lines
  "u" #'consult-focus-lines
  "t" #'zen/search-todos
  "r" #'visual-replace)

(defvar-keymap zen/jump-map
  :doc "Jump."
  "j" #'avy-goto-char-timer
  "w" #'avy-goto-word-1
  "l" #'avy-goto-line
  "g" #'consult-goto-line
  "m" #'consult-mark
  "M" #'consult-global-mark
  "e" #'consult-compile-error
  "d" #'xref-find-definitions
  "r" #'xref-find-references
  "[" #'xref-go-back
  "]" #'xref-go-forward)

(defun zen/split-below ()
  "Split below and focus the new window."
  (interactive)
  (select-window (split-window-below)))

(defun zen/split-right ()
  "Split right and focus the new window."
  (interactive)
  (select-window (split-window-right)))

(defun zen/alternate-window ()
  "Return to the last selectable window on this frame."
  (interactive)
  (if-let* ((window (get-mru-window nil nil t t)))
      (select-window window)
    (user-error "No other window on this frame")))

(defun zen/window-narrow () "Make the window narrower." (interactive) (window-resize nil -4 t))
(defun zen/window-widen () "Make the window wider." (interactive) (window-resize nil 4 t))
(defun zen/window-shorten () "Make the window shorter." (interactive) (window-resize nil -2))
(defun zen/window-heighten () "Make the window taller." (interactive) (window-resize nil 2))

;; Only these non-destructive actions repeat in layout mode.  Keep the
;; native commands' repeat maps intact outside it.
(defvar-keymap zen/window-motion-map
  :doc "Moves that repeat in the layout layer."
  "a" #'zen/alternate-window
  "[" #'zen/other-window-reverse
  "]" #'other-window
  "h" #'windmove-left
  "j" #'windmove-down
  "k" #'windmove-up
  "l" #'windmove-right
  "H" #'windmove-swap-states-left
  "J" #'windmove-swap-states-down
  "K" #'windmove-swap-states-up
  "L" #'windmove-swap-states-right
  "<" #'zen/window-narrow
  ">" #'zen/window-widen
  "-" #'zen/window-shorten
  "+" #'zen/window-heighten
  "=" #'balance-windows
  "R" #'window-layout-rotate-clockwise
  "t" #'window-layout-transpose
  "m" #'window-layout-flip-leftright
  "M" #'window-layout-flip-topdown
  "o" #'rotate-windows)

(defun zen/rearrange-windows (command &rest args)
  "Call COMMAND with ARGS, which rebuilds the windows, even with centered text.
Olivetti gives its windows a function of its own to split them.  Emacs 31 passes
one argument more, which it drops, and the command stopped halfway with a window
closed.  After any error the windows return to how they were."
  (let ((before (current-window-configuration))
        (ignore-window-parameters t)
        done)
    (unwind-protect
        (prog1 (apply command args) (setq done t))
      (unless done (set-window-configuration before)))))
(dolist (command '(window-layout-rotate-clockwise window-layout-transpose
                   window-layout-flip-leftright window-layout-flip-topdown
                   rotate-windows))
  (advice-add command :around #'zen/rearrange-windows))

(defvar-keymap zen/window-map
  :doc "Windows.  Letters focus new splits, numbers keep focus."
  :parent zen/window-motion-map
  "." #'zen/layout
  "w" #'ace-window
  "0" #'delete-window
  "1" #'delete-other-windows
  "2" #'split-window-below
  "3" #'split-window-right
  "x" #'ace-swap-window
  "D" #'ace-delete-window
  "f" #'other-frame
  "F" #'make-frame-command
  "p" #'popper-cycle
  "P" #'popper-toggle-type
  "u" #'zen/winner-undo
  "r" #'zen/winner-redo
  "s" #'zen/split-below
  "v" #'zen/split-right)

(defvar-keymap zen/layout-map
  :doc "The layout layer: the keys of the windows, and the ones that leave it."
  :parent zen/window-map
  "q" #'ignore
  "RET" #'ignore
  "<escape>" #'ignore)

(defun zen/layout ()
  "Arrange windows with repeated motions, swaps and resizes.
Closing a pane exits immediately and never kills its buffer."
  (interactive)
  (set-transient-map
   zen/layout-map
   (lambda ()
     (eq this-command (lookup-key zen/window-motion-map (this-command-keys-vector))))
   nil
   "Windows: hjkl move · HJKL swap · <> width · -+ height · = balance · R turn · t transpose · mM mirror · o rotate · sv split · 0 close · q exit"
   6))

(defvar-keymap zen/tab-map
  :doc "Tabs.  0 and 1 close as in windows; the stock map stays on C-x t."
  "t" #'tab-switch
  "a" #'tab-recent
  "n" #'tab-new
  "N" #'tab-new-to
  "D" #'tab-duplicate
  "0" #'tab-close
  "1" #'tab-close-other
  "u" #'tab-undo
  "[" #'tab-previous
  "]" #'tab-next
  "m" #'tab-move
  "M" #'tab-move-to
  "r" #'tab-rename
  "G" #'tab-group
  "p" #'project-other-tab-command)

(defvar-keymap zen/insert-map
  :doc "Completion and templates.  Use p for completion at point."
  "i" #'tempel-insert
  "p" #'completion-at-point
  "t" #'complete-tag
  "d" #'cape-dabbrev
  "h" #'cape-history
  "f" #'cape-file
  "s" #'cape-elisp-symbol
  "e" #'cape-elisp-block
  "a" #'cape-abbrev
  "l" #'cape-line
  "w" #'cape-dict
  "k" #'cape-keyword
  ":" #'cape-emoji)

;; The guide reads the live key maps and never runs a command.
(require 'zen-key-guide (locate-user-emacs-file "lisp/zen-key-guide.el"))

(defvar-keymap zen/help-map
  :doc "Inspect the current context without leaving it."
  "g" #'zen/key-guide
  "d" #'zen/doctor
  "t" #'zen/tutor
  "k" #'helpful-key
  "f" #'helpful-callable
  "v" #'helpful-variable
  "m" #'describe-mode
  "b" #'embark-bindings
  "s" #'helpful-symbol
  "a" #'apropos-command
  "w" #'where-is
  "p" #'describe-package
  "l" #'view-lossage)

(defvar-keymap zen/register-map
  :doc "Bookmarks and registers."
  "b" #'consult-bookmark
  "m" #'bookmark-set
  "d" #'bookmark-delete
  "s" #'consult-register-store
  "l" #'consult-register-load
  "r" #'consult-register)

(defvar-keymap zen/spell-map
  :doc "Spelling."
  "z" #'jinx-correct
  "a" #'jinx-correct-all
  "n" #'jinx-next
  "p" #'jinx-previous
  "l" #'jinx-languages)

(defvar-keymap zen/project-map
  :doc "Project commands, with Consult for buffers."
  :parent project-prefix-map
  "W" #'zen/workspace-open
  "S" #'zen/workspace-save
  "R" #'zen/workspace-restore
  "b" #'consult-project-buffer
  ;; The keypad tries C-b and C-x first, so SPC p b and SPC p x need these.
  "C-b" #'consult-project-buffer
  "C-x" #'project-execute-extended-command)

(defvar-keymap zen/toggle-map
  :doc "Toggles for the current buffer."
  "z" #'zen/zen-mode
  "o" #'olivetti-mode
  "p" #'variable-pitch-mode
  "i" #'indent-bars-mode
  "r" #'rainbow-delimiters-mode
  "c" #'colorful-mode
  "b" #'breadcrumb-local-mode
  "n" #'display-line-numbers-mode
  "w" #'whitespace-mode
  "l" #'visual-line-mode
  "s" #'jinx-mode
  "h" #'hs-toggle-hiding
  "H" #'hs-toggle-all
  "t" #'zen/toggle-appearance)

(defvar-keymap zen/open-map
  :doc "Open tools."
  "k" #'consult-kmacro
  "?" #'zen/menu
  "u" #'vundo)

(defvar-keymap zen/quit-map
  :doc "Quit."
  "q" #'save-buffers-kill-terminal
  "r" #'zen/restart
  "s" #'zen/session-restore
  "u" #'zen/update
  "U" #'zen/rollback
  "k" #'save-buffers-kill-emacs)

(defvar zen/leader-groups
  `(("b" "buffer" . ,zen/buffer-map)
    ("f" "file" . ,zen/file-map)
    ("i" "insert/complete" . ,zen/insert-map)
    ("j" "jump" . ,zen/jump-map)
    ("k" "help" . ,zen/help-map)
    ("n" "narrow" . ,narrow-map)
    ("o" "open" . ,zen/open-map)
    ("p" "project" . ,zen/project-map)
    ("q" "quit" . ,zen/quit-map)
    ("r" "bookmark/register" . ,zen/register-map)
    ("s" "search" . ,zen/search-map)
    ("t" "tab" . ,zen/tab-map)
    ("u" "toggle" . ,zen/toggle-map)
    ("w" "window" . ,zen/window-map)
    ("z" "spelling" . ,zen/spell-map))
  "Leader groups as (KEY LABEL . KEYMAP).")
(defun zen/leader-group (key label map)
  "Put the keymap MAP, titled LABEL, on the leader followed by KEY.
Modules call this for their own group, and add single commands to the maps
above with `define-keymap'.  A module left out leaves no dead keys."
  (setf (alist-get key zen/leader-groups nil nil #'equal) (cons label map))
  ;; The guide lists the groups in this order.
  (setq zen/leader-groups (sort zen/leader-groups :key #'car))
  (keymap-global-set (concat "C-c " key) (cons label map)))
(dolist (group zen/leader-groups)
  (zen/leader-group (car group) (cadr group) (cddr group)))

(keymap-global-set "C-c SPC" #'execute-extended-command)
(keymap-global-set "C-c e" #'embark-act)
(keymap-global-set "C-c ." #'embark-dwim)
(keymap-global-set "C-c '" #'popper-toggle)
(keymap-global-set "C-c y" #'consult-yank-pop)

(require 'zen-native (locate-user-emacs-file "lisp/zen-native.el"))
(require 'zen-tools (locate-user-emacs-file "lisp/zen-tools.el"))
(autoload 'zen/menu (locate-user-emacs-file "lisp/zen-menu.el") nil t)
(autoload 'zen/surround (locate-user-emacs-file "lisp/zen-surround.el") nil t)
(dolist (command '(zen/copy-path zen/copy-place zen/delete-file))
  (autoload command (locate-user-emacs-file "lisp/zen-files.el") nil t))
(dolist (command '(zen/workspace-open zen/workspace-save zen/workspace-restore))
  (autoload command (locate-user-emacs-file "lisp/zen-workspaces.el") nil t))
(autoload 'zen/tutor (locate-user-emacs-file "lisp/zen-tutor.el") nil t)

(defun zen/refresh-key-labels ()
  "Give Which-Key the titles of the shortcut guide."
  (interactive)
  (zen/which-key-labels (zen/key-catalog)))
(add-hook 'elpaca-after-init-hook #'zen/refresh-key-labels 90)
