;;; zen-menu-test.el --- The menu only offers what works -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)
(require 'zen-menu)
(require 'zen-languages)

(defconst zen-test/menus '(zen/menu-code zen/menu-text zen/menu-org zen/menu-pdf zen/menu-results))

(ert-deftest zen-menu-has-one-key-for-each-thing ()
  (dolist (menu zen-test/menus)
    (let (keys)
      (dolist (group (symbol-value menu))
        (pcase-dolist (`(,key ,command ,label . ,when) (cdr group))
          (ert-info ((format "%s: %s %s" menu key command))
            (should (key-valid-p key))
            (should (stringp label))
            (should-not (member key keys))
            (when when (should (or (fboundp (car when))
                                   (require 'org nil t))))
            (push key keys)))))))

(ert-deftest zen-menu-names-commands-that-exist ()
  (require 'org) (require 'org-table) (require 'org-archive) (require 'org-refile) (require 'wgrep)
  (dolist (menu zen-test/menus)
    (dolist (group (symbol-value menu))
      (pcase-dolist (`(,key ,command . ,_) (cdr group))
        ;; The ones of a package without a screen, or not loaded here.
        (unless (string-prefix-p "pdf-" (symbol-name command))
          (ert-info ((format "%s: %s %s" menu key command))
            (should (commandp command))))))))

(ert-deftest zen-menu-hides-what-cannot-work ()
  (with-temp-buffer
    (emacs-lisp-mode)
    (insert "(defun a () 1)\n")
    (let ((titles (mapcar #'car (zen/menu--rows zen/menu-code))))
      (should (member "Go" titles))
      (should-not (member "Conflict" titles))
      (should-not (member "Problems" titles))
      (should-not (member "Changes" titles)))
    ;; A module left out leaves no line.
    (should-not (zen/menu--rows '(("Title" ("x" zen-test/no-such-command "nothing")))))
    (setq buffer-file-name "/tmp/a.el")
    (insert "<<<<<<< HEAD\n")
    (should (assoc "Conflict" (zen/menu--rows zen/menu-code)))
    (setq buffer-file-name nil)))

(ert-deftest zen-menu-opens-and-shows-the-keys-of-the-leader ()
  (with-temp-buffer
    (emacs-lisp-mode)
    (setq zen/menu--groups (zen/menu--rows zen/menu-code))
    (let ((text (format "%S" (zen/menu--children nil))))
      (should (string-search "xref-find-definitions" text))
      (should (string-search "SPC j d" text)))))

(ert-deftest zen-menu-fits-in-a-narrow-window ()
  (let ((groups '(("One" ("a" ignore "123456789012")) ("Two" ("b" ignore "123456789012"))
                  ("Three" ("c" ignore "x")))))
    (should (= 1 (length (zen/menu--lines groups nil 200))))
    (should (equal '(("One") ("Two" "Three"))
                   (mapcar (lambda (line) (mapcar #'car line)) (zen/menu--lines groups nil 35))))
    ;; Too narrow for anything: still one in each line, and none lost.
    (should (= 3 (length (zen/menu--lines groups nil 1))))))
