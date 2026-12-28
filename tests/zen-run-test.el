;;; zen-run-test.el --- REPL, tests of a project and indentation -*- lexical-binding: t; -*-
(require 'ert)
(require 'python)
(require 'treesit)
(require 'editorconfig)
(require 'zen-run)

(defmacro zen-test/in-file (name text mode &rest body)
  "Run BODY in a file NAME with TEXT and MODE, in a new folder `root'.
The cursor starts at the first \"|\" of TEXT, which is removed."
  (declare (indent 3))
  `(let* ((root (file-name-as-directory (file-truename (make-temp-file "zen-run-" t))))
          (file (expand-file-name ,name root)))
     (unwind-protect
         (progn
           (make-directory (file-name-directory file) t)
           (with-temp-buffer
             (insert ,text)
             (setq buffer-file-name file default-directory (file-name-directory file))
             (let ((prog-mode-hook nil)) (,mode))
             (goto-char (point-min))
             (when (search-forward "|" nil t) (delete-char -1))
             (unwind-protect (progn ,@body)
               (setq buffer-file-name nil))))
       (delete-directory root t))))

(ert-deftest zen-run-python-names-the-test ()
  (zen-test/in-file "tests/test_a.py"
      "class TestA:\n    def test_one(self):\n        def inner():\n            pas|s\n" python-mode
    (write-region "" nil (expand-file-name "pyproject.toml" root))
    (dolist (case '((0 "-m" "pytest" "tests/test_a.py::TestA::test_one")
                    (1 "-m" "unittest" "-k" "TestA.test_one" "tests/test_a.py")))
      (cl-letf (((symbol-function 'call-process) (lambda (&rest _) (car case)))
                ((symbol-function 'zen/run--python) (lambda () "python")))
        (should (equal (zen/test--python 'point) `(,root "python" ,@(cdr case))))))
    (goto-char (point-max))
    (insert "\n\ndef helper():\n    pass")
    (cl-letf (((symbol-function 'call-process) (lambda (&rest _) 0)))
      (should-error (zen/test--python 'point) :type 'user-error))))

(ert-deftest zen-run-go-names-the-test ()
  (skip-unless (treesit-language-available-p 'go))
  (zen-test/in-file "a/a_test.go"
      "package a\n\nfunc TestOne(t *testing.T) {\n\tt.L|og()\n}\n\nfunc TestTwo(t *testing.T) {\n}\n" go-ts-mode
    (write-region "" nil (expand-file-name "go.mod" root))
    (should (equal (cdr (zen/test--go 'point)) '("go" "test" "-run" "^TestOne$" ".")))
    (should (equal (cdr (zen/test--go 'file)) '("go" "test" "-run" "^(TestOne|TestTwo)$" ".")))
    (should (equal (zen/test--go 'all) `(,root "go" "test" "./...")))))

(ert-deftest zen-run-rust-names-the-test ()
  (skip-unless (treesit-language-available-p 'rust))
  (let ((text "mod tests {\n    #[test]\n    fn adds() {\n        assert|!(true);\n    }\n}\n"))
    (zen-test/in-file "src/a/mod.rs" text rust-ts-mode
      (write-region "" nil (expand-file-name "Cargo.toml" root))
      (should (equal (zen/test--rust 'point) `(,root "cargo" "test" "adds")))
      (should (equal (zen/test--rust 'file) `(,root "cargo" "test" "a::"))))
    (zen-test/in-file "tests/b.rs" text rust-ts-mode
      (write-region "" nil (expand-file-name "Cargo.toml" root))
      (should (equal (zen/test--rust 'point) `(,root "cargo" "test" "--test" "b" "adds"))))))

(ert-deftest zen-run-javascript-names-the-test ()
  (zen-test/in-file "a.test.js"
      "describe('group', () => {\n  it('before', () => {});\n  it('adds (1 + 1)', () => {\n    x|();\n  });\n\n});\n" js-mode
    (write-region "{}" nil (expand-file-name "package.json" root))
    (should (equal (zen/test--js 'point)
                   `(,root "node" "--test" "--test-name-pattern=adds \\(1 \\+ 1\\)" "a.test.js")))
    ;; Between two tests, the group.
    (goto-char (point-max))
    (forward-line -2)
    (should (equal (zen/test--js-name) "group"))
    (let ((jest (expand-file-name "node_modules/.bin/jest" root)))
      (make-directory (file-name-directory jest) t)
      (write-region "" nil jest)
      (should (equal (zen/test--js 'file) `(,root ,jest "--runTestsByPath" "a.test.js"))))))

(ert-deftest zen-run-keeps-the-environment-of-the-buffer ()
  ;; Direnv sets these only in the buffers of the project.
  (with-temp-buffer
    (setq-local process-environment (cons "ZEN_TEST=yes" process-environment)
                exec-path '("/zen"))
    (should (equal '("yes" ("/zen") "/")
                   (zen/run--in "/" (list (getenv "ZEN_TEST") exec-path default-directory))))))

(ert-deftest zen-run-repl-receives-the-function ()
  (skip-unless (executable-find "bash"))
  (zen-test/in-file "a.sh" "one() {\n\techo result-$((40 + 2))|\n}\n\none\n" sh-mode
    (let ((buffer (zen/repl--buffer)))
      (unwind-protect
          (save-window-excursion
            (zen/repl-send)
            (goto-char (point-max))
            (forward-line -1)
            (zen/repl-send)
            (with-timeout (10 (ert-fail (with-current-buffer buffer (buffer-string))))
              (while (not (with-current-buffer buffer
                            (save-excursion (goto-char (point-min))
                                            (search-forward "result-42" nil t))))
                (accept-process-output nil 0.1))))
        (set-process-query-on-exit-flag (get-buffer-process buffer) nil)
        (kill-buffer buffer)))))

(ert-deftest zen-indent-is-guessed-unless-it-is-written ()
  (skip-unless (require 'dtrt-indent nil t))
  (let ((text (apply #'concat (make-list 9 "function f() {\n  if (a) {\n    b();\n  }\n}\n")))
        (dtrt-indent-verbosity 0))
    (zen-test/in-file "a.js" text js-mode
      (setq-local js-indent-level 4)
      (zen/guess-indent)
      (should (= 2 js-indent-level)))
    (zen-test/in-file "a.sh" (apply #'concat (make-list 9 "f() {\n  if true; then\n    echo\n  fi\n}\n")) sh-mode
      (setq-local sh-basic-offset 4)
      (zen/guess-indent)
      (should (= 2 sh-basic-offset)))
    (zen-test/in-file "a.js" text js-mode
      (setq-local js-indent-level 4
                  editorconfig-properties-hash #s(hash-table data (indent_size "4")))
      (zen/guess-indent)
      (should (= 4 js-indent-level)))))

(ert-deftest zen-run-file-compiles-and-runs ()
  (skip-unless (executable-find "cc"))
  (zen-test/in-file "a b.c" "#include <stdio.h>\nint main(void) { puts(\"ran\"); return 3; }\n" ignore
    (write-region nil nil file nil 'silent)
    (let* ((zen/run--folder nil) (command (zen/run--c)))
      (unwind-protect
          (with-temp-buffer
            (setq default-directory root)
            (should (eq 3 (call-process-shell-command command nil t)))
            (should (equal "ran\n" (buffer-string)))
            (should (equal '("a b.c") (directory-files root nil "\\`[^.]"))))
        (delete-directory zen/run--folder t)))))

(ert-deftest zen-run-file-names-real-functions ()
  (dolist (entry zen/run-commands)
    (dolist (part (if (functionp (cdr entry)) (list (cdr entry)) (cdr entry)))
      (should (or (stringp part) (eq part 'file) (fboundp part))))))
