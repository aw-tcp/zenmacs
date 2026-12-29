;;; navigation.el -*- lexical-binding: t; -*-
;; Generated from navigation.org -- do not edit.

(use-package consult
  :ensure t
  :demand t
  :bind (:map isearch-mode-map
         ("M-s l" . consult-line)
         :map minibuffer-local-map
         ("C-c C-r" . consult-history))
  :custom
  (consult-narrow-key "<")
  ;; Include hidden files (dotfiles), but never the contents of .git.
  (consult-ripgrep-args
   '("rg --null --line-buffered --color=never --max-columns=1000"
     "--path-separator / --smart-case --no-heading --with-filename"
     "--line-number --search-zip --hidden --glob !.git/"))
  (consult-fd-args
   '((if (executable-find "fdfind" 'remote) "fdfind" "fd")
     "--full-path --color=never --hidden --exclude .git"))
  (register-preview-delay 0.4)
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
  :config
  (advice-add 'register-preview :override #'consult-register-window)
  (defun zen/search-next ()
    "Go to the next match, or bring back the last search if there is none written."
    (interactive)
    (if (string-empty-p (minibuffer-contents-no-properties))
        (previous-history-element 1)
      (vertico-next)))
  (defun zen/search-previous ()
    "Go to the previous match, or bring back the last search if there is none written."
    (interactive)
    (if (string-empty-p (minibuffer-contents-no-properties))
        (previous-history-element 1)
      (vertico-previous)))
  (consult-customize consult-line
                     :keymap (define-keymap "C-s" #'zen/search-next "C-r" #'zen/search-previous))
  ;; Previews that open files wait for a pause; buffers are immediate.
  (consult-customize
   consult-theme :preview-key '(:debounce 0.2 any)
   consult-ripgrep consult-git-grep consult-grep consult-man
   consult-bookmark consult-recent-file consult-xref
   consult-source-bookmark consult-source-file-register
   consult-source-recent-file consult-source-project-recent-file
   :preview-key '(:debounce 0.4 any))
  ;; Consult appends an invisible suffix to lines; without this "x$" fails.
  (defun zen/orderless-consult-eol (component _index _total)
    "Make `$' at the end of COMPONENT mean end of line in Consult."
    (when (and (length> component 1) (string-suffix-p "$" component))
      (cons #'orderless-regexp
            (concat (substring component 0 -1)
                    (format "[%c-%c]*$" consult--tofu-char
                            (+ consult--tofu-char consult--tofu-range -1))))))
  (add-to-list 'orderless-style-dispatchers #'zen/orderless-consult-eol)
  (defun zen/search-here ()
    "Search the project for the selection, or for the symbol at point."
    (interactive)
    (let ((text (if (use-region-p)
                    (buffer-substring-no-properties (region-beginning) (region-end))
                  (thing-at-point 'symbol t))))
      (when (or (null text) (string-match-p "\n" text))
        (user-error "Select part of a line, or put the cursor on a word"))
      (when (use-region-p) (deactivate-mark))
      (consult-ripgrep nil (regexp-quote text))))
  (consult-customize zen/search-here :preview-key '(:debounce 0.4 any))
  ;; Consult's own autoload lacks the interactive flag, so keys would fail.
  (autoload 'consult-compile-error "consult-compile" nil t)
  (meow-normal-define-key '("/" . consult-line)))

(use-package visual-replace
  :ensure t
  :commands (visual-replace visual-replace-regexp)
  :custom
  (visual-replace-display-total t)
  (visual-replace-min-length 2)
  (visual-replace-show-mode-map-help nil) ; Nothing pops up while you think.
  :custom-face
  ;; The default is black on red.
  (visual-replace-delete-match ((t (:inherit diff-refine-removed :strike-through t))))
  (visual-replace-replacement ((t (:inherit diff-refine-added))))
  :config
  (keymap-set visual-replace-mode-map "C-c C-o"
              (cons "options" visual-replace-secondary-mode-map)))

(use-package embark
  :ensure t
  :demand t
  :bind (("C-h B" . embark-bindings)
         :map minibuffer-local-map
         ("C-." . embark-act)
         ("C-c C-e" . embark-export)    ; Turn the results into an editable buffer.
         ("C-c C-l" . embark-collect))
  :custom
  (embark-mixed-indicator-delay 0.4)
  (embark-quit-after-action '((kill-buffer . nil) (t . t)))
  :config
  (add-hook 'context-menu-functions #'embark-context-menu 100)
  ;; C-h after a prefix (C-x C-h) opens a searchable list of bindings.
  ;; Which-key replaces this command when enabled, so set it afterwards.
  (add-hook 'which-key-mode-hook
            (lambda () (setq prefix-help-command #'embark-prefix-help-command))
            90)
  (add-to-list 'display-buffer-alist
               '("\\`\\*Embark Collect \\(Live\\|Completions\\)\\*"
                 nil (window-parameters (mode-line-format . none)))))

(use-package embark-consult
  :ensure t
  :after (embark consult)
  :demand t) ; It previews the lines of Embark Collect by itself.

(use-package wgrep
  :ensure t
  :defer t
  :custom
  (wgrep-auto-save-buffer t))       ; Saving the grep buffer writes every file.

(use-package sudo-edit
  :ensure t
  :commands (sudo-edit sudo-edit-find-file))

(use-package consult-dir
  :ensure t
  :bind (:map minibuffer-local-filename-completion-map
         ("C-c C-d" . consult-dir)
         ("C-c C-j" . consult-dir-jump-file)))

(use-package async
  :ensure t
  :after dired
  :custom
  (dired-async-skip-fast t)
  (dired-async-large-file-warning-threshold nil) ; Big files are the whole point.
  ;; The default is a fixed name in /tmp, which anyone could create first.
  (dired-async-log-file (locate-user-emacs-file "var/dired-async.log"))
  ;; The default waits three seconds on the mode line.
  (dired-async-message-function
   (lambda (text _face &rest args) (apply #'message text args)))
  :config
  (dired-async-mode 1))

(use-package avy
  :ensure t
  :demand t
  :bind (:map isearch-mode-map
         ("C-'" . avy-isearch))
  :custom
  (avy-timeout-seconds 0.35)
  (avy-all-windows t)
  (avy-background t)
  (avy-single-candidate-jump t)
  :config
  ;; With the hints on screen, "." before picking runs Embark at that point.
  (defun zen/avy-action-embark (pt)
    "Run `embark-act' at PT and return to the original position."
    (unwind-protect
        (save-excursion (goto-char pt) (embark-act))
      (select-window (cdr (ring-ref avy-ring 0))))
    t)
  (setf (alist-get ?. avy-dispatch-alist) #'zen/avy-action-embark)
  (meow-normal-define-key '("F" . avy-goto-char-timer)
                          '("T" . avy-goto-line)))

(use-package winner
  :ensure nil
  :demand t
  :custom
  (winner-dont-bind-my-keys t) ; It would take C-c <left> and <right> from Org.
  (winner-boring-buffers '("*Completions*" "*Compile-Log*" "*Buffer List*"))
  (winner-boring-buffers-regexp "\\` \\*\\|\\`\\*Embark ")
  :config
  (defvar-keymap zen/winner-map
    :doc "Keys that keep walking through the layouts."
    "u" #'zen/winner-undo
    "r" #'zen/winner-redo
    "<left>" #'zen/winner-undo
    "<right>" #'zen/winner-redo)
  (defun zen/winner-undo ()
    "Restore the previous layout; u/r or arrows continue."
    (interactive)
    (setq this-command 'winner-undo) ; Keep Winner's undo sequence.
    (winner-undo)
    (set-transient-map zen/winner-map))
  (defun zen/winner-redo ()
    "Return to the layout before undoing; u/r or arrows continue."
    (interactive)
    (setq this-command 'winner-redo)
    (winner-redo)
    (set-transient-map zen/winner-map))
  (winner-mode 1))

(use-package ace-window
  :ensure t
  :demand t
  :custom
  (aw-keys '(?a ?s ?d ?f ?g ?h ?k ?l)) ; Home row; j is one of the actions.
  (aw-scope 'visible)
  :custom-face
  (aw-leading-char-face ((t (:inherit error :weight bold :height 2.0)))))

(use-package project
  :ensure nil
  :defer t
  :custom
  (project-vc-extra-root-markers '(".project"))
  (project-switch-commands
   '((project-find-file "File" ?f)
     (consult-ripgrep "Search" ?s)
     (consult-project-buffer "Buffer" ?b)
     (project-dired "Dired" ?d)
     (project-compile "Compile" ?c))))

(defun zen/project-root-of (buffer)
  "Return the project root of BUFFER, without asking remote hosts."
  (with-current-buffer buffer
    (unless (file-remote-p default-directory)
      (when-let* ((project (project-current)))
        (project-root project)))))

(use-package popper
  :ensure t
  :demand t
  :custom
  (popper-mode-line nil)
  (popper-display-function #'zen/popper-display)
  (popper-group-function (lambda () (zen/project-root-of (current-buffer))))
  (popper-window-height
   (lambda (window)
     (if (with-current-buffer (window-buffer window)
           (derived-mode-p 'ghostel-mode))
         (floor (* 0.4 (frame-height)))
       (popper--fit-window-height window))))
  (popper-reference-buffers
   '("\\`\\*Messages\\*\\'"
     "\\`\\*Warnings\\*\\'"
     "\\`\\*Backtrace\\*\\'"
     "\\`\\*eldoc"
     "\\`\\*Flymake diagnostics"
     "\\`\\*Async Shell Command\\*"
     "\\`\\*Shell Command Output\\*"
     "\\`\\*REPL "
     "\\`\\*Run\\*"
     "Output\\*\\'"
     help-mode
     helpful-mode
     apropos-mode
     compilation-mode
     shell-mode
     ghostel-mode
     eshell-mode
     inferior-python-mode))
  :init
  (defun zen/popper-display (buffer &optional alist)
    "Show BUFFER as a popup with ALIST and select it, unless it holds warnings.
Warnings arrive on their own, so they must not take the focus.  Worse, the
native compiler looks for warnings in the current buffer: selecting this one
makes it read its own output, and Emacs hangs."
    (if (equal (buffer-name (get-buffer buffer)) "*Warnings*")
        (popper-display-popup-at-bottom buffer alist)
      (popper-select-popup-at-bottom buffer alist)))
  :config
  (popper-mode 1)
  (popper-echo-mode 1)) ; List the other popups in the echo area.

(use-package ibuffer
  :ensure nil
  :defer t
  :custom
  (ibuffer-expert t) ; Only ask before killing modified buffers.
  (ibuffer-human-readable-size t)
  (ibuffer-show-empty-filter-groups nil)
  (ibuffer-use-header-line 'title) ; Column titles stay visible while scrolling.
  (ibuffer-display-summary nil)
  (ibuffer-eliding-string "›") ; "…" and "●" take two columns in this font.
  (ibuffer-modified-char ?•)
  (ibuffer-formats '((mark modified read-only " " (icon 2 2)
                           (name 36 36 :left :elide) "  "
                           (zen-age 5 5 :right) "  "
                           (mode+ 16 16 :left :elide) "  " zen-place)
                     (mark modified read-only locked " " (icon 2 2)
                           (name 36 -1) "  " (size 8 -1 :right) "  "
                           filename-and-process)))
  :hook (ibuffer . zen/ibuffer-group)
  :config
  (require 'ibuf-ext)
  (require 'ibuf-macs)
  (define-ibuffer-column zen-age
    (:name "Seen" :inline t :props ('font-lock-face 'shadow))
    (zen/ibuffer-age buffer))
  (define-ibuffer-column zen-place
    (:name "Place" :props ('font-lock-face 'shadow))
    (zen/ibuffer-place buffer))
  (advice-add 'ibuffer-insert-filter-group :around #'zen/ibuffer-heading))

;; Only for its `icon' and `mode+' columns: its mode would replace the formats above.
(use-package nerd-icons-ibuffer
  :ensure t
  :after ibuffer
  :demand t
  :custom-face
  (nerd-icons-ibuffer-mode-face ((t (:inherit shadow)))))

(defun zen/ibuffer-age (buffer)
  "Return how long ago BUFFER was last shown, such as \"5m\"."
  (if-let* ((time (buffer-local-value 'buffer-display-time buffer)))
      (let ((seconds (float-time (time-since time))))
        (cond ((< seconds 60) "now")
              ((< seconds 3600) (format "%dm" (/ seconds 60)))
              ((< seconds 86400) (format "%dh" (/ seconds 3600)))
              (t (format "%dd" (/ seconds 86400)))))
    ""))

(defun zen/ibuffer-place (buffer)
  "Return the folder of BUFFER inside its project, or its process status."
  (with-current-buffer buffer
    (if-let* ((file (or buffer-file-name
                        (and (derived-mode-p 'dired-mode) default-directory))))
        (let ((folder (file-name-directory file))
              (root (zen/project-root-of buffer)))
          (if (and root (file-in-directory-p folder root))
              (string-remove-prefix "./" (file-relative-name folder root))
            (abbreviate-file-name folder)))
      (if-let* ((process (get-buffer-process buffer)))
          (symbol-name (process-status process))
        ""))))

(defun zen/ibuffer-heading (insert name display filter format buffers)
  "Call INSERT, then dress the title of the group NAME.
DISPLAY, FILTER, FORMAT and BUFFERS are its other arguments.  The brackets are
only covered, because Ibuffer relies on the text and its properties."
  (let ((start (point)))
    (funcall insert name display filter format buffers)
    (save-excursion
      (goto-char start)
      (let ((end (line-end-position))
            (icon (pcase name
                    ("Files" "nf-oct-file")
                    ("Emacs" "nf-custom-emacs")
                    (_ "nf-oct-repo"))))
        (put-text-property
         start (+ start 2) 'display
         (concat (if (string-prefix-p "nf-oct" icon)
                     (nerd-icons-octicon icon :face 'ibuffer-filter-group-name)
                   (nerd-icons-sucicon icon :face 'ibuffer-filter-group-name))
                 " "))
        (put-text-property
         (- end 2) end 'display
         (if buffers (propertize (format "  %d" (length buffers)) 'face 'shadow) ""))
        ;; Space above the title, without a blank line to step over.
        (put-text-property end (1+ end) 'line-height 1.7)))))

(defun zen/ibuffer-group ()
  "Group the buffer list by project, then loose files, then the rest."
  (setq ibuffer-filter-groups
        (append
         (mapcar (lambda (root)
                   (cons (abbreviate-file-name (directory-file-name root))
                         `((predicate . (equal (zen/project-root-of (current-buffer))
                                               ,root)))))
                 (sort (delete-dups (delq nil (mapcar #'zen/project-root-of (buffer-list))))
                       #'string<))
         '(("Files" (predicate . (or buffer-file-name (derived-mode-p 'dired-mode))))
           ("Emacs" (predicate . t)))))
  (ibuffer-update nil t))
