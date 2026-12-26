;;; zen-personal-test.el --- Personal settings stay out of the core -*- lexical-binding: t; -*-
(require 'ert)

(ert-deftest zen-personal-settings-have-one-place ()
  "Only the block of personal settings names my own folders or an account."
  (dolist (file (mapcan (lambda (folder)
                          (directory-files (expand-file-name folder zen-test/root) t
                                           "\\.\\(?:el\\|org\\)\\'"))
                        '("." "core" "modules" "lisp" "themes")))
    (with-temp-buffer
      (insert-file-contents file)
      (dolist (pattern '("\"~/dotfiles" "\"~/projects" "\"/home/" "[a-z0-9]@[a-z0-9]+\\.[a-z]"))
        (goto-char (point-min))
        (ert-info ((format "%s in %s" pattern file))
          (should-not (re-search-forward pattern nil t))))
      ;; The folder of the notes appears once, as the default.
      (goto-char (point-min))
      (should (<= (how-many "\"~/Notes") 1)))))

(ert-deftest zen-personal-settings-come-first ()
  "The personal file is read before any package or theme."
  (with-temp-buffer
    (zen-test/insert-source)
    (let ((position (lambda (text) (goto-char (point-min)) (search-forward text))))
      (should (< (funcall position "(load (expand-file-name zen/user-file)")
                 (min (funcall position "(load-theme")
                      (funcall position "(use-package ")))))))
