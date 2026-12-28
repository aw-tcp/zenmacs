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

(ert-deftest zen-languages-are-complete ()
  "Every entry has modes, and names only functions that exist."
  (dolist (entry zen/languages)
    (let ((properties (cdr entry)))
      (ert-info ((symbol-name (car entry)))
        (should (consp (plist-get properties :modes)))
        (cl-loop for (property _) on properties by #'cddr
                 do (should (memq property '(:modes :server :repl :run :test))))
        (let ((run (plist-get properties :run)))
          (dolist (part (if (functionp run) (list run) run))
            (should (or (stringp part) (eq part 'file) (fboundp part)))))
        (when (plist-get properties :test) (should (fboundp (plist-get properties :test))))))))

(ert-deftest zen-language-can-be-added ()
  (let ((zen/languages (copy-tree zen/languages)) (eglot-server-programs nil))
    (zen/language 'python :server '("pylsp"))
    (with-temp-buffer
      (setq major-mode 'python-mode)
      (should (equal (zen/language-server) "pylsp"))
      ;; What was not named stays.
      (should (eq (zen/language-get :test) 'zen/test--python)))
    (should (equal (assoc '(python-base-mode) eglot-server-programs) '((python-base-mode) "pylsp")))
    (should-error (zen/language 'zig :server "zls"))
    (zen/language 'zig :modes '(zen-test-zig-mode) :run '("zig" "run" file))
    (with-temp-buffer
      (setq major-mode 'zen-test-zig-mode)
      (should (equal (zen/language-get :run) '("zig" "run" file))))))

(ert-deftest zen-run-c-tests-the-project ()
  (zen-test/in-file "src/a.c" "int main(void) { return 0; }\n" ignore
    (should-error (zen/test--c 'point) :type 'user-error)
    (cl-letf (((symbol-function 'project-current) #'ignore))
      (write-region "all:\n\ttrue\nVERSION := 1\ncheck: all\n\ttrue\n" nil
                    (expand-file-name "Makefile" root) nil 'silent)
      (should (equal (zen/run--make-targets root) '("all" "check")))
      (should (equal (zen/test--c 'all) (list root "make" "check")))
      ;; CMake wins, and asks to be configured.
      (write-region "" nil (expand-file-name "CMakeLists.txt" root) nil 'silent)
      (should-error (zen/test--c 'all) :type 'user-error)
      (make-directory (expand-file-name "build" root))
      (write-region "" nil (expand-file-name "build/CMakeCache.txt" root) nil 'silent)
      (should (string-search "ctest --test-dir build" (car (last (zen/test--c 'all))))))))

(ert-deftest zen-run-java-ruby-php-elixir-name-the-test ()
  (cl-letf (((symbol-function 'project-current) #'ignore)
            ((symbol-function 'add-log-current-defun) (lambda () "ATest.adds")))
    (zen-test/in-file "src/test/java/ATest.java" "" ignore
      (write-region "" nil (expand-file-name "pom.xml" root) nil 'silent)
      (should (equal (zen/test--java 'point) `(,root "mvn" "test" "-Dtest=ATest#adds")))
      (should (equal (zen/test--java 'all) `(,root "mvn" "test"))))
    (zen-test/in-file "src/test/java/ATest.java" "" ignore
      (write-region "" nil (expand-file-name "build.gradle" root) nil 'silent)
      (should (equal (zen/test--java 'point) `(,root "gradle" "test" "--tests" "*ATest.adds"))))
    (zen-test/in-file "spec/a_spec.rb" "one\ntwo|\n" ignore
      (write-region "" nil (expand-file-name "Gemfile" root) nil 'silent)
      (should (equal (zen/test--ruby 'point) `(,root "bundle" "exec" "rspec" "spec/a_spec.rb:2"))))
    (zen-test/in-file "test/a_test.exs" "one\ntwo|\n" ignore
      (write-region "" nil (expand-file-name "mix.exs" root) nil 'silent)
      (should (equal (zen/test--elixir 'point) `(,root "mix" "test" "test/a_test.exs:2"))))
    (zen-test/in-file "tests/ATest.php" "" ignore
      (write-region "{}" nil (expand-file-name "composer.json" root) nil 'silent)
      (should (equal (zen/test--php 'point)
                     `(,root "phpunit" "--filter" "/::adds( |$)/" "tests/ATest.php")))))
  (zen-test/in-file "test/a_test.rb" "class ATest\n  def test_adds\n    1|\n  end\nend\n" ruby-mode
    (write-region "" nil (expand-file-name "Rakefile" root) nil 'silent)
    (should (equal (cdr (zen/test--ruby 'point))
                   '("ruby" "-Ilib" "-Itest" "test/a_test.rb" "-n" "test_adds")))))

(ert-deftest zen-run-targets-are-read-without-running-anything ()
  (zen-test/in-file "a.txt" "" ignore
    (let ((write (lambda (name text) (write-region text nil (expand-file-name name root) nil 'silent))))
      (funcall write "Makefile" "$(shell touch ran)\nbuild: a.c\n\ttrue\n.PHONY: build\n")
      (funcall write "justfile" "set shell := [\"sh\"]\nname := \"x\"\n@lint:\n  true\nship to='here': lint\n  true\n")
      (funcall write "package.json" "{\"scripts\": {\"dev\": \"vite\"}}")
      (funcall write "pnpm-lock.yaml" "")
      (let ((targets (zen/run--targets root)))
        (dolist (command '(("make" "build") ("just" "lint") ("just" "ship") ("pnpm" "run" "dev")))
          (should (member command targets)))
        (should-not (member '("just" "name") targets))
        (should-not (member '("just" "set") targets))
        (should (= 4 (length targets))))
      (should-not (file-exists-p (expand-file-name "ran" root))))))
