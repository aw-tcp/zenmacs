;;; zen-readme-test.el --- The keys in the README exist -*- lexical-binding: t; -*-
(require 'ert)

(ert-deftest zen-readme-keys-exist ()
  (with-temp-buffer
    (insert-file-contents (expand-file-name "README.org" zen-test/root))
    (let ((count 0))
      (while (re-search-forward "=SPC \\([^=\n]+\\)=" nil t)
        (let ((keys (match-string 1)))
          (cl-incf count)
          (ert-info ((concat "SPC " keys))
            (should (commandp (zen-test/keypad-command keys))))))
      (should (> count 15)))))
