;;; zen-session-test.el --- The session never closes a window -*- lexical-binding: t; -*-
(require 'ert)
(require 'dired)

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

(ert-deftest zen-restart-does-not-ask ()
  (let (saved killed)
    (cl-letf (((symbol-function 'yes-or-no-p) (lambda (&rest _) (ert-fail "It asked")))
              ((symbol-function 'save-some-buffers) (lambda (&optional arg &rest _) (setq saved arg)))
              ((symbol-function 'daemonp) #'ignore)
              ((symbol-function 'kill-emacs) (lambda (&optional _ restart) (setq killed restart))))
      (zen/restart)
      (should saved)
      (should killed))))

(ert-deftest zen-dired-only-asks-about-other-machines ()
  (with-temp-buffer
    (setq default-directory "/tmp/")
    (zen/dired-quiet)
    (should (memq 'delete dired-no-confirm)))
  (with-temp-buffer
    (setq default-directory "/ssh:host:/tmp/")
    (zen/dired-quiet)
    (should-not (local-variable-p 'dired-no-confirm))))
