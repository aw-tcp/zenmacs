;;; zen-writing-test.el --- Pictures, citations and the notes of documents -*- lexical-binding: t; -*-
(require 'ert)
(defvar zen/bibliography nil)

(ert-deftest zen-pictures-go-beside-the-file ()
  "And to the evidence, inside an engagement."
  (let* ((folder (file-name-as-directory (file-truename (make-temp-file "zen-picture-" t))))
         (default-directory folder))
    (unwind-protect
        (progn
          (should (equal (zen/picture-folder) (concat folder "images/")))
          (write-region "" nil "findings.org" nil 'quiet)
          (make-directory "notes")
          (let ((default-directory (concat folder "notes/")))
            (should (equal (zen/picture-folder) (concat folder "evidence/")))))
      (delete-directory folder t))))

(ert-deftest zen-cite-says-what-is-missing ()
  (let ((zen/bibliography nil))
    (should (string-match-p "zen/bibliography"
                            (cadr (should-error (zen/cite) :type 'user-error))))))

(ert-deftest zen-document-notes-only-for-documents ()
  (with-temp-buffer
    (setq buffer-file-name "/tmp/notes.txt")
    (should-error (zen/document-notes) :type 'user-error)
    (set-buffer-modified-p nil)
    (setq buffer-file-name nil)))

(ert-deftest zen-long-lines-hang-but-not-over-org-indent ()
  (with-temp-buffer
    (zen/hang-long-lines)
    (should visual-wrap-prefix-mode))
  (with-temp-buffer
    (setq-local org-indent-mode t)
    (zen/hang-long-lines)
    (should-not visual-wrap-prefix-mode)))

(ert-deftest zen-doctor-knows-the-tools-of-prog ()
  (let ((zen/modules '(prog)))
    (dolist (program '("ruff" "shellcheck" "shfmt" "clang-format" "gdb"))
      (should (assoc program (zen/doctor-programs)))))
  (let ((zen/modules nil))
    (should-not (assoc "ruff" (zen/doctor-programs)))))
