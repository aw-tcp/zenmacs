;;; packages.el -*- lexical-binding: t; -*-
;; Generated from packages.org -- do not edit.

(defvar elpaca-installer-version 0.12)
(defvar elpaca-directory (expand-file-name "elpaca/" user-emacs-directory))
(defvar elpaca-builds-directory (expand-file-name "builds/" elpaca-directory))
(defvar elpaca-sources-directory (expand-file-name "sources/" elpaca-directory))
;; The lock file only covers what Elpaca installs, so its own commit is read here.
;; A commit that is not the newest needs the full history, hence no depth.
(defvar zen/elpaca-ref
  (let ((lock (locate-user-emacs-file "elpaca.lock")))
    (when (file-readable-p lock)
      (with-temp-buffer
        (insert-file-contents lock)
        (let ((entry (alist-get 'elpaca (read (current-buffer)))))
          (plist-get (plist-get entry :recipe) :ref)))))
  "Commit of Elpaca in the lock file.")
(defvar zen/applied-lock-file (expand-file-name "lock.eld" elpaca-directory)
  "Copy of the lock file that the installed packages follow.")

(defun zen/lock-refs (file)
  "Return the packages of the lock FILE as (ID . COMMIT)."
  (with-temp-buffer
    (insert-file-contents file)
    (mapcar (lambda (entry)
              (cons (car entry) (plist-get (plist-get (cdr entry) :recipe) :ref)))
            (read (current-buffer)))))

(defun zen/package-source (id)
  "Return the folder with the source of the installed package ID, or nil."
  (let ((build (expand-file-name (symbol-name id) elpaca-builds-directory))
        (sources (file-name-as-directory (file-truename elpaca-sources-directory))))
    (when-let* (((file-directory-p build))
                (link (seq-find #'file-symlink-p (directory-files build t "\\.el\\'")))
                (file (file-truename link))
                ((string-prefix-p sources file)))
      (expand-file-name (car (split-string (substring file (length sources)) "/"))
                        sources))))

(defun zen/drop-outdated-packages ()
  "Delete the packages whose commit changed in the lock file.
Elpaca only reads the commit when it installs, so they come back up to date.
A package with local changes stays, with a warning."
  (let ((lock (locate-user-emacs-file "elpaca.lock"))
        (text (lambda (file) (with-temp-buffer (insert-file-contents-literally file)
                                               (buffer-string)))))
    (when (and (file-readable-p lock)
               (not (and (file-readable-p zen/applied-lock-file)
                         (equal (funcall text lock) (funcall text zen/applied-lock-file)))))
      (when (file-readable-p zen/applied-lock-file)
        (let* ((old (zen/lock-refs zen/applied-lock-file))
               (changed (seq-filter (lambda (entry)
                                      (let ((ref (alist-get (car entry) old)))
                                        (and ref (not (equal ref (cdr entry))))))
                                    (zen/lock-refs lock)))
               (stale (delete-dups (delq nil (mapcar (lambda (entry)
                                                       (zen/package-source (car entry)))
                                                     changed)))))
          (dolist (source stale)
            (let ((default-directory (file-name-as-directory source)))
              (when (with-temp-buffer
                      (call-process "git" nil t nil "status" "--porcelain"
                                    "--untracked-files=no")
                      (> (buffer-size) 0))
                (display-warning 'zenmacs (format "Not updated, it has local changes: %s"
                                                  source))
                (setq stale (remove source stale)))))
          ;; Several packages can share a source, as Magit and Magit Section do.
          (dolist (build (directory-files elpaca-builds-directory nil "\\`[^.]"))
            (when (member (zen/package-source (intern build)) stale)
              (delete-directory (expand-file-name build elpaca-builds-directory) t)))
          (dolist (source stale) (delete-directory source t))))
      (make-directory elpaca-directory t)
      (copy-file lock zen/applied-lock-file t))))
(zen/drop-outdated-packages)

(defvar elpaca-order `(elpaca :repo "https://github.com/progfolio/elpaca.git"
                              :ref ,zen/elpaca-ref :depth nil :inherit ignore
                              :files (:defaults "elpaca-test.el" (:exclude "extensions"))
                              :build (:not elpaca-activate)))
(let* ((repo  (expand-file-name "elpaca/" elpaca-sources-directory))
       (build (expand-file-name "elpaca/" elpaca-builds-directory))
       (order (cdr elpaca-order))
       (default-directory repo))
  (add-to-list 'load-path (if (file-exists-p build) build repo))
  (unless (file-exists-p repo)
    (make-directory repo t)
    (when (<= emacs-major-version 28) (require 'subr-x))
    (condition-case-unless-debug err
        (if-let* ((buffer (pop-to-buffer-same-window "*elpaca-bootstrap*"))
                  ((zerop (apply #'call-process `("git" nil ,buffer t "clone"
                                                  ,@(when-let* ((depth (plist-get order :depth)))
                                                      (list (format "--depth=%d" depth) "--no-single-branch"))
                                                  ,(plist-get order :repo) ,repo))))
                  ((zerop (call-process "git" nil buffer t "checkout"
                                        (or (plist-get order :ref) "--"))))
                  (emacs (concat invocation-directory invocation-name))
                  ((zerop (call-process emacs nil buffer nil "-Q" "-L" "." "--batch"
                                        "--eval" "(byte-recompile-directory \".\" 0 'force)")))
                  ((require 'elpaca))
                  ((elpaca-generate-autoloads "elpaca" repo)))
            (progn (message "%s" (buffer-string)) (kill-buffer buffer))
          (error "%s" (with-current-buffer buffer (buffer-string))))
      ((error) (warn "%s" err) (delete-directory repo 'recursive))))
  (unless (require 'elpaca-autoloads nil t)
    (require 'elpaca)
    (elpaca-generate-autoloads "elpaca" repo)
    (let ((load-source-file-function nil)) (load "./elpaca-autoloads"))))
(add-hook 'after-init-hook #'elpaca-process-queues)
(elpaca `(,@elpaca-order))

(elpaca elpaca-use-package
  ;; Enable use-package :ensure support for Elpaca.
  (elpaca-use-package-mode))

(setq elpaca-lock-file (locate-user-emacs-file "elpaca.lock"))

(defun zen/lock-packages ()
  "Record the commit of every package, to be committed with the configuration.
The packages of the personal configuration are left out."
  (interactive)
  (let ((elpaca-lock-file-functions
         (append elpaca-lock-file-functions
                 (when zen/distribution-packages
                   (list (lambda (e) (memq (elpaca<-id e) zen/distribution-packages)))))))
    (elpaca-write-lock-file elpaca-lock-file))
  (copy-file elpaca-lock-file zen/applied-lock-file t))

(defvar zen/distribution-packages nil
  "Packages of Zenmacs, when the personal configuration may add others.")

(defun zen/git (&rest args)
  "Run Git with ARGS on the configuration and return its output, or signal an error."
  (let ((default-directory (file-name-as-directory (file-truename user-emacs-directory)))
        (process-environment (cons "GIT_TERMINAL_PROMPT=0" process-environment)))
    (with-temp-buffer
      (unless (eq 0 (apply #'call-process "git" nil t nil args))
        (user-error "Git: %s" (string-trim (buffer-string))))
      (string-trim (buffer-string)))))

(defun zen/update-source ()
  "Return the branch that updates come from.
It is `stable', which only moves to a commit after every test passed on it.  A copy
of the repository without that branch follows the one it tracks."
  (let ((stable (concat (car (split-string (zen/git "rev-parse" "--abbrev-ref" "@{upstream}") "/"))
                        "/stable")))
    (if (ignore-errors (zen/git "rev-parse" "--verify" "--quiet" (concat "refs/remotes/" stable)))
        stable
      "@{upstream}")))

(defun zen/update ()
  "Show what is new in Zenmacs, and update and restart if accepted."
  (interactive)
  (unless (string-empty-p (zen/git "status" "--porcelain" "--untracked-files=no"))
    (user-error "Commit or undo your changes to Zenmacs first"))
  (message "Looking for updates…")
  (zen/git "fetch" "--quiet" "--tags")
  (let* ((source (zen/update-source))
         (news (zen/git "log" "--format=- %s" (concat "HEAD.." source))))
    (if (string-empty-p news)
        (message "Zenmacs is up to date")
      (when (save-window-excursion
              (with-help-window "*Zenmacs update*"
                (princ (concat "New in Zenmacs\n\n" news "\n")))
              (yes-or-no-p "Update Zenmacs? "))
        (zen/git "merge" "--ff-only" "--quiet" source)
        (message "Updated; restart to use it")
        (zen/restart)))))

(defun zen/rollback ()
  "Show what the last update brought, and undo it and restart if accepted.
Git keeps the commit from before a merge or a pull in ORIG_HEAD."
  (interactive)
  (unless (string-empty-p (zen/git "status" "--porcelain" "--untracked-files=no"))
    (user-error "Commit or undo your changes to Zenmacs first"))
  (let ((changes (ignore-errors
                   (zen/git "merge-base" "--is-ancestor" "ORIG_HEAD" "HEAD")
                   (zen/git "log" "--format=- %s" "ORIG_HEAD..HEAD"))))
    (when (or (null changes) (string-empty-p changes))
      (user-error "No update to undo"))
    ;; Moving back would drop them from the branch.
    (unless (string-empty-p (zen/git "log" "--format=%h" "@{upstream}..HEAD"))
      (user-error "You have commits that are not published; use Git to go back"))
    (when (save-window-excursion
            (with-help-window "*Zenmacs update*"
              (princ (concat "Going back removes\n\n" changes "\n")))
            (yes-or-no-p "Undo the last update? "))
      (zen/git "reset" "--keep" "--quiet" "ORIG_HEAD")
      (message "Undone; restart to use it")
      (zen/restart))))

(defvar meow-motion-mode)

(defun zen/original-command (key)
  "Return what KEY does in this mode without Meow, or nil."
  (let* ((meow-motion-mode nil)
         (command (key-binding key)))
    (and (commandp command) (not (memq command '(undefined self-insert-command))) command)))

(defun zen/original-key ()
  "Do what this mode has on the key pressed with Meta, which Meow took to move."
  (interactive)
  (let* ((key (vector (event-basic-type last-command-event)))
         (command (or (zen/original-command key)
                      (user-error "This mode has nothing on %s" (key-description key)))))
    (setq this-command command)
    (call-interactively command)))

(use-package meow
  :ensure t
  :demand t
  :config
  (defun meow-setup ()
    (setq meow-cheatsheet-layout meow-cheatsheet-layout-qwerty)
    (meow-motion-define-key
     '("j" . meow-next)
     '("k" . meow-prev)
     '("M-j" . zen/original-key)
     '("M-k" . zen/original-key)
     '("<escape>" . ignore))
    (meow-leader-define-key
     ;; Use SPC (0-9) for digit arguments.
     '("1" . meow-digit-argument)
     '("2" . meow-digit-argument)
     '("3" . meow-digit-argument)
     '("4" . meow-digit-argument)
     '("5" . meow-digit-argument)
     '("6" . meow-digit-argument)
     '("7" . meow-digit-argument)
     '("8" . meow-digit-argument)
     '("9" . meow-digit-argument)
     '("0" . meow-digit-argument)
     '("/" . meow-keypad-describe-key)
     '("?" . meow-cheatsheet))
    (meow-normal-define-key
     '("0" . meow-expand-0)
     '("9" . meow-expand-9)
     '("8" . meow-expand-8)
     '("7" . meow-expand-7)
     '("6" . meow-expand-6)
     '("5" . meow-expand-5)
     '("4" . meow-expand-4)
     '("3" . meow-expand-3)
     '("2" . meow-expand-2)
     '("1" . meow-expand-1)
     '("-" . negative-argument)
     '(";" . meow-reverse)
     '("," . meow-inner-of-thing)
     '("." . meow-bounds-of-thing)
     '("[" . meow-beginning-of-thing)
     '("]" . meow-end-of-thing)
     '("a" . meow-append)
     '("A" . meow-open-below)
     '("b" . meow-back-word)
     '("B" . meow-back-symbol)
     '("c" . meow-change)
     '("d" . meow-delete)
     '("D" . meow-backward-delete)
     '("e" . meow-next-word)
     '("E" . meow-next-symbol)
     '("f" . meow-find)
     '("g" . meow-cancel-selection)
     '("G" . meow-grab)
     '("h" . meow-left)
     '("H" . meow-left-expand)
     '("i" . meow-insert)
     '("I" . meow-open-above)
     '("j" . meow-next)
     '("J" . meow-next-expand)
     '("k" . meow-prev)
     '("K" . meow-prev-expand)
     '("l" . meow-right)
     '("L" . meow-right-expand)
     '("m" . meow-join)
     '("n" . meow-search)
     '("o" . meow-block)
     '("O" . meow-to-block)
     '("p" . meow-yank)
     '("q" . meow-quit)
     '("r" . meow-replace)
     '("R" . meow-swap-grab)
     '("s" . meow-kill)
     '("S" . zen/surround)
     '("t" . meow-till)
     '("u" . meow-undo)
     '("U" . meow-undo-in-selection)
     '("v" . meow-visit)
     '("w" . meow-mark-word)
     '("W" . meow-mark-symbol)
     '("x" . meow-line)
     '("X" . meow-goto-line)
     '("y" . meow-save)
     '("Y" . meow-sync-grab)
     '("z" . meow-pop-selection)
     '("'" . repeat)
     '("?" . zen/menu)
     '("=" . meow-indent)
     '("<escape>" . ignore)))
  (meow-setup)
  (setq meow-cursor-type-insert 'box) ; Only the color marks insert mode.
  (meow-global-mode 1))
