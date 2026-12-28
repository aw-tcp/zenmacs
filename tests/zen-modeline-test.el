;;; zen-modeline-test.el --- The mode line -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)
(require 'flymake)
(require 'zen-modeline)
(defvar meow-global-mode)
(defvar zen/state-letter nil)

(defun zen-test/modeline ()
  "Return the text of both halves, as if this window was the selected one."
  (cl-letf (((symbol-function 'mode-line-window-selected-p) #'always))
    (concat (substring-no-properties (zen/modeline-left)) "|"
            (substring-no-properties (zen/modeline-right)))))

(ert-deftest zen-modeline-survives-a-strange-name ()
  "A percent sign in a name would be read as a format."
  (with-temp-buffer
    (rename-buffer "100%b done" t)
    (should (string-search "100%%b done" (zen-test/modeline)))))

(ert-deftest zen-modeline-says-only-what-is-unusual ()
  (with-temp-buffer
    (setq buffer-file-name "/tmp/zen.txt")
    (insert "one\ntwo\n")
    (should (string-search " •" (zen-test/modeline)))
    (set-buffer-modified-p nil)
    (should-not (string-search " •" (zen-test/modeline)))
    (should-not (string-search "narrowed" (zen-test/modeline)))
    (narrow-to-region 1 3)
    (setq buffer-read-only t)
    (should (string-search "narrowed" (zen-test/modeline)))
    (should (string-search "read only" (zen-test/modeline)))
    (setq buffer-file-name nil)))

(ert-deftest zen-modeline-reads-the-branch ()
  (with-temp-buffer
    (setq buffer-file-name "/tmp/zen.txt")
    (pcase-dolist (`(,mode . ,branch) '((" Git-main" . "main") (" Git:feature/a-b" . "feature/a-b")
                                        (" Git@new" . "new")))
      (setq-local vc-mode mode)
      (should (equal branch (substring-no-properties (zen/modeline--branch)))))
    (setq buffer-file-name nil)))

(ert-deftest zen-modeline-counts-the-problems ()
  (with-temp-buffer
    (setq-local flymake-mode t)
    (should-not (cl-letf (((symbol-function 'flymake-diagnostics) #'ignore)) (zen/modeline--problems)))
    (cl-letf (((symbol-function 'flymake-diagnostics) (lambda (&rest _) '(:error :warning :warning :note)))
              ((symbol-function 'flymake-diagnostic-type) #'identity))
      (should (equal "1E 2W" (substring-no-properties (zen/modeline--problems)))))))

(ert-deftest zen-modeline-of-the-other-windows-is-only-the-name ()
  (with-temp-buffer
    (cl-letf (((symbol-function 'mode-line-window-selected-p) #'ignore))
      (should (equal (string-trim (buffer-name)) (string-trim (substring-no-properties (zen/modeline-left)))))
      (should (equal "" (zen/modeline-right))))))

(ert-deftest zen-modeline-leaves-the-name-of-the-buffer-alone ()
  ;; The colors were written on the name itself, and went wherever it was used.
  (with-temp-buffer
    (zen-test/modeline)
    (should-not (text-properties-at 0 (buffer-name)))))

(ert-deftest zen-modeline-colors-the-name-by-the-state ()
  (let ((meow-global-mode t) (zen/state-letter nil) insert)
    (cl-letf (((symbol-function 'meow-insert-mode-p) (lambda () insert))
              ((symbol-function 'meow-keypad-mode-p) #'ignore)
              ((symbol-function 'meow-beacon-mode-p) #'ignore)
              ((symbol-function 'meow-motion-mode-p) #'ignore))
      (with-temp-buffer
        (rename-buffer "zen-name" t)
        (should (eq 'zen/modeline-name (get-text-property 0 'face (zen/modeline--name t))))
        (setq insert t)
        (should (eq 'zen/modeline-insert (get-text-property 0 'face (zen/modeline--name t))))
        (should (equal "zen-name" (substring-no-properties (zen/modeline--name t))))
        ;; For who does not tell the colors apart.
        (let ((zen/state-letter t))
          (should (equal "I  zen-name" (substring-no-properties (zen/modeline--name t))))
          (should (equal "zen-name" (substring-no-properties (zen/modeline--name nil)))))))))
