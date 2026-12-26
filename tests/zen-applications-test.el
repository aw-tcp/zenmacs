;;; zen-applications-test.el --- Application shortcuts and reminders -*- lexical-binding: t; -*-

(ert-deftest zen-applications-shortcuts ()
  (dolist (binding '(("k ?" . zen/getting-started) ("k d" . zen/doctor)
                     ("o N" . denote-open-or-create) ("o B" . denote-backlinks)
                     ("o L" . denote-link) ("o ?" . zen/casual)
                     ("o e" . elfeed) ("o k" . consult-kmacro)))
    (should (eq (zen-test/keypad-command (car binding)) (cdr binding)))
    (should (alist-get (cdr binding) zen/key-guide--titles))))

(ert-deftest zen-appointment-keeps-titles-private ()
  (let (bodies)
    (cl-letf (((symbol-function 'notifications-notify)
               (lambda (&rest args) (push (plist-get args :body) bodies))))
      (zen/appointment '("10" "0") nil '("Private" "Another private event"))
      (should (equal bodies '("Appointment now" "Appointment in 10 min"))))))

(ert-deftest zen-org-docx-rejects-unsaved-input ()
  (with-temp-buffer
    (org-mode)
    (setq buffer-file-name "/tmp/note.org")
    (insert "Unsaved")
    (cl-letf (((symbol-function 'call-process) (lambda (&rest _) (ert-fail "Unexpected conversion"))))
      (should-error (zen/org-docx "/tmp/note.docx") :type 'user-error))))
