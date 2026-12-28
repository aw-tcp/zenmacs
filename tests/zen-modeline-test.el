;;; zen-modeline-test.el --- The mode line -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)
(require 'flymake)
(require 'zen-modeline)
(defvar meow-global-mode)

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
    (should (equal '(0 . 0) (cl-letf (((symbol-function 'flymake-diagnostics) #'ignore)) (zen/modeline--problems))))
    (cl-letf (((symbol-function 'flymake-diagnostics) (lambda (&rest _) '(:error :warning :warning :note)))
              ((symbol-function 'flymake-diagnostic-type) #'identity))
      (should (equal '(1 . 2) (zen/modeline--problems))))))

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

(ert-deftest zen-modeline-says-the-state ()
  (let ((meow-global-mode t) insert)
    (cl-letf (((symbol-function 'meow-insert-mode-p) (lambda () insert))
              ((symbol-function 'meow-keypad-mode-p) #'ignore)
              ((symbol-function 'meow-beacon-mode-p) #'ignore)
              ((symbol-function 'meow-motion-mode-p) #'ignore)
              ((symbol-function 'window-width) (lambda (&rest _) 100)))
      (with-temp-buffer
        (should (string-search "Normal" (zen/modeline--name t)))
        (setq insert t)
        (should (string-search "Insert" (zen/modeline--name t)))
        (should-not (string-search "Insert" (zen/modeline--name nil)))
        (cl-letf (((symbol-function 'window-width) (lambda (&rest _) 40)))
          (should-not (string-search "Insert" (zen/modeline--name t))))))))

(ert-deftest zen-block-is-one-picture-that-holds-its-text ()
  (skip-unless (image-type-available-p 'svg))
  (cl-letf (((symbol-function 'display-graphic-p) #'always)
            ((symbol-function 'face-font) (lambda (&rest _) "Font")))
    (let* ((zen/block--font '("Font" . 18))
           (short (zen/block '(("a & <b>" "#ffffff")) "#000000"))
           (long (zen/block '(("Normal" "#000000" :pill "#0000ff") ("a & <b>" "#ffffff")) "#000000"))
           (width (lambda (block)
                    (let ((data (plist-get (cdr (get-text-property 0 'display block)) :data)))
                      (should (string-match "<svg width=\"\\([0-9.]+\\)\"" data))
                      ;; A name may have any sign.
                      (should (string-search "a &amp; &lt;b&gt;" data))
                      (string-to-number (match-string 1 data))))))
      (should (equal "a & <b>" (substring-no-properties short)))
      (should (> (funcall width short) (* 7 (frame-char-width))))
      (should (> (funcall width long) (+ (funcall width short) (* 6 (frame-char-width)))))
      ;; The same picture is not drawn twice.
      (should (eq (get-text-property 0 'display short)
                  (get-text-property 0 'display (zen/block '(("a & <b>" "#ffffff")) "#000000")))))))
