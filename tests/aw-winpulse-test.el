;;; aw-winpulse-test.el --- Flashes always end -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'cl-lib)
(require 'ert)
(require 'winpulse)

(defun aw-test/flash (action)
  "Flash a window, call ACTION with it halfway and check that nothing is left."
  (let ((winpulse-duration 0.1) (winpulse-step-interval 0.02)
        (buffer (generate-new-buffer "flash")))
    (advice-add 'winpulse--cleanup-window :override #'aw/winpulse-cleanup)
    (advice-add 'winpulse-window :after #'aw/winpulse-expire)
    (unwind-protect
        (save-window-excursion
          (cl-letf (((symbol-function 'color-values) (lambda (&rest _) '(4096 4096 4096))))
            (delete-other-windows)
            (let ((window (split-window)))
              (set-window-buffer window buffer)
              (winpulse-window window)
              (should (window-parameter window 'winpulse--active))
              (sleep-for 0.05)
              (funcall action window)
              (sleep-for 0.5)
              (should-not (window-parameter window 'winpulse--active))
              (should-not (window-parameter window 'winpulse--timer))
              (should-not (seq-find (lambda (timer)
                                      (eql (timer--repeat-delay timer) winpulse-step-interval))
                                    timer-list))
              (should-not (buffer-local-value 'face-remapping-alist buffer)))))
      (advice-remove 'winpulse--cleanup-window #'aw/winpulse-cleanup)
      (advice-remove 'winpulse-window #'aw/winpulse-expire)
      (kill-buffer buffer))))

(ert-deftest aw-winpulse-flash-ends ()
  (aw-test/flash #'ignore)
  (aw-test/flash #'winpulse-window))

(ert-deftest aw-winpulse-flash-ends-after-changing-buffers ()
  (aw-test/flash (lambda (window) (set-window-buffer window "*Messages*"))))

(ert-deftest aw-winpulse-flash-ends-after-closing-and-restoring ()
  (aw-test/flash (lambda (window)
                   (let ((layout (current-window-configuration)))
                     (delete-window window)
                     (sleep-for 0.05)
                     (set-window-configuration layout)))))

;; Moving a window drops its parameters, and the timer kept in them.
(ert-deftest aw-winpulse-flash-ends-after-moving-the-window ()
  (aw-test/flash (lambda (window) (window-swap-states window (next-window window)))))
