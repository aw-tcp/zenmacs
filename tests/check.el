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
(defconst zen-test/root (file-name-directory (directory-file-name (file-name-directory load-file-name))))
(add-to-list 'load-path (expand-file-name "lisp" zen-test/root))
(defconst zen-test/modules '(prog git org reading mail terminal media agent security bitwarden))

(defun zen-test/insert-source ()
  "Insert the whole configuration in the order it loads."
  (dolist (file (append '("early-init" "core/startup" "core/base" "core/packages" "core/completion"
                          "core/navigation" "core/keys" "core/appearance" "core/tools")
                        (mapcar (lambda (module) (format "modules/%s" module)) zen-test/modules)
                        '("core/session")))
    (goto-char (point-max))
    (insert-file-contents (expand-file-name (concat file ".el") zen-test/root)))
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
                   eglot flymake dape hideshow)) (require feature))
;; mu4e comes from the system, which may not have it.
(unless (require 'mu4e-autoloads nil t)
  (dolist (command '(mu4e mu4e-compose-new)) (autoload command "mu4e" nil t)))

;; Load the command definitions and the key block, but no session hooks,
;; agenda, mail or other settings of the daemon.
(let ((user-emacs-directory zen-test/root))
  (with-temp-buffer
    (zen-test/insert-source)
    (emacs-lisp-mode)
    (check-parens)
    (while (re-search-forward "^[ \t]*(defun zen/" nil t)
      (beginning-of-line) (eval (read (current-buffer)) t))
    (goto-char (point-min))
    (search-forward "(defvar-keymap zen/buffer-map")
    (beginning-of-line)
    (let ((start (point)))
      (search-forward "(autoload command (locate-user-emacs-file \"lisp/zen-workspaces.el\"")
      (end-of-line)
      (eval-region start (point)))
    ;; The keys each module adds.
    (while (re-search-forward (rx bol "(" (or "defvar-keymap zen/" "define-keymap :keymap zen/"
                                              "keymap-set zen/" "zen/leader-group "))
                              nil t)
      (beginning-of-line) (eval (read (current-buffer)) t))
    (goto-char (point-min))
    (search-forward "(use-package agent-shell\n")
    (search-forward ":bind ")
    (let ((binding (read (current-buffer)))) (keymap-global-set (car binding) (cdr binding)))))

(defun zen-test/keypad-command (keys)
  "Send KEYS through the real dispatcher, catching the final call."
  (let ((meow--keypad-keys nil) (meow--keypad-base-keymap nil)
        (meow-keypad-message nil) (meow--keypad-help nil)
        (meow-keypad-leader-transparent nil) (meow-keypad-key-undefined-function nil) result)
    (cl-letf (((symbol-function 'meow--keypad-quit) #'ignore)
              ((symbol-function 'meow--keypad-display-message) #'ignore)
              ((symbol-function 'meow--keypad-clear-message) #'ignore)
              ((symbol-function 'meow--keypad-execute) (lambda (cmd) (setq result cmd))))
      (mapc #'meow--keypad-handle-input-event (kbd keys)) result)))

(ert-deftest zen-bindings-effective-leaders ()
  (let ((catalog (zen/key-catalog)) (total 0))
    (dolist (group zen/leader-groups)
      (cl-loop for k from 33 to 126 for cmd = (lookup-key (cddr group) (vector k))
               when (and cmd (not (keymapp cmd))) do
               (let* ((keys (format "%s %c" (car group) k))
                      (entry (cl-find (concat "SPC " keys) catalog :key (lambda (entry) (plist-get entry :key)) :test #'equal)))
                 (ert-info ((format "%s → %S" keys cmd))
                   (should (commandp cmd))
                   ;; What is on the key, before `zen/better-commands' puts another in its place.
                   (should (eq cmd (keymap-lookup global-map (concat "C-c " keys) nil t)))
                   (should (memq (zen-test/keypad-command keys)
                                 (list cmd (command-remapping cmd))))
                   (should (equal cmd (plist-get entry :command)))
                   (cl-incf total)))))
    (message "%d group shortcuts, %d entries in the guide" total (length catalog))
    (should (>= total 260))))

(ert-deftest zen-bindings-one-key-per-command ()
  "No command has two keys in the leader, not even through an alias."
  (let (seen)
    (dolist (entry (zen/key-catalog))
      (let ((command (plist-get entry :command)) (key (plist-get entry :key)))
        (while (and (symbolp command) (symbolp (symbol-function command)) (symbol-function command))
          (setq command (symbol-function command)))
        (ert-info ((format "%s and %s → %s" (alist-get command seen) key command))
          (should-not (alist-get command seen)))
        (push (cons command key) seen))))
  (should-not (keymap-lookup global-map "M-o")))

(ert-deftest zen-bindings-compatibility ()
  (dolist (pair '(("C-x C-f" . find-file) ("C-x C-s" . save-buffer)
                  ("C-x t RET" . tab-switch) ("C-x t C-r" . find-file-read-only-other-tab)
                  ("C-x t n" . tab-duplicate) ("C-c SPC" . execute-extended-command)
                  ("C-c w ." . zen/layout) ("C-c k g" . zen/key-guide)))
    (should (eq (keymap-lookup global-map (car pair)) (cdr pair))))
  (dolist (key '("SPC" "a" "e" "." "'" "y"))
    (should (eq (zen-test/keypad-command key) (keymap-lookup global-map (concat "C-c " key))))))

(ert-deftest zen-bindings-layout ()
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

(ert-deftest zen-bindings-whole-layout ()
  (save-window-excursion
    (delete-other-windows)
    (switch-to-buffer (get-buffer-create "zen-a"))
    (split-window-right)
    (set-window-buffer (next-window) (get-buffer-create "zen-b"))
    (let ((beside (lambda (side) (when-let* ((window (window-in-direction side (get-buffer-window "zen-a"))))
                                   (buffer-name (window-buffer window))))))
      (unwind-protect
          (progn
            (should (equal "zen-b" (funcall beside 'right)))
            (execute-kbd-macro (kbd "C-c w m"))
            (should (equal "zen-b" (funcall beside 'left)))
            (execute-kbd-macro (kbd "C-c w t"))
            (should-not (or (funcall beside 'left) (funcall beside 'right)))
            ;; In the layer, one after the other.
            (execute-kbd-macro (kbd "C-c w . t m q"))
            (should (equal "zen-b" (funcall beside 'right))))
        (kill-buffer "zen-a") (kill-buffer "zen-b")))))

(ert-deftest zen-layout-works-with-centered-text ()
  ;; Olivetti splits windows with a function of four arguments, one too few.
  (save-window-excursion
    (delete-other-windows)
    (split-window-below)
    (let ((windows (window-list)))
      (unwind-protect
          (progn
            (dolist (window windows)
              (set-window-parameter window 'split-window
                                    (lambda (&optional window size side pixelwise)
                                      (split-window window size side pixelwise))))
            (window-layout-transpose)
            (should (= 2 (count-windows)))
            (should (window-in-direction 'right (frame-first-window)))
            ;; Any error leaves the windows alone.
            (should-error (zen/rearrange-windows
                           (lambda () (delete-other-windows) (error "Stop"))))
            (should (= 2 (count-windows))))
        (dolist (window (append windows (window-list)))
          (set-window-parameter window 'split-window nil))))))

(ert-deftest zen-tangle-reproducible ()
  (let ((default-directory (file-name-as-directory (make-temp-file "emacs-tangle-" t))))
    (unwind-protect
        (progn
          (dolist (folder '("core" "modules"))
            (make-directory folder)
            (dolist (file (directory-files (expand-file-name folder zen-test/root) nil "\\.org\\'"))
              (copy-file (expand-file-name (concat folder "/" file) zen-test/root)
                         (concat folder "/" file))
              (org-babel-tangle-file (concat folder "/" file))))
          (dolist (file (append '("early-init.el" "templates.eld" "banner.txt")
                                (file-expand-wildcards "core/*.el")
                                (file-expand-wildcards "modules/*.el")))
            (should (equal (with-temp-buffer (insert-file-contents-literally file) (buffer-string))
                           (with-temp-buffer (insert-file-contents-literally (expand-file-name file zen-test/root)) (buffer-string))))))
      (delete-directory default-directory t))))

(setq temporary-file-directory (file-name-as-directory (file-truename temporary-file-directory))) ; A link on macOS.
(dolist (file (directory-files (expand-file-name "tests" zen-test/root) t "-test\\.el\\'")) (load file nil t))
(ert-run-tests-batch-and-exit "^zen[-/]")
