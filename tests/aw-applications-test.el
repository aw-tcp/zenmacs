;;; aw-applications-test.el --- Application shortcuts and reminders -*- lexical-binding: t; -*-

(ert-deftest aw-applications-shortcuts ()
  (dolist (binding '(("k ?" . aw/getting-started) ("k d" . aw/doctor)
                     ("o N" . denote-open-or-create) ("o B" . denote-backlinks)
                     ("o L" . denote-link) ("o ?" . aw/casual)
                     ("o e" . elfeed) ("o k" . consult-kmacro)))
    (should (eq (aw-test/keypad-command (car binding)) (cdr binding)))
    (should (alist-get (cdr binding) aw/key-guide--titles))))

(ert-deftest aw-appointment-keeps-titles-private ()
  (let (bodies)
    (cl-letf (((symbol-function 'notifications-notify)
               (lambda (&rest args) (push (plist-get args :body) bodies))))
      (aw/appointment '("10" "0") nil '("Private" "Another private event"))
      (should (equal bodies '("Appointment now" "Appointment in 10 min"))))))

(ert-deftest aw-org-docx-rejects-unsaved-input ()
  (with-temp-buffer
    (org-mode)
    (setq buffer-file-name "/tmp/note.org")
    (insert "Unsaved")
    (cl-letf (((symbol-function 'call-process) (lambda (&rest _) (ert-fail "Unexpected conversion"))))
      (should-error (aw/org-docx "/tmp/note.docx") :type 'user-error))))
