;;; zen-terminal-test.el --- The engine of the terminal is the known one -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)

(defvar zen/ghostel-sums)
(defvar zen/ghostel-version)
(with-temp-buffer
  (insert-file-contents (expand-file-name "modules/terminal.el" zen-test/root))
  (emacs-lisp-mode)
  (while (re-search-forward "^(defconst zen/ghostel" nil t)
    (beginning-of-line) (eval (read (current-buffer)) t)))

(ert-deftest zen-ghostel-sums-are-the-ones-of-the-package ()
  "After updating Ghostel, write the sums of the new release in modules/terminal.org."
  (skip-unless (locate-library "ghostel-module-install"))
  (with-temp-buffer
    (insert-file-contents (locate-library "ghostel-module-install.el"))
    (should (re-search-forward "(defconst ghostel--minimum-module-version \"\\([^\"]+\\)\"" nil t))
    (should (equal (match-string 1) zen/ghostel-version)))
  (dolist (entry zen/ghostel-sums)
    (should (string-match-p "\\`[0-9a-f]\\{64\\}\\'" (cdr entry)))))

(ert-deftest zen-ghostel-refuses-another-file ()
  (let* ((folder (make-temp-file "zen-ghostel-" t))
         (file (expand-file-name "module.so" folder))
         (url "https://example.org/v1/known.so")
         (zen/ghostel-sums (list (cons "known.so" (secure-hash 'sha256 "good"))))
         (serve (lambda (text) (lambda (from to) (write-region text nil to nil 'silent) from))))
    (unwind-protect
        (progn
          (should (equal url (zen/ghostel-verified (funcall serve "good") url file)))
          (should-error (zen/ghostel-verified (funcall serve "bad") url file))
          ;; The good one stays, and nothing else.
          (should (equal "good" (with-temp-buffer (insert-file-contents file) (buffer-string))))
          (should (equal '("module.so") (directory-files folder nil "\\`[^.]")))
          ;; A name without a sum is not even asked for.
          (should-error (zen/ghostel-verified (lambda (&rest _) (ert-fail "Downloaded"))
                                              "https://example.org/other.so" file))
          (should-not (zen/ghostel-verified #'ignore url file)))
      (delete-directory folder t))))
