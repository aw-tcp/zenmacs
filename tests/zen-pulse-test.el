;;; zen-pulse-test.el --- When the cursor glows -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'cl-lib)
(require 'ert)
(require 'dired)
(defvar pulsar-mode)
(defvar zen/pulse-before nil)
(defvar zen/pulse-jump-commands '(xref-go-back))
(defvar zen/pulse-quiet-commands '(scroll-up-command))

(defun zen-test/glows (command action)
  "Return how many times the line glows when COMMAND does ACTION."
  (let ((count 0) (pulsar-mode t) (this-command command) (last-command-event ?x))
    (cl-letf (((symbol-function 'pulsar-pulse-line) (lambda () (cl-incf count))))
      (zen/pulse-remember)
      (funcall action)
      (zen/pulse-after-command))
    count))

(ert-deftest zen-pulse-only-when-the-cursor-is-lost ()
  (save-window-excursion
    (delete-other-windows)
    (with-temp-buffer
      (dotimes (n 500) (insert (format "line %d\n" n)))
      (switch-to-buffer (current-buffer))
      (goto-char (point-min))
      (set-window-start nil (point-min))
      (cl-letf (((symbol-function 'window-end)
                 (lambda (&rest _) (save-excursion (goto-char (window-start))
                                                   (forward-line 20) (point)))))
        ;; Quiet: short moves, scrolling, editing, new windows and buffers.
        (should (= 0 (zen-test/glows 'next-line #'forward-line)))
        (should (= 0 (zen-test/glows 'scroll-up-command (lambda () (goto-char (point-max))))))
        (should (= 0 (zen-test/glows 'yank (lambda () (goto-char (point-max)) (insert "x")))))
        (goto-char (point-min))
        (should (= 0 (zen-test/glows 'zen/split-right
                                    (lambda () (select-window (split-window-right))))))
        (save-current-buffer
          (should (= 0 (zen-test/glows 'switch-to-buffer
                                      (lambda () (set-buffer (messages-buffer)))))))
        ;; Winpulse flashes the window instead.
        (should (= 0 (zen-test/glows 'other-window (lambda () (other-window 1)))))
        ;; Glows: long jumps and jump commands, also into an existing window.
        (should (= 1 (zen-test/glows 'end-of-buffer (lambda () (goto-char (point-max))))))
        (should (= 1 (zen-test/glows 'xref-go-back (lambda () (other-window 1)))))
        (should (= 1 (zen-test/glows 'xref-go-back (lambda () (forward-line 1)))))))))

(provide 'zen-pulse-test)
;;; zen-pulse-test.el ends here
