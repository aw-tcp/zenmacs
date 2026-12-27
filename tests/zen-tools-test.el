;;; zen-tools-test.el --- Tests for the helper commands -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'zen-tools)
(require 'dired)
(require 'which-key)

(ert-deftest zen/zen-mode-restores-local-and-inherited-values ()
  (with-temp-buffer
    (setq-local display-line-numbers 'relative header-line-format '("Title")
                tab-line-format nil olivetti-body-width nil
                split-window-preferred-function #'ignore)
    (let ((calls nil)
          (original mode-line-format))
      (cl-letf (((symbol-function 'olivetti-mode)
                 (lambda (arg)
                   (push arg calls)
                   (setq-local olivetti-mode (> arg 0))
                   (when (< arg 0)
                     (kill-local-variable 'olivetti-body-width)
                     (kill-local-variable 'split-window-preferred-function)))))
        (zen/zen-mode 1)
        (zen/zen-mode 1)
        (should (bound-and-true-p olivetti-mode))
        (should-not (or mode-line-format header-line-format tab-line-format
                        display-line-numbers global-hl-line-mode hl-line-mode))
        (should (local-variable-p 'global-hl-line-mode))
        (zen/zen-mode -1)
        (zen/zen-mode -1))
      (should (equal calls '(-1 1)))
      (should (eq mode-line-format original))
      (dolist (var '(mode-line-format global-hl-line-mode olivetti-mode))
        (should-not (local-variable-p var)))
      (should (eq display-line-numbers 'relative))
      (should (equal header-line-format '("Title")))
      (should (eq split-window-preferred-function #'ignore))
      (dolist (var '(tab-line-format olivetti-body-width))
        (should (local-variable-p var))
        (should-not (symbol-value var))))))

(ert-deftest zen/zen-mode-keeps-active-olivetti ()
  (with-temp-buffer
    (setq-local olivetti-mode t)
    (cl-letf (((symbol-function 'olivetti-mode) (lambda (_) (ert-fail "Olivetti was already on"))))
      (zen/zen-mode 1)
      (zen/zen-mode -1)
      (should (bound-and-true-p olivetti-mode)))))

(defvar zen/tools-test--evaluated nil)

(ert-deftest zen/dired-preview-toggles-without-visiting-or-evaluating ()
  (let* ((dir (make-temp-file "zen-dired" t))
         (file (expand-file-name "ação.el" dir))
         (text ";; -*- mode: emacs-lisp; eval: (setq zen/tools-test--evaluated t) -*-\n;; Ação\n")
         (enable-local-eval t) (zen/tools-test--evaluated nil) dired preview)
    (unwind-protect
        (save-window-excursion
          (with-temp-file file (insert text))
          (switch-to-buffer (setq dired (dired-noselect dir)))
          (should (dired-goto-file file))
          (zen/dired-preview)
          (should (eq dired (window-buffer)))
          (setq preview (cdr zen/dired--preview))
          (should (get-buffer-window preview))
          (with-current-buffer preview
            (should (eq major-mode 'fundamental-mode))
            (should buffer-read-only)
            (should-not buffer-file-name)
            (should (equal text (buffer-string))))
          (should-not (find-buffer-visiting file))
          (should-not zen/tools-test--evaluated)
          (zen/dired-preview)
          (should-not (buffer-live-p preview))
          (should (one-window-p))
          (zen/dired-preview)
          (setq preview (cdr zen/dired--preview))
          (kill-buffer dired)
          (should-not (buffer-live-p preview)))
      (when (buffer-live-p dired) (kill-buffer dired))
      (when (buffer-live-p preview) (kill-buffer preview))
      (delete-directory dir t))))

(ert-deftest zen/dired-preview-bounds-reads-and-rejects-binary-or-directory ()
  (let ((file (make-temp-file "zen-preview")))
    (unwind-protect
        (progn
          (with-temp-file file (insert (make-string 70000 ?x)))
          (should (= 65536 (length (zen/dired--preview-text file))))
          (with-temp-file file (insert "abc\0def"))
          (should-error (zen/dired--preview-text file) :type 'user-error)
          (should-error (zen/dired--preview-text temporary-file-directory) :type 'user-error))
      (delete-file file))))

(ert-deftest zen/dired-preview-rejects-remote-before-file-access ()
  (cl-letf (((symbol-function 'file-remote-p) (lambda (_) t))
            ((symbol-function 'file-regular-p) (lambda (_) (ert-fail "Remote access"))))
    (should-error (zen/dired--preview-text "/ssh:host:/file") :type 'user-error)))

(ert-deftest zen/dired-layer-replaces-no-key-of-dired ()
  ;; Another Emacs, whose Dired nobody touched.
  (let ((taken (with-temp-buffer
                 (call-process
                  (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                  "-Q" "--batch" "--eval"
                  (format "%S" `(progn
                                  (require 'dired-x)
                                  (prin1 (seq-filter (lambda (key)
                                                       (let ((command (keymap-lookup dired-mode-map key)))
                                                         (and command (not (numberp command)))))
                                                     ',(mapcar #'car zen/dired-layer))))))
                 (goto-char (point-min))
                 (read (current-buffer)))))
    (should-not taken))
  (pcase-dolist (`(,key . ,command) zen/dired-layer)
    (ert-info (key)
      (should (eq command (keymap-lookup dired-mode-map key)))
      (should-not (eq command (keymap-lookup global-map key))))))

(ert-deftest zen/dired-moved-keys-lose-nothing ()
  (pcase-dolist (`(,key ,command ,where) zen/dired-moved)
    (ert-info (key)
      (should (eq command (keymap-lookup dired-mode-map key)))
      ;; A number when Dired has only the start of the key.
      (let ((there (keymap-lookup dired-mode-map where)))
        (should (commandp (if (or (null there) (numberp there))
                              (keymap-lookup global-map where)
                            there)))))))

(ert-deftest zen/dired-help-tells-the-truth ()
  (dolist (row zen/dired-help-rows)
    (pcase-dolist (`(,key ,command ,label) (cdr row))
      (ert-info (key)
        (should (stringp label))
        (when command
          (should (memq command
                      (list (keymap-lookup dired-mode-map key)
                            (command-remapping (keymap-lookup dired-mode-map key) nil dired-mode-map)
                            (command-remapping 'read-only-mode nil dired-mode-map)))))))))

(ert-deftest zen-original-key-is-the-one-of-the-mode ()
  (with-temp-buffer
    (use-local-map (define-keymap "j" #'dired-goto-file "k" #'undefined))
    (should (eq #'dired-goto-file (zen/original-command "j")))
    (should-not (zen/original-command "k"))
    (let ((last-command-event ?\M-k)) (should-error (zen/original-key) :type 'user-error))))

(defvar zen/debug-map)

(ert-deftest zen/debug-menu-shows-and-activates-the-existing-map ()
  (let ((zen/debug-map (define-keymap "n" #'ignore)) (which-key-mode t) shown)
    (cl-letf (((symbol-function 'which-key-show-keymap)
               (lambda (map no-paging) (setq shown (list map no-paging)))))
      (let ((exit (zen/debug-menu)))
        (unwind-protect
            (progn
              (should (equal shown '(zen/debug-map t)))
              (should (eq (key-binding "n") #'ignore)))
          (funcall exit))))))

(ert-deftest zen/which-key-labels-refreshes-exact-command-titles ()
  (let ((which-key-replacement-alist nil) (zen/which-key--rule nil))
    (zen/which-key-labels '((:command dape :title "Debug")))
    (zen/which-key-labels `((:command dape :title "Start")
                           (:command ,(lambda () (interactive)) :title "Anonymous")))
    (should (= 1 (length which-key-replacement-alist)))
    (pcase-let ((`((nil . ,pattern) . ,replace) (car which-key-replacement-alist)))
      (should (equal (funcall replace '("d" . "dape")) '("d" . "Start")))
      (should (string-match-p pattern "dape"))
      (should-not (string-match-p pattern "dape-next")))))

;;; zen-tools-test.el ends here
