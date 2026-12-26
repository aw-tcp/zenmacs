;;; tangle.el --- Write every Lisp file from its Org source -*- lexical-binding: t; -*-
;; In the root of the repository: emacs -Q --batch -l tests/tangle.el
(require 'org)
(require 'ob-tangle)
(setq org-edit-src-content-indentation 0
      org-src-preserve-indentation t)
(dolist (folder '("core" "modules"))
  (dolist (file (directory-files folder t "\\.org\\'"))
    (org-babel-tangle-file file)))
