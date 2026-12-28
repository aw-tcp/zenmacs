;;; zen-run.el --- Send code to a REPL and run tests -*- lexical-binding: t; -*-

;; One set of keys for every language.  `zen/languages' says what each one uses.

(require 'cl-lib)
(require 'comint)
(require 'compile)
(require 'project)
(require 'seq)
(require 'subr-x)
(require 'zen-languages)
(declare-function ert-run-tests-interactively "ert" (selector))
(declare-function python-info-current-defun "python" (&optional include-type))
(declare-function python-shell-get-process "python" ())
(declare-function python-shell-send-buffer "python" (&optional send-main msg))
(declare-function python-shell-send-defun "python" (&optional arg msg))
(declare-function python-shell-send-region "python" (start end &optional send-main msg no-cookie))
(declare-function python-shell-send-statement "python" (&optional send-main msg))
(declare-function run-python "python" (&optional cmd dedicated show))
(defvar python-shell-interpreter)
(defvar python-shell--first-prompt-received)

(defun zen/run--root (&rest markers)
  "Return the closest folder with one of MARKERS, or the project, or this one."
  (when (file-remote-p default-directory)
    (user-error "This works only with local files"))
  (expand-file-name
   (or (locate-dominating-file
        default-directory
        (lambda (folder)
          (seq-some (lambda (marker) (file-exists-p (expand-file-name marker folder)))
                    markers)))
       (when-let* ((project (project-current))) (project-root project))
       default-directory)))

(defmacro zen/run--in (folder &rest body)
  "Run BODY in FOLDER with the environment of this buffer.
Direnv sets the environment only in the buffers of the project, and a process
starts from a buffer of its own, which would not have it."
  (declare (indent 1))
  `(let ((folder ,folder) (environment process-environment) (path exec-path))
     (with-temp-buffer
       (let ((default-directory folder)
             (process-environment environment)
             (exec-path path))
         ,@body))))

(defun zen/run--python ()
  "Return the Python of the project, or the one of the system."
  (or (seq-some (lambda (name)
                  (when-let* ((folder (locate-dominating-file default-directory name)))
                    (expand-file-name name folder)))
                '(".venv/bin/python" "venv/bin/python"))
      (executable-find "python3")
      (user-error "Python is not installed")))

;;; REPL

(defun zen/repl--python ()
  "Return the buffer of the Python of this project, started if needed."
  (let ((process (python-shell-get-process)))
    (unless process
      (let ((python (zen/run--python)))
        (zen/run--in (zen/run--root)
          (let ((python-shell-interpreter python)) (run-python nil 'project))))
      (setq process (python-shell-get-process))
      (unless process (user-error "Python did not start"))
      ;; Emacs teaches it to receive code at the first prompt; before that it fails.
      (with-current-buffer (process-buffer process)
        (with-timeout (10 (user-error "Python takes too long to start"))
          (while (not python-shell--first-prompt-received)
            (unless (process-live-p process) (user-error "Python stopped"))
            (accept-process-output process 0.1)))))
    (process-buffer process)))

(defun zen/repl--buffer ()
  "Return the buffer of the REPL for this mode and project, started if needed."
  (if (derived-mode-p 'python-base-mode)
      (zen/repl--python)
    (let* ((command (or (zen/language-get :repl)
                        (user-error "No REPL for %s; see `zen/languages'" major-mode)))
           (program (car command))
           (root (zen/run--root))
           (name (format "*REPL %s: %s*" program (abbreviate-file-name root))))
      (unless (comint-check-proc name)
        (unless (executable-find program) (user-error "Install %s first" program))
        (zen/run--in root
          (let ((process-environment (cons "NODE_NO_READLINE=1" process-environment)))
            (apply #'make-comint-in-buffer program name program nil (cdr command)))))
      (get-buffer name))))

(defun zen/repl ()
  "Open the REPL of this language, one for each project."
  (interactive)
  (if (derived-mode-p 'emacs-lisp-mode)
      (ielm)
    (pop-to-buffer (zen/repl--buffer))))

(defun zen/repl--send (start end)
  "Send the text from START to END to the REPL and show it, without moving there."
  (let ((text (string-trim (buffer-substring-no-properties start end) "\n+"))
        (buffer (zen/repl--buffer)))
    (save-selected-window (display-buffer buffer))
    (comint-send-string (get-buffer-process buffer) (concat text "\n"))))

(defun zen/repl--bounds ()
  "Return the function around point, or the paragraph outside of any."
  (let ((bounds (bounds-of-thing-at-point 'defun)))
    (if (and bounds (<= (car bounds) (point)) (< (point) (cdr bounds)))
        bounds
      (or (bounds-of-thing-at-point 'paragraph) (user-error "Nothing to send here")))))

(defun zen/repl-send ()
  "Send the selection to the REPL, or else the function or paragraph at point."
  (interactive)
  (let ((region (when (use-region-p) (cons (region-beginning) (region-end)))))
    (cond
     ((derived-mode-p 'emacs-lisp-mode)
      (if region (eval-region (car region) (cdr region) t) (eval-defun nil)))
     ((derived-mode-p 'python-base-mode)
      (let ((buffer (zen/repl--buffer)))
        (save-selected-window (display-buffer buffer)))
      (cond (region (python-shell-send-region (car region) (cdr region)))
            ((python-info-current-defun) (python-shell-send-defun))
            (t (python-shell-send-statement))))
     (t (let ((bounds (or region (zen/repl--bounds))))
          (zen/repl--send (car bounds) (cdr bounds)))))
    (when region (deactivate-mark))))

(defun zen/repl-send-buffer ()
  "Send the whole buffer to the REPL."
  (interactive)
  (cond
   ((derived-mode-p 'emacs-lisp-mode) (eval-buffer) (message "Evaluated %s" (buffer-name)))
   ((derived-mode-p 'python-base-mode)
    (let ((buffer (zen/repl--buffer)))
      (save-selected-window (display-buffer buffer)))
    (python-shell-send-buffer))
   (t (save-restriction (widen) (zen/repl--send (point-min) (point-max))))))

;;; Programs

(defvar zen/run--folder nil "Private folder of the programs compiled in this session.")

(defun zen/run--c ()
  "Return the shell command that compiles this C or C++ file alone and runs it."
  (unless (and zen/run--folder (file-directory-p zen/run--folder))
    (setq zen/run--folder (make-temp-file "zen-run-" t)))
  (let ((compiler (if (derived-mode-p '(c++-ts-mode c++-mode)) "c++" "cc"))
        (program (shell-quote-argument
                  (expand-file-name (file-name-base buffer-file-name) zen/run--folder))))
    (unless (executable-find compiler) (user-error "Install %s first" compiler))
    (format "%s -g -Wall -Wextra -o %s %s && %s" compiler program
            (shell-quote-argument (file-name-nondirectory buffer-file-name)) program)))

(defun zen/run-file ()
  "Save this file and run it, in its folder.  The program can read what you type."
  (interactive)
  (unless buffer-file-name (user-error "Save the file first"))
  (when (file-remote-p buffer-file-name) (user-error "This works only with local files"))
  (let* ((plan (or (zen/language-get :run)
                   (user-error "Cannot run %s; see `zen/languages'" major-mode)))
         (words (unless (functionp plan)
                  (mapcar (lambda (part)
                            (pcase part
                              ((pred stringp) part)
                              ('file (file-name-nondirectory buffer-file-name))
                              (_ (funcall part))))
                          plan)))
         (command (if words (mapconcat #'shell-quote-argument words " ") (funcall plan))))
    (when (and words (not (executable-find (car words))))
      (user-error "Install %s first" (car words)))
    (when (buffer-modified-p) (save-buffer))
    (zen/run--in (file-name-directory buffer-file-name)
      (compilation-start command t
                         (lambda (_mode) "*Run*")))))

;;; Targets of the project

(defun zen/run--matches (file regexp)
  "Return the first group of every match of REGEXP in FILE, without repeating."
  (with-temp-buffer
    (insert-file-contents file)
    (let (names)
      (while (re-search-forward regexp nil t)
        (cl-pushnew (match-string-no-properties 1) names :test #'equal))
      (nreverse names))))

(defun zen/run--file (root &rest names)
  "Return the first file of NAMES that is in ROOT."
  (seq-find #'file-exists-p (mapcar (lambda (name) (expand-file-name name root)) names)))

(defun zen/run--make-targets (root)
  "Return the targets in the Makefile of ROOT.
It only reads the text: asking Make would run what the file says."
  (when-let* ((file (zen/run--file root "GNUmakefile" "makefile" "Makefile")))
    (zen/run--matches file "^\\([[:alnum:]][[:alnum:]_./-]*\\)[ \t]*:\\(?:[^=]\\|$\\)")))

(defun zen/run--script-targets (root)
  "Return the commands for the scripts in the package.json of ROOT."
  (when-let* ((file (zen/run--file root "package.json"))
              (data (ignore-errors (with-temp-buffer (insert-file-contents file)
                                                     (json-parse-buffer :object-type 'alist)))))
    (let ((program (cond ((zen/run--file root "pnpm-lock.yaml") "pnpm")
                         ((zen/run--file root "yarn.lock") "yarn")
                         ((zen/run--file root "bun.lock" "bun.lockb") "bun")
                         (t "npm"))))
      (mapcar (lambda (script) (list program "run" (symbol-name (car script))))
              (alist-get 'scripts data)))))

(defun zen/run--targets (root)
  "Return the commands that make sense in ROOT, each a list of words."
  (let ((has (lambda (&rest names) (apply #'zen/run--file root names)))
        (all (lambda (program &rest targets)
               (mapcar (lambda (target) (cons program (ensure-list target))) targets))))
    (append
     (apply all "make" (zen/run--make-targets root))
     (when-let* ((file (funcall has "justfile" "Justfile" ".justfile")))
       ;; A recipe may have parameters; `:=' is a variable.
       (apply all "just" (zen/run--matches
                          file "^@?\\([[:alpha:]][[:alnum:]_-]*\\)\\(?:[ \t][^:\n]*\\)?:\\(?:[^=]\\|$\\)")))
     (zen/run--script-targets root)
     (when (funcall has "Cargo.toml") (funcall all "cargo" "build" "run" "test" "clippy"))
     (when (funcall has "go.mod")
       (funcall all "go" '("build" "./...") '("test" "./...") '("vet" "./...")))
     (when (funcall has "mix.exs") (funcall all "mix" "compile" "test"))
     (when (funcall has "pom.xml")
       (funcall all (zen/run--wrapper root "mvnw" "mvn") "compile" "test" "package"))
     (when (funcall has "build.gradle" "build.gradle.kts")
       (funcall all (zen/run--wrapper root "gradlew" "gradle") "build" "test" "run"))
     (when (funcall has "CMakeLists.txt")
       (if-let* ((folder (zen/run--build-folder root "CMakeCache.txt")))
           (list (list "cmake" "--build" folder) (list "ctest" "--test-dir" folder))
         '(("cmake" "-B" "build"))))
     (when (funcall has "meson.build")
       (if-let* ((folder (zen/run--build-folder root "build.ninja")))
           (list (list "meson" "compile" "-C" folder) (list "meson" "test" "-C" folder))
         '(("meson" "setup" "build")))))))

(defvar zen/run--target-history nil "Targets chosen before.")

(defun zen/run-target ()
  "Choose a target of the project, such as build or test, and run it."
  (interactive)
  (when (file-remote-p default-directory) (user-error "This works only with local files"))
  (let* ((root (expand-file-name (if-let* ((project (project-current))) (project-root project)
                                   default-directory)))
         (choices (mapcar (lambda (command) (cons (string-join command " ") command))
                          (or (zen/run--targets root)
                              (user-error "No Makefile or the like in %s"
                                          (abbreviate-file-name root)))))
         ;; The one of last time comes first.
         (last (seq-find (lambda (name) (assoc name choices)) zen/run--target-history))
         (name (completing-read "Run: " choices nil t nil 'zen/run--target-history last))
         (command (cdr (assoc name choices))))
    (unless command (user-error "Nothing chosen"))
    (zen/run--in root
      (save-some-buffers (not compilation-ask-about-save) compilation-save-buffers-predicate)
      (compilation-start (mapconcat #'shell-quote-argument command " ") nil
                         (lambda (_mode) "*Target*")))))

;;; Tests

(defvar zen/test--last nil "Function that runs the last tests again.")

(defun zen/test--no-test ()
  "Say that there is no test at point."
  (user-error "Put the cursor inside a test"))

(defun zen/test--defun ()
  "Return the names around point, from the outside in."
  (when-let* ((name (add-log-current-defun))) (split-string name "[.:]+" t)))

(defun zen/test--python (scope)
  "Return the command for the Python tests in SCOPE.
Without pytest, use the unittest that comes with Python."
  (let* ((root (zen/run--root "pyproject.toml" "pytest.ini" "tox.ini" "setup.cfg" "setup.py"))
         (python (zen/run--python))
         (file (file-relative-name buffer-file-name root))
         (names (when (eq scope 'point)
                  ;; A function inside a test is not a test: stop at the first one.
                  (let (names)
                    (seq-some (lambda (name)
                                (push name names)
                                (string-prefix-p "test" name))
                              (split-string (or (python-info-current-defun) "") "\\." t))
                    (unless (seq-some (lambda (name) (string-match-p "\\`[Tt]est\\|Tests?\\'" name))
                                      names)
                      (zen/test--no-test))
                    (nreverse names)))))
    (if (zerop (zen/run--in root (call-process python nil nil nil "-c" "import pytest")))
        `(,root ,python "-m" "pytest"
                ,@(unless (eq scope 'all) (list (string-join (cons file names) "::"))))
      `(,root ,python "-m" "unittest"
              ,@(when names (list "-k" (string-join names ".")))
              ,@(unless (eq scope 'all) (list file))))))

(defun zen/test--go (scope)
  "Return the command for the Go tests in SCOPE.
Go tests whole folders, so the ones of a file are chosen by name."
  (pcase scope
    ('all (list (zen/run--root "go.mod") "go" "test" "./..."))
    ('point
     (let ((name (car (last (zen/test--defun)))))
       (unless (and name (string-match-p "\\`\\(?:Test\\|Example\\|Fuzz\\)" name))
         (zen/test--no-test))
       (list default-directory "go" "test" "-run" (format "^%s$" name) ".")))
    ('file
     (let (names)
       (save-excursion
         (goto-char (point-min))
         (while (re-search-forward "^func \\(\\(?:Test\\|Example\\|Fuzz\\)[[:alnum:]_]*\\)(" nil t)
           (push (match-string-no-properties 1) names)))
       (unless names (user-error "No tests in this file"))
       (list default-directory "go" "test" "-run"
             (format "^(%s)$" (string-join (nreverse names) "|")) ".")))))

(defun zen/test--rust (scope)
  "Return the command for the Rust tests in SCOPE."
  (let* ((root (zen/run--root "Cargo.toml"))
         (path (file-name-sans-extension (file-relative-name buffer-file-name root)))
         ;; Each file in tests/ is a program; the ones in src/ are modules.
         (program (when (string-match "\\`tests/\\([^/]+\\)" path)
                    (list "--test" (match-string 1 path))))
         (module (when (string-prefix-p "src/" path)
                   (string-remove-suffix
                    "::mod" (string-replace "/" "::" (string-remove-prefix "src/" path))))))
    `(,root "cargo" "test"
            ,@(unless (eq scope 'all) program)
            ,@(pcase scope
                ('point (or (last (zen/test--defun)) (zen/test--no-test)))
                ('file (when (and module (not (member module '("lib" "main"))))
                         (list (concat module "::"))))))))

(defun zen/test--js-name ()
  "Return the name of the test or group around point."
  (let ((origin (point)) name)
    (save-excursion
      (end-of-line)
      (while (and (not name)
                  (re-search-backward
                   (rx symbol-start (or "it" "test" "describe" "suite")
                       (* "." (+ word)) (* space) (group "(") (* (any space "\n"))
                       (group (any "\"'`")))
                   nil t))
        (let ((quote (char-after (match-beginning 2)))
              (start (match-end 2))
              (end (ignore-errors (scan-sexps (match-beginning 1) 1))))
          (when (and end (<= origin end))
            (save-excursion
              (goto-char start)
              (while (not (or (eobp) (eq (char-after) quote)))
                (forward-char (if (eq (char-after) ?\\) 2 1)))
              (setq name (buffer-substring-no-properties start (point))))))))
    (or name (zen/test--no-test))))

(defun zen/test--js (scope)
  "Return the command for the JavaScript or TypeScript tests in SCOPE.
Use the runner installed in the project, or the one that comes with Node."
  (let* ((root (zen/run--root "package.json"))
         (file (file-relative-name buffer-file-name root))
         (one (not (eq scope 'all)))
         ;; The runners read the name as a regular expression.
         (name (when (eq scope 'point)
                 (replace-regexp-in-string "[][.*+?^${}()|\\]" "\\\\\\&" (zen/test--js-name))))
         (local (lambda (program)
                  (let ((path (concat "node_modules/.bin/" program)))
                    (when-let* ((folder (locate-dominating-file root path)))
                      (expand-file-name path folder)))))
         program)
    (cons root
          (cond
           ((setq program (funcall local "vitest"))
            `(,program "run" ,@(when one (list file)) ,@(when name (list "-t" name))))
           ((setq program (funcall local "jest"))
            `(,program ,@(when name (list "-t" name)) ,@(when one (list "--runTestsByPath" file))))
           ((setq program (funcall local "mocha"))
            `(,program ,@(when name (list "-g" name)) ,@(when one (list file))))
           (t `("node" "--test" ,@(when name (list (concat "--test-name-pattern=" name)))
                ,@(when one (list file))))))))

(defun zen/run--project-root (&rest markers)
  "Return the root of the project if it has one of MARKERS, or the closest folder that does.
For tools whose folders inside also have the file, such as CMake."
  (let ((root (when-let* ((project (project-current))) (project-root project))))
    (if (and root (seq-some (lambda (marker) (file-exists-p (expand-file-name marker root)))
                            markers))
        (expand-file-name root)
      (when-let* ((found (seq-some (lambda (marker) (locate-dominating-file default-directory marker))
                                   markers)))
        (expand-file-name found)))))

(defun zen/run--build-folder (root file)
  "Return the folder of ROOT where the project was configured, which holds FILE."
  (seq-find (lambda (folder) (file-exists-p (expand-file-name (concat folder "/" file) root)))
            '("build" "builddir" "_build" "out" "cmake-build-debug")))

(defun zen/test--c (scope)
  "Return the command for the C and C++ tests of the project.
There is no common way to choose one, so any other SCOPE is an error."
  (unless (eq scope 'all)
    (user-error "In C the tests run together: SPC R a"))
  (let (root folder)
    (cond
     ((setq root (zen/run--project-root "meson.build"))
      (setq folder (or (zen/run--build-folder root "build.ninja")
                       (user-error "Configure it first: meson setup build")))
      (list root "meson" "test" "-C" folder "--print-errorlogs"))
     ((setq root (zen/run--project-root "CMakeLists.txt"))
      (setq folder (or (zen/run--build-folder root "CMakeCache.txt")
                       (user-error "Configure it first: cmake -B build")))
      ;; CTest does not build what changed.
      (list root "sh" "-c" (format "cmake --build %s && ctest --test-dir %s --output-on-failure"
                                   folder folder)))
     ((setq root (zen/run--project-root "Makefile" "GNUmakefile" "makefile"))
      (let ((targets (zen/run--make-targets root)))
        (list root "make" (or (seq-find (lambda (name) (member name targets)) '("check" "test" "tests"))
                              (user-error "The Makefile has no target called test or check")))))
     (t (user-error "No Meson, CMake or Make here")))))

(defun zen/run--wrapper (root script program)
  "Return the SCRIPT that ROOT brings for its build tool, or else PROGRAM."
  (if (file-exists-p (expand-file-name script root)) (concat "./" script) program))

(defun zen/test--java (scope)
  "Return the command for the Java tests in SCOPE, with Maven or Gradle."
  (let* ((class (file-name-base buffer-file-name))
         (method (when (eq scope 'point)
                   (let ((name (car (last (zen/test--defun)))))
                     (if (or (null name) (equal name class)) (zen/test--no-test) name))))
         root)
    (cond
     ((setq root (locate-dominating-file default-directory "pom.xml"))
      `(,(expand-file-name root) ,(zen/run--wrapper root "mvnw" "mvn") "test"
        ,@(unless (eq scope 'all)
            (list (concat "-Dtest=" class (when method (concat "#" method)))))))
     ((setq root (or (locate-dominating-file default-directory "build.gradle.kts")
                     (locate-dominating-file default-directory "build.gradle")))
      ;; The script is in the root, which may be above this part of the project.
      (let ((top (or (locate-dominating-file default-directory "gradlew") root)))
        `(,(expand-file-name root)
          ,(if (file-exists-p (expand-file-name "gradlew" top)) (expand-file-name "gradlew" top)
             "gradle")
          "test"
          ,@(unless (eq scope 'all)
              (list "--tests" (concat "*" class (when method (concat "." method))))))))
     (t (user-error "No Maven or Gradle here")))))

(defun zen/test--ruby (scope)
  "Return the command for the Ruby tests in SCOPE: RSpec for a spec, or Minitest."
  (let* ((root (zen/run--root "Gemfile" "Rakefile"))
         (file (file-relative-name buffer-file-name root))
         (bundle (when (file-exists-p (expand-file-name "Gemfile" root)) '("bundle" "exec"))))
    (cond
     ((or (string-suffix-p "_spec.rb" file)
          (and (eq scope 'all) (file-directory-p (expand-file-name "spec" root))))
      `(,root ,@bundle "rspec"
              ,@(pcase scope
                  ('point (list (format "%s:%d" file (line-number-at-pos nil t))))
                  ('file (list file)))))
     ((eq scope 'all) `(,root ,@bundle "rake" "test"))
     (t (let ((name (when (eq scope 'point) (car (last (split-string (or (add-log-current-defun) "")
                                                                     "[#.:]+" t))))))
          (when (and (eq scope 'point) (not (and name (string-prefix-p "test_" name))))
            (zen/test--no-test))
          `(,root ,@bundle "ruby" "-Ilib" "-Itest" ,file ,@(when name (list "-n" name))))))))

(defun zen/test--php (scope)
  "Return the command for the PHP tests in SCOPE, with the PHPUnit of the project."
  (let* ((root (zen/run--root "phpunit.xml" "phpunit.xml.dist" "composer.json"))
         (local (expand-file-name "vendor/bin/phpunit" root))
         (name (when (eq scope 'point)
                 (or (car (last (zen/test--defun))) (zen/test--no-test)))))
    `(,root ,(if (file-exists-p local) local "phpunit")
            ,@(when name (list "--filter" (format "/::%s( |$)/" name)))
            ,@(unless (eq scope 'all) (list (file-relative-name buffer-file-name root))))))

(defun zen/test--elixir (scope)
  "Return the command for the Elixir tests in SCOPE."
  (let* ((root (zen/run--root "mix.exs"))
         (file (file-relative-name buffer-file-name root)))
    `(,root "mix" "test"
            ,@(pcase scope
                ('point (list (format "%s:%d" file (line-number-at-pos nil t))))
                ('file (list file))))))

(defun zen/test--elisp (scope)
  "Return a function that runs the ERT tests in SCOPE in this Emacs."
  (require 'ert)
  (let ((buffer (current-buffer)) names)
    (save-excursion
      (if (eq scope 'point)
          (progn (end-of-line) (beginning-of-defun))
        (goto-char (point-min)))
      (if (eq scope 'point)
          (when (looking-at "(ert-deftest[ \t\n]+\\([^ \t\n()]+\\)")
            (push (intern (match-string-no-properties 1)) names))
        (while (re-search-forward "^(ert-deftest[ \t\n]+\\([^ \t\n()]+\\)" nil t)
          (push (intern (match-string-no-properties 1)) names))))
    (cond ((eq scope 'all) (lambda () (ert-run-tests-interactively t)))
          ((null names) (zen/test--no-test))
          (t (lambda ()
               ;; Read again, so that the last tests run with the code of now.
               (when (buffer-live-p buffer) (with-current-buffer buffer (eval-buffer)))
               (ert-run-tests-interactively (cons 'member names)))))))

(defun zen/test--run (scope)
  "Run the tests in SCOPE: `point', `file' or `all'."
  (unless buffer-file-name (user-error "Open a file of the project first"))
  (let ((plan (funcall (or (zen/language-get :test)
                           (user-error "No tests for %s; see `zen/languages'" major-mode))
                       scope))
        (environment process-environment)
        (path exec-path))
    (setq zen/test--last
          (if (functionp plan)
              plan
            (lambda ()
              (let ((process-environment environment) (exec-path path))
                (zen/test--compile (car plan) (cdr plan))))))
    (if (functionp plan) (funcall plan) (zen/test--compile (car plan) (cdr plan)))))

(defun zen/test--compile (folder command)
  "Run COMMAND, a list, in FOLDER and show the output as a compilation."
  (zen/run--in folder
    (save-some-buffers (not compilation-ask-about-save) compilation-save-buffers-predicate)
    (compilation-start (mapconcat #'shell-quote-argument command " ") nil
                       (lambda (_mode) "*Tests*"))))

(defun zen/test-at-point ()
  "Run the test at point."
  (interactive)
  (zen/test--run 'point))

(defun zen/test-file ()
  "Run the tests of this file."
  (interactive)
  (zen/test--run 'file))

(defun zen/test-all ()
  "Run every test of the project."
  (interactive)
  (zen/test--run 'all))

(defun zen/test-again ()
  "Run the last tests again, from any file."
  (interactive)
  (if zen/test--last (funcall zen/test--last) (user-error "No tests were run yet")))

(provide 'zen-run)
;;; zen-run.el ends here
