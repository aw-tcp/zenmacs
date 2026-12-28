;;; zen-surround-test.el --- Pairs around text -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'ert)
(require 'python)
(load (expand-file-name "lisp/zen-surround.el" zen-test/root) nil t)

(defun zen-test/surround (text char)
  "Return TEXT after `zen/surround' with CHAR.  | is the cursor and ^ the start of a selection."
  (with-temp-buffer
    (let ((python-mode-hook nil) (prog-mode-hook nil) (transient-mark-mode t)) (python-mode)
      (insert text)
      (goto-char (point-min))
      (when (search-forward "^" nil t) (delete-char -1) (push-mark (point) t t))
      (search-forward "|") (delete-char -1)
      (zen/surround char)
      (buffer-string))))

(ert-deftest zen-surround-adds-changes-and-removes ()
  (dolist (case '(("^one| two" ?\) "(one) two") ("^one| two" ?\" "\"one\" two")
                  ("^one\n|two" ?\[ "[one]\ntwo")
                  ("f(a, [b|c])" ?{ "f(a, {bc})") ("f(a|, [b])" ?\[ "f[a, [b]]")
                  ("f('a|b')" ?\" "f(\"ab\")") ("f('a|b')" ?\d "f(ab)")
                  ("f(\"\"\"a|b\"\"\")" ?\d "f\"\"\"ab\"\"\"")))
    (should (equal (zen-test/surround (nth 0 case) (nth 1 case)) (nth 2 case))))
  (should-error (zen-test/surround "a|b" ?\() :type 'user-error))
