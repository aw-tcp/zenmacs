;;; check.el --- Tests of the installed key maps, without the daemon -*- lexical-binding: t; -*-
;; In the root: emacs -Q --batch -l tests/check.el
;; The packages come from the installed Emacs folder, or from the one named by
;; the variable ZENMACS_PACKAGES (its elpaca/builds/).
(require 'ert)
(require 'org)
(require 'savehist)
(require 'project)
(require 'vc-hooks)
(unless noninteractive (error "Use emacs -Q --batch"))
(defconst aw-test/root (file-name-directory (directory-file-name (file-name-directory load-file-name))))
(add-to-list 'load-path (expand-file-name "lisp" aw-test/root))
(defconst aw-test/modules '(prog git org reading mail terminal media agent))

(defun aw-test/insert-source ()
  "Insert the whole configuration in the order it loads."
  (dolist (file (append '("core/startup" "core/base" "core/packages" "core/completion"
                          "core/navigation" "core/keys" "core/appearance" "core/tools")
                        (mapcar (lambda (module) (format "modules/%s" module)) aw-test/modules)
                        '("core/session")))
    (goto-char (point-max))
    (insert-file-contents (expand-file-name (concat file ".el") aw-test/root)))
  (goto-char (point-min)))

;; Only packages already built: never start Elpaca nor download anything.
(let* ((builds (expand-file-name "elpaca/builds/"
                                 (or (getenv "ZENMACS_PACKAGES") user-emacs-directory)))
       (dirs (directory-files builds t "^[^.]+$")))
  (dolist (dir dirs) (when (file-directory-p dir) (push dir load-path)))
  (dolist (dir dirs)
    (when (file-directory-p dir)
      (dolist (file (directory-files dir t "-autoloads\\.el\\'")) (load file nil t)))))
(add-to-list 'load-path "/usr/share/emacs/site-lisp/mu4e")
(dolist (feature '(meow cape tempel consult consult-compile jinx diff-hl popper
                   eglot flymake dape hideshow mu4e-autoloads)) (require feature))

;; Load the command definitions and the key block, but no session hooks,
;; agenda, mail or other settings of the daemon.
(let ((user-emacs-directory aw-test/root))
  (with-temp-buffer
    (aw-test/insert-source)
    (emacs-lisp-mode)
    (check-parens)
    (while (re-search-forward "^[ \t]*(defun aw/" nil t)
      (beginning-of-line) (eval (read (current-buffer)) t))
    (goto-char (point-min))
    (search-forward "(defvar-keymap aw/buffer-map")
    (beginning-of-line)
    (let ((start (point)))
      (search-forward "(autoload command (locate-user-emacs-file \"lisp/aw-workspaces.el\"")
      (end-of-line)
      (eval-region start (point)))
    ;; The keys each module adds.
    (while (re-search-forward (rx bol "(" (or "defvar-keymap aw/" "define-keymap :keymap aw/"
                                              "keymap-set aw/" "aw/leader-group "))
                              nil t)
      (beginning-of-line) (eval (read (current-buffer)) t))
    (goto-char (point-min))
    (search-forward "(use-package agent-shell\n")
    (search-forward ":bind ")
    (let ((binding (read (current-buffer)))) (keymap-global-set (car binding) (cdr binding)))))

(defun aw-test/keypad-command (keys)
  "Send KEYS through the real dispatcher, catching the final call."
  (let ((meow--keypad-keys nil) (meow--keypad-base-keymap nil)
        (meow-keypad-message nil) (meow--keypad-help nil)
        (meow-keypad-leader-transparent nil) (meow-keypad-key-undefined-function nil) result)
    (cl-letf (((symbol-function 'meow--keypad-quit) #'ignore)
              ((symbol-function 'meow--keypad-display-message) #'ignore)
              ((symbol-function 'meow--keypad-clear-message) #'ignore)
              ((symbol-function 'meow--keypad-execute) (lambda (cmd) (setq result cmd))))
      (mapc #'meow--keypad-handle-input-event (kbd keys)) result)))

(ert-deftest aw-bindings-effective-leaders ()
  (let ((catalog (aw/key-catalog)) (total 0))
    (dolist (group aw/leader-groups)
      (cl-loop for k from 33 to 126 for cmd = (lookup-key (cddr group) (vector k))
               when (and cmd (not (keymapp cmd))) do
               (let* ((keys (format "%s %c" (car group) k))
                      (entry (cl-find (concat "SPC " keys) catalog :key (lambda (entry) (plist-get entry :key)) :test #'equal)))
                 (ert-info ((format "%s → %S" keys cmd))
                   (should (commandp cmd))
                   (should (eq cmd (keymap-lookup global-map (concat "C-c " keys))))
                   (should (eq cmd (aw-test/keypad-command keys)))
                   (should (equal cmd (plist-get entry :command)))
                   (cl-incf total)))))
    (message "%d group shortcuts, %d entries in the guide" total (length catalog))
    (should (>= total 260))))

(ert-deftest aw-bindings-one-key-per-command ()
  "No command has two keys in the leader, not even through an alias."
  (let (seen)
    (dolist (entry (aw/key-catalog))
      (let ((command (plist-get entry :command)) (key (plist-get entry :key)))
        (while (and (symbolp command) (symbolp (symbol-function command)) (symbol-function command))
          (setq command (symbol-function command)))
        (ert-info ((format "%s and %s → %s" (alist-get command seen) key command))
          (should-not (alist-get command seen)))
        (push (cons command key) seen))))
  (should-not (keymap-lookup global-map "M-o")))

(ert-deftest aw-bindings-compatibility ()
  (dolist (pair '(("C-x C-f" . find-file) ("C-x C-s" . save-buffer)
                  ("C-x t RET" . tab-switch) ("C-x t C-r" . find-file-read-only-other-tab)
                  ("C-x t n" . tab-duplicate) ("C-c SPC" . execute-extended-command)
                  ("C-c w ." . aw/layout) ("C-c k g" . aw/key-guide)))
    (should (eq (keymap-lookup global-map (car pair)) (cdr pair))))
  (dolist (key '("SPC" "a" "e" "." "'" "y"))
    (should (eq (aw-test/keypad-command key) (keymap-lookup global-map (concat "C-c " key))))))

(ert-deftest aw-bindings-layout ()
  (save-window-excursion
    (delete-other-windows)
    (let ((left (selected-window)) (buffer (current-buffer)))
      (execute-kbd-macro (kbd "C-c w v"))
      (should (eq left (window-in-direction 'left)))
      (let ((size (window-total-width)))
        (execute-kbd-macro (kbd "C-c w . h l > q"))
        (should (> (window-total-width) size))
        (should-not overriding-terminal-local-map))
      (execute-kbd-macro (kbd "C-c w . = 0"))
      (should (= (count-windows) 1))
      (should (buffer-live-p buffer)))))

(ert-deftest aw-tangle-reproducible ()
  (let ((default-directory (file-name-as-directory (make-temp-file "emacs-tangle-" t))))
    (unwind-protect
        (progn
          (dolist (folder '("core" "modules"))
            (make-directory folder)
            (dolist (file (directory-files (expand-file-name folder aw-test/root) nil "\\.org\\'"))
              (copy-file (expand-file-name (concat folder "/" file) aw-test/root)
                         (concat folder "/" file))
              (org-babel-tangle-file (concat folder "/" file))))
          (dolist (file (append '("early-init.el" "templates.eld" "banner.txt")
                                (file-expand-wildcards "core/*.el")
                                (file-expand-wildcards "modules/*.el")))
            (should (equal (with-temp-buffer (insert-file-contents-literally file) (buffer-string))
                           (with-temp-buffer (insert-file-contents-literally (expand-file-name file aw-test/root)) (buffer-string))))))
      (delete-directory default-directory t))))

(dolist (file (directory-files (expand-file-name "tests" aw-test/root) t "-test\\.el\\'")) (load file nil t))
(ert-run-tests-batch-and-exit "^aw[-/]")
