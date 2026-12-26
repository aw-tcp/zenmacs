;;; zen-modules-test.el --- Modules can be left out -*- lexical-binding: t; -*-
(require 'ert)

(ert-deftest zen-modules-keep-the-core-independent ()
  "The key maps of the core name no command of my own that only a module defines."
  (let ((read-file (lambda (file)
                     (with-temp-buffer (insert-file-contents file) (buffer-string))))
        (commands nil))
    (dolist (file (file-expand-wildcards (expand-file-name "modules/*.el" zen-test/root)))
      (let ((text (funcall read-file file)) (start 0))
        (while (string-match "(defun \\(zen/[^ ]+\\)" text start)
          (push (match-string 1 text) commands)
          (setq start (match-end 0)))))
    (should (> (length commands) 20))
    (let ((keys (funcall read-file (expand-file-name "core/keys.el" zen-test/root))))
      (dolist (command commands)
        (ert-info (command)
          (should-not (string-match-p (concat "#'" (regexp-quote command) "\\_>") keys)))))))

(ert-deftest zen-modules-all-have-a-source ()
  (dolist (module zen-test/modules)
    (should (file-exists-p (expand-file-name (format "modules/%s.org" module) zen-test/root)))))
