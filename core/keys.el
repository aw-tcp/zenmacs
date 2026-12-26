;;; keys.el -*- lexical-binding: t; -*-
;; Generated from keys.org -- do not edit.

(defvar-keymap aw/buffer-map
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

(defvar-keymap aw/file-map
  :doc "Files."
  "f" #'find-file
  "o" #'find-file-other-window
  "V" #'aw/dired-preview
  "O" #'find-file-other-frame
  "t" #'find-file-other-tab
  "p" #'consult-fd
  "r" #'consult-recent-file
  "s" #'save-buffer
  "S" #'save-some-buffers
  "w" #'write-file
  "R" #'rename-visited-file
  "d" #'dired-jump
  "D" #'consult-dir
  "u" #'sudo-edit
  "c" #'aw/open-config)

(defvar-keymap aw/search-map
  :doc "Search."
  "s" #'consult-ripgrep
  "g" #'consult-git-grep
  "l" #'consult-line
  "L" #'consult-line-multi
  "i" #'consult-imenu
  "I" #'consult-imenu-multi
  "o" #'consult-outline
  "k" #'consult-keep-lines
  "u" #'consult-focus-lines
  "t" #'aw/search-todos
  "r" #'query-replace-regexp)

(defvar-keymap aw/jump-map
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

(defun aw/split-below ()
  "Split below and focus the new window."
  (interactive)
  (select-window (split-window-below)))

(defun aw/split-right ()
  "Split right and focus the new window."
  (interactive)
  (select-window (split-window-right)))

(defun aw/alternate-window ()
  "Return to the last selectable window on this frame."
  (interactive)
  (if-let* ((window (get-mru-window nil nil t t)))
      (select-window window)
    (user-error "No other window on this frame")))

(defun aw/window-narrow () (interactive) (window-resize nil -4 t))
(defun aw/window-widen () (interactive) (window-resize nil 4 t))
(defun aw/window-shorten () (interactive) (window-resize nil -2))
(defun aw/window-heighten () (interactive) (window-resize nil 2))

;; Only these non-destructive actions repeat in layout mode.  Keep the
;; native commands' repeat maps intact outside it.
(defvar-keymap aw/window-motion-map
  "a" #'aw/alternate-window
  "[" #'aw/other-window-reverse
  "]" #'other-window
  "h" #'windmove-left
  "j" #'windmove-down
  "k" #'windmove-up
  "l" #'windmove-right
  "H" #'windmove-swap-states-left
  "J" #'windmove-swap-states-down
  "K" #'windmove-swap-states-up
  "L" #'windmove-swap-states-right
  "<" #'aw/window-narrow
  ">" #'aw/window-widen
  "-" #'aw/window-shorten
  "+" #'aw/window-heighten
  "=" #'balance-windows)

(defvar-keymap aw/window-map
  :doc "Windows.  Letters focus new splits, numbers keep focus."
  :parent aw/window-motion-map
  "." #'aw/layout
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
  "u" #'aw/winner-undo
  "r" #'aw/winner-redo
  "s" #'aw/split-below
  "v" #'aw/split-right)

(defvar-keymap aw/layout-map
  :parent aw/window-map
  "q" #'ignore
  "RET" #'ignore
  "<escape>" #'ignore)

(defun aw/layout ()
  "Arrange windows with repeated motions, swaps and resizes.
Closing a pane exits immediately and never kills its buffer."
  (interactive)
  (set-transient-map
   aw/layout-map
   (lambda ()
     (eq this-command (lookup-key aw/window-motion-map (this-command-keys-vector))))
   nil
   "Windows: hjkl move · HJKL swap · <> width · -+ height · = balance · sv split · 0 close · q exit"
   6))

(defvar-keymap aw/tab-map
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

(defvar-keymap aw/insert-map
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
  ":" #'cape-emoji
  "\\" #'cape-tex
  "&" #'cape-sgml
  "r" #'cape-rfc1345)

;; The guide reads the live key maps and never runs a command.
(require 'aw-key-guide (locate-user-emacs-file "lisp/aw-key-guide.el"))

(defvar-keymap aw/help-map
  :doc "Inspect the current context without leaving it."
  "g" #'aw/key-guide
  "d" #'aw/doctor
  "?" #'aw/getting-started
  "k" #'helpful-key
  "f" #'helpful-callable
  "v" #'helpful-variable
  "m" #'describe-mode
  "b" #'describe-bindings
  "s" #'helpful-symbol
  "a" #'apropos-command
  "w" #'where-is
  "p" #'describe-package
  "l" #'view-lossage)

(defvar-keymap aw/register-map
  :doc "Bookmarks and registers."
  "b" #'consult-bookmark
  "m" #'bookmark-set
  "d" #'bookmark-delete
  "s" #'consult-register-store
  "l" #'consult-register-load
  "r" #'consult-register)

(defvar-keymap aw/spell-map
  :doc "Spelling."
  "z" #'jinx-correct
  "a" #'jinx-correct-all
  "n" #'jinx-next
  "p" #'jinx-previous
  "l" #'jinx-languages)

(defvar-keymap aw/project-map
  :doc "Project commands, with Consult for buffers."
  :parent project-prefix-map
  "W" #'aw/workspace-open
  "S" #'aw/workspace-save
  "R" #'aw/workspace-restore
  "b" #'consult-project-buffer
  ;; The keypad tries C-b and C-x first, so SPC p b and SPC p x need these.
  "C-b" #'consult-project-buffer
  "C-x" #'project-execute-extended-command)

(defvar-keymap aw/toggle-map
  :doc "Toggles for the current buffer."
  "z" #'aw/zen-mode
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
  "H" #'hs-toggle-all)

(defvar-keymap aw/open-map
  :doc "Open tools."
  "k" #'consult-kmacro
  "?" #'aw/casual
  "C" #'calc
  "I" #'erc
  "u" #'vundo)

(defvar-keymap aw/quit-map
  :doc "Quit."
  "q" #'save-buffers-kill-terminal
  "r" #'aw/restart
  "s" #'aw/session-restore
  "k" #'save-buffers-kill-emacs)

(defvar aw/leader-groups
  `(("b" "buffer" . ,aw/buffer-map)
    ("f" "file" . ,aw/file-map)
    ("i" "insert/complete" . ,aw/insert-map)
    ("j" "jump" . ,aw/jump-map)
    ("k" "help" . ,aw/help-map)
    ("n" "narrow" . ,narrow-map)
    ("o" "open" . ,aw/open-map)
    ("p" "project" . ,aw/project-map)
    ("q" "quit" . ,aw/quit-map)
    ("r" "bookmark/register" . ,aw/register-map)
    ("s" "search" . ,aw/search-map)
    ("t" "tab" . ,aw/tab-map)
    ("u" "toggle" . ,aw/toggle-map)
    ("w" "window" . ,aw/window-map)
    ("z" "spelling" . ,aw/spell-map))
  "Leader groups as (KEY LABEL . KEYMAP).")
(defun aw/leader-group (key label map)
  "Put the keymap MAP, titled LABEL, on the leader followed by KEY.
Modules call this for their own group, and add single commands to the maps
above with `define-keymap'.  A module left out leaves no dead keys."
  (setf (alist-get key aw/leader-groups nil nil #'equal) (cons label map))
  (keymap-global-set (concat "C-c " key) (cons label map)))
(dolist (group aw/leader-groups)
  (aw/leader-group (car group) (cadr group) (cddr group)))

(keymap-global-set "C-c SPC" #'execute-extended-command)
(keymap-global-set "C-c e" #'embark-act)
(keymap-global-set "C-c ." #'embark-dwim)
(keymap-global-set "C-c '" #'popper-toggle)
(keymap-global-set "C-c y" #'consult-yank-pop)
(keymap-global-set "C-x C-b" #'consult-buffer) ; SPC x b

(require 'aw-tools (locate-user-emacs-file "lisp/aw-tools.el"))
(dolist (command '(aw/workspace-open aw/workspace-save aw/workspace-restore))
  (autoload command (locate-user-emacs-file "lisp/aw-workspaces.el") nil t))

(defun aw/refresh-key-labels ()
  "Give Which-Key the titles of the shortcut guide."
  (interactive)
  (aw/which-key-labels (aw/key-catalog)))
(add-hook 'elpaca-after-init-hook #'aw/refresh-key-labels 90)
