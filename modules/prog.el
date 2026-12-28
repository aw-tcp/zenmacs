;;; prog.el -*- lexical-binding: t; -*-
;; Generated from prog.org -- do not edit.

(use-package envrc
  :ensure t
  :if (executable-find "direnv")
  :hook (elpaca-after-init . envrc-global-mode))

(defvar zen/eglot-servers
  '((python-base-mode . "ty")
    (c-ts-base-mode . "clangd")
    (lua-ts-mode . "lua-language-server")
    (bash-ts-mode . "bash-language-server")
    (js-base-mode . "tsc")
    (typescript-ts-base-mode . "tsc")
    (json-ts-mode . "vscode-json-language-server")
    (html-mode . "vscode-html-language-server")
    (css-base-mode . "vscode-css-language-server")
    (yaml-ts-mode . "yaml-language-server")
    (go-ts-mode . "gopls")
    (rust-ts-mode . "rust-analyzer")
    (qml-ts-mode . "qmlls"))
  "Server program needed to start Eglot in each mode.")

(defun zen/eglot-running-p (server project)
  "Return non-nil if the program SERVER already serves PROJECT.
It takes in new files by itself once connected.  Starting another one before
that deletes the log of the first, whose connection then fails."
  (seq-some (lambda (process)
              ;; Pipes, such as the one for the errors, have no command.
              (when-let* ((program (car-safe (process-command process))))
                (and (process-live-p process)
                     (string-prefix-p (format "EGLOT (%s/" (project-name project))
                                      (process-name process))
                     (equal (file-name-nondirectory program) server))))
            (process-list)))

(defun zen/eglot-maybe ()
  "Start Eglot if this is a project file and its server is installed."
  (when-let* ((file buffer-file-name)
              ((not (file-remote-p file)))
              (server (cdr (seq-find (lambda (entry) (derived-mode-p (car entry)))
                                     zen/eglot-servers)))
              ((executable-find server))
              (project (project-current))
              ;; Never let a server index the whole home directory.
              ((not (file-equal-p (project-root project) "~/")))
              ((not (zen/eglot-running-p server project))))
    (eglot-ensure)))

(use-package eglot
  :ensure nil
  :hook ((prog-mode text-mode) . zen/eglot-maybe)
  :commands (eglot-rename eglot-code-actions eglot-code-action-organize-imports
             eglot-find-implementation eglot-find-typeDefinition
             eglot-find-declaration eglot-inlay-hints-mode
             eglot-reconnect eglot-shutdown)
  :custom
  (eglot-sync-connect nil)      ; Never block while the server starts.
  (eglot-autoshutdown t)        ; Stop it with the last buffer.
  (eglot-extend-to-xref t)      ; Keep working in library files.
  (eglot-events-buffer-config '(:size 0 :format short)) ; No log: faster.
  :config
  ;; Refresh candidates as you type instead of reusing stale ones.
  (advice-add 'eglot-completion-at-point :around #'cape-wrap-buster)
  ;; TypeScript 7 ships its own native server.
  (add-to-list 'eglot-server-programs
               '(((js-mode :language-id "javascript")
                  (js-ts-mode :language-id "javascript")
                  (tsx-ts-mode :language-id "typescriptreact")
                  (typescript-ts-mode :language-id "typescript"))
                 . ("tsc" "--lsp" "--stdio")))
  ;; Eglot has no entry for it.  Some systems leave the server out of Qt;
  ;; without it nothing starts and qmllint checks the file instead.
  (add-to-list 'eglot-server-programs '(qml-ts-mode . ("qmlls")))
  ;; These servers only report problems when asked to.
  (setq-default eglot-workspace-configuration
                '(:json (:validate (:enable t))
                  :css (:validate t)
                  :scss (:validate t)
                  :less (:validate t)
                  :html (:validate (:scripts t :styles t)))))

(use-package consult-eglot
  :ensure t
  :commands consult-eglot-symbols)

(use-package meow-tree-sitter
  :ensure t
  :demand t
  :config
  (meow-tree-sitter-register-defaults)
  (meow-normal-define-key '("o" . meow-tree-sitter-node)))

(use-package hideshow
  :ensure nil
  :commands (hs-toggle-hiding hs-toggle-all))

(use-package compile
  :ensure nil
  :defer t
  :custom
  (compilation-scroll-output 'first-error)
  (compilation-always-kill t) ; Compiling again replaces the running one.
  ;; Save without asking, but only the files below the folder compiled.
  (compilation-ask-about-save nil)
  (compilation-save-buffers-predicate #'save-some-buffers-root)
  :hook (compilation-filter . ansi-color-compilation-filter))

(use-package flymake
  :ensure nil
  :hook ((sh-base-mode . flymake-mode)
         (python-base-mode . zen/ruff-setup))
  :commands (flymake-goto-next-error flymake-goto-prev-error
             flymake-show-project-diagnostics)
  :custom
  (flymake-show-diagnostics-at-end-of-line 'short)
  :init
  (defun zen/ruff-setup ()
    "Check this Python file with Ruff, if it is installed."
    (when (and buffer-file-name (not (file-remote-p buffer-file-name))
               (executable-find "ruff"))
      ;; The name of the file lets Ruff follow the rules written for its folder.
      (setq-local python-flymake-command
                  (list "ruff" "check" "--quiet" "--output-format=concise"
                        (concat "--stdin-filename=" buffer-file-name) "-")
                  python-flymake-command-output-pattern
                  (list (concat "^.*?:\\(?1:[0-9]+\\):\\(?2:[0-9]+\\): \\(?3:.*\\)$") 1 2 nil 3))
      (flymake-mode 1)))

  (defun zen/ruff-beside-eglot ()
    "Keep Ruff when Eglot takes over the diagnostics."
    (when (and (derived-mode-p 'python-base-mode) (eglot-managed-p)
               (local-variable-p 'python-flymake-command))
      (add-hook 'flymake-diagnostic-functions #'python-flymake nil t)))
  (add-hook 'eglot-managed-mode-hook #'zen/ruff-beside-eglot))

(use-package eldoc-box
  :ensure t
  :commands (eldoc-box-help-at-point)
  :custom
  (eldoc-box-max-pixel-width 700)
  (eldoc-box-max-pixel-height 500)
  (eldoc-box-clear-with-C-g t))

(defun zen/show-doc ()
  "Show the documentation at point in a box, or in a window on terminals."
  (interactive)
  (if (display-graphic-p)
      (eldoc-box-help-at-point)
    (eldoc-doc-buffer t)))

;; Mine only: Emacs runs ShellCheck and the Elisp compiler on these.  Never add
;; code from other people here.
;; `setq-default': the scratch buffer has its own value, which would be the one
;; changed here.
(setq-default trusted-content
              (append (list (abbreviate-file-name user-emacs-directory)
                            (abbreviate-file-name (file-name-directory zen/user-file))
                            zen/notes-directory)
                      zen/trusted-folders))

(setq eldoc-echo-area-use-multiline-p 3
      eldoc-echo-area-prefer-doc-buffer t)

(defvar zen/debugpy-python (expand-file-name "~/.local/share/dape/venv/bin/python")
  "Python that carries the debugpy adapter.")

(defun zen/debugpy-path ()
  "Return the folder where debugpy lives, to be lent to another Python."
  (car (file-expand-wildcards
        (expand-file-name "~/.local/share/dape/venv/lib/python*/site-packages"))))

(defun zen/project-python ()
  "Return the Python of the current project, or the one of the system."
  (or (when-let* ((root (ignore-errors (dape-cwd)))
                  (python (seq-find #'file-executable-p
                                    (list (expand-file-name ".venv/bin/python" root)
                                          (expand-file-name "venv/bin/python" root)))))
        python)
      (executable-find "python3")
      "python"))

(use-package dape
  :ensure t
  :commands (dape dape-pause dape-continue dape-next dape-step-in dape-step-out
             dape-restart dape-until dape-info dape-repl dape-memory
             dape-disassemble dape-breakpoint-toggle dape-breakpoint-log
             dape-breakpoint-expression dape-breakpoint-hits
             dape-breakpoint-function dape-breakpoint-remove-all
             dape-select-thread dape-select-stack dape-stack-select-up
             dape-stack-select-down dape-watch-dwim dape-evaluate-expression
             dape-disconnect-quit dape-kill dape-quit)
  :custom
  (dape-key-prefix nil)             ; Keys are defined under SPC d.
  (dape-buffer-window-arrangement 'right)
  (dape-default-breakpoints-file (locate-user-emacs-file "var/dape-breakpoints"))
  :hook (kill-emacs . dape-breakpoint-save)
  :config
  ;; The adapter comes from its own environment; the program only borrows
  ;; debugpy from it and otherwise runs under the Python of its project.
  (dolist (name '(debugpy debugpy-module))
    (when-let* ((config (alist-get name dape-configs)))
      (setf (alist-get name dape-configs)
            (thread-first config
                          (plist-put 'command zen/debugpy-python)
                          (plist-put :python #'zen/project-python)
                          (plist-put :env '(:PYTHONPATH zen/debugpy-path))))))
  (dape-breakpoint-load)
  ;; Stepping redraws the source buffer, so the glow would fire on every key.
  (add-hook 'dape-display-source-hook
            (lambda () (setq-local zen/pulse-in-buffer nil))))

(use-package apheleia
  :ensure t
  :demand t
  :config
  (setf (alist-get 'python-mode apheleia-mode-alist) '(ruff-isort ruff)
        (alist-get 'python-ts-mode apheleia-mode-alist) '(ruff-isort ruff))
  ;; Only touch C and C++ in projects that ship a .clang-format.
  (setf (alist-get 'clang-format apheleia-formatters)
        '("clang-format" "--style=file" "--fallback-style=none"
          "-assume-filename"
          (or (apheleia-formatters-local-buffer-file-name)
              (apheleia-formatters-mode-extension)
              ".c")))
  ;; Defined, but left to the folders that ask for it: see below.  qmlformat
  ;; only writes over the file it is given.
  (setf (alist-get 'qmlformat apheleia-formatters)
        '("qmlformat" "--inplace" inplace))
  ;; Follow .editorconfig; otherwise use spaces like the rest of this setup.
  (setf (alist-get 'shfmt apheleia-formatters)
        '("shfmt" "-filename" filepath
          (unless (locate-dominating-file default-directory ".editorconfig")
            (list "-i" (number-to-string sh-basic-offset)))
          "-"))
  (apheleia-global-mode 1))

(use-package qml-ts-mode
  :ensure (qml-ts-mode :host github :repo "xhcoding/qml-ts-mode")
  :mode "\\.qml\\'"
  :custom
  (qml-ts-mode-indent-offset 2)
  :hook ((qml-ts-mode . zen/qmllint-setup)
         (qml-ts-mode . zen/qml-format-setup))
  :init
  (defun zen/qml-format-setup ()
    "Format this file only if its folder asks for it with a .qmlformat.ini.
Left alone, qmlformat spreads every one-line object over four lines and ends
the statements with semicolons, which is not how the files here are written."
    (when (locate-dominating-file default-directory ".qmlformat.ini")
      ;; A formatter chosen here wins over `apheleia-mode-alist'.
      (setq-local apheleia-formatter 'qmlformat))))

(defvar-local zen/qmllint--process nil
  "Running qmllint of this buffer, if any.")

(defun zen/qmllint-diagnostics (output buffer)
  "Turn the qmllint report in OUTPUT into diagnostics for BUFFER."
  (let ((report (with-current-buffer output
                  (goto-char (point-min))
                  (ignore-errors (json-parse-buffer :object-type 'alist)))))
    (with-current-buffer buffer
      (save-restriction
        (widen)
        (mapcan
         (lambda (file)
           (mapcar
            (lambda (warning)
              (let-alist warning
                ;; Offsets are counted in characters, as Emacs counts them.
                (let* ((start (min (point-max) (+ (point-min) .charOffset)))
                       (end (min (point-max) (+ start (max 1 .length)))))
                  (flymake-make-diagnostic
                   buffer start end
                   (pcase .type
                     ("error" :error)
                     ("info" :note)
                     (_ :warning))
                   (format "%s [%s]" .message .id)))))
            (alist-get 'warnings file)))
         (append (alist-get 'files report) nil))))))

(defun zen/qmllint (report-fn &rest _)
  "Give REPORT-FN what qmllint says about the file of this buffer."
  (cond
   ;; The server reports the same problems, and better.
   ((and (fboundp 'eglot-managed-p) (eglot-managed-p)) (funcall report-fn nil))
   ((not (executable-find "qmllint")) (error "Cannot find qmllint"))
   (t
    (when (process-live-p zen/qmllint--process)
      (kill-process zen/qmllint--process))
    (let ((buffer (current-buffer))
          (output (generate-new-buffer " *qmllint*"))
          (file buffer-file-name))
      (setq zen/qmllint--process
            (make-process
             :name "qmllint" :noquery t :connection-type 'pipe :buffer output
             ;; "-" writes the report to the standard output.
             :command (list "qmllint" "--json" "-" file)
             :sentinel
             (lambda (process _event)
               (unless (process-live-p process)
                 (unwind-protect
                     ;; Say nothing when another check already started.
                     (when (and (buffer-live-p buffer)
                                (eq process (buffer-local-value 'zen/qmllint--process
                                                                buffer)))
                       (funcall report-fn (zen/qmllint-diagnostics output buffer)))
                   (kill-buffer output))))))))))

(defun zen/qmllint-setup ()
  "Check this QML file with qmllint after each save.
Qt keeps qmllint out of the usual path; ~/.profile adds it, so a session
started before that change simply goes unchecked."
  (when (and buffer-file-name
             (not (file-remote-p buffer-file-name))
             (trusted-content-p)
             (executable-find "qmllint"))
    ;; Checking between saves would only put the warnings on the wrong lines.
    (setq-local flymake-no-changes-timeout nil)
    (add-hook 'flymake-diagnostic-functions #'zen/qmllint nil t)
    (flymake-mode 1)))

(dolist (command '(zen/repl zen/repl-send zen/repl-send-buffer zen/run-file
                   zen/test-at-point zen/test-file zen/test-all zen/test-again))
  (autoload command (locate-user-emacs-file "lisp/zen-run.el") nil t))

(use-package dtrt-indent
  :ensure t
  ;; Loaded at once: it notices the variables of a file only if it is already there.
  :demand t
  :custom
  (dtrt-indent-verbosity 0)
  :hook (prog-mode . zen/guess-indent)
  :init
  (defun zen/guess-indent ()
    "Guess the indentation of this file, unless its .editorconfig says it."
    (unless (or (null buffer-file-name)
                (and (hash-table-p (bound-and-true-p editorconfig-properties-hash))
                     (or (gethash 'indent_size editorconfig-properties-hash)
                         (gethash 'indent_style editorconfig-properties-hash))))
      ;; Not `dtrt-indent-mode', which leaves shell scripts to a guess of Emacs that
      ;; finds nothing there.  M-x dtrt-indent-undo goes back.
      (dtrt-indent-try-set-offset))))

(use-package ws-butler
  :ensure t
  :hook ((prog-mode conf-mode) . ws-butler-mode))

(defvar-keymap zen/lsp-map
  :doc "Language server, diagnostics and formatting."
  "a" #'eglot-code-actions
  "r" #'eglot-rename
  "o" #'eglot-code-action-organize-imports
  "i" #'eglot-find-implementation
  "t" #'eglot-find-typeDefinition
  "k" #'zen/show-doc
  "K" #'eldoc-doc-buffer
  "d" #'consult-flymake
  "D" #'flymake-show-project-diagnostics
  "n" #'flymake-goto-next-error
  "p" #'flymake-goto-prev-error
  "f" #'apheleia-format-buffer
  "h" #'eglot-inlay-hints-mode
  "s" #'eglot
  "R" #'eglot-reconnect
  "q" #'eglot-shutdown)

(defvar-keymap zen/debug-map
  :doc "Debugger.  After a step, its letter repeats it."
  "d" #'dape
  "?" #'zen/debug-menu
  "b" #'dape-breakpoint-toggle
  "B" #'dape-breakpoint-remove-all
  "l" #'dape-breakpoint-log
  "e" #'dape-breakpoint-expression
  "h" #'dape-breakpoint-hits
  "F" #'dape-breakpoint-function
  "c" #'dape-continue
  "n" #'dape-next
  "s" #'dape-step-in
  "o" #'dape-step-out
  "u" #'dape-until
  "p" #'dape-pause
  "r" #'dape-restart
  "i" #'dape-info
  "R" #'dape-repl
  "w" #'dape-watch-dwim
  "x" #'dape-evaluate-expression
  "m" #'dape-memory
  "M" #'dape-disassemble
  "t" #'dape-select-thread
  "S" #'dape-select-stack
  "<" #'dape-stack-select-up
  ">" #'dape-stack-select-down
  "K" #'dape-kill
  "q" #'dape-quit)

(defvar-keymap zen/run-map
  :doc "REPL and tests."
  "r" #'zen/repl
  "s" #'zen/repl-send
  "b" #'zen/repl-send-buffer
  "x" #'zen/run-file
  "t" #'zen/test-at-point
  "f" #'zen/test-file
  "a" #'zen/test-all
  "l" #'zen/test-again)

(zen/leader-group "l" "language" zen/lsp-map)
(zen/leader-group "R" "run" zen/run-map)
(zen/leader-group "d" "debug" zen/debug-map)
(keymap-set zen/search-map "y" #'consult-eglot-symbols)
(keymap-set zen/toggle-map "f" #'apheleia-mode)
