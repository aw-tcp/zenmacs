;;; zen-session-test.el --- The session never closes a window -*- lexical-binding: t; -*-
(require 'ert)

(ert-deftest zen-session-without-windows-is-not-saved ()
  ;; Restoring one deleted the first window opened after a restart.
  (cl-letf (((symbol-function 'daemonp) #'always)
            ((symbol-function 'display-graphic-p) #'ignore))
    (should-not (zen/session-worth-saving-p)))
  (cl-letf (((symbol-function 'daemonp) #'ignore))
    (should (zen/session-worth-saving-p)))
  (with-temp-buffer
    (zen-test/insert-source)
    (should (search-forward "(easysession-frameset-restore-cleanup-frames nil)" nil t))))
