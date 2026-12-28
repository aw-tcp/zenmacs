;;; zen-files-test.el --- Paths, links and the modes of files -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'ert)
(require 'url-util)
(defvar zen/private-folders)
(load (expand-file-name "lisp/zen-files.el" zen-test/root) nil t)

(defmacro zen-test/with-repository (&rest body)
  "Run BODY in a file of three lines, pushed to a remote that says it is GitHub."
  `(let* ((root (file-name-as-directory (file-truename (make-temp-file "zen-files-" t))))
          (path (expand-file-name "src/a b.txt" root))
          (default-directory root) (kill-ring nil) (inhibit-message t)
          (vc-handled-backends '(Git)) (interprogram-cut-function nil)
          (process-environment (append '("GIT_CONFIG_GLOBAL=/dev/null" "GIT_CONFIG_SYSTEM=/dev/null")
                                       process-environment))
          (git (lambda (&rest args) (should (eq 0 (apply #'call-process "git" nil nil nil args)))))
          (commit (lambda (message)
                    (funcall git "add" ".")
                    (funcall git "-c" "user.name=t" "-c" "user.email=t@localhost"
                             "commit" "-qm" message))))
     (make-directory (file-name-directory path) t)
     (write-region "one\ntwo\nthree\n" nil path nil 'silent)
     (funcall git "init" "-q" "-b" "main")
     (funcall commit "first")
     (funcall git "remote" "add" "origin" "git@github.com:me/it.git")
     (funcall git "update-ref" "refs/remotes/origin/main" "HEAD")
     (funcall git "branch" "-q" "--set-upstream-to=origin/main")
     (let ((buffer (find-file-noselect path)))
       (unwind-protect (with-current-buffer buffer ,@body)
         (when (buffer-live-p buffer)
           (with-current-buffer buffer (set-buffer-modified-p nil))
           (kill-buffer buffer))
         (delete-directory root t)))))

(ert-deftest zen-files-place-names-the-lines ()
  (zen-test/with-repository
   (goto-char (point-min))
   (zen/copy-place)
   (should (equal (car kill-ring) "src/a b.txt:1"))
   ;; Two whole lines: the selection ends at the start of the third.
   (let ((transient-mark-mode t))
     (push-mark (point) t t)
     (forward-line 2)
     (zen/copy-place))
   (should (equal (car kill-ring) "src/a b.txt:1-2"))
   (zen/copy-path)
   (should (equal (car kill-ring) path))))

(ert-deftest zen-files-link-uses-a-commit-that-was-pushed ()
  (zen-test/with-repository
   (let ((pushed (zen/files--git "rev-parse" "HEAD")))
     (goto-char (point-min))
     (forward-line 1)
     (zen/copy-link)
     (should (equal (car kill-ring)
                    (format "https://github.com/me/it/blob/%s/src/a%%20b.txt#L2" pushed)))
     ;; The site does not know a commit that is only here.
     (write-region "x" nil (expand-file-name "new.txt" root) nil 'silent)
     (let ((default-directory root)) (funcall commit "second"))
     (zen/copy-link)
     (should (string-search pushed (car kill-ring))))))

(ert-deftest zen-files-link-knows-the-sites ()
  (pcase-dolist (`(,url ,link)
                 '(("https://user:key@gitlab.com/a/b/c.git" "https://gitlab.com/a/b/c/-/blob/C/f#L1-3")
                   ("ssh://git@codeberg.org:22/a/b.git" "https://codeberg.org/a/b/src/commit/C/f#L1-L3")
                   ("https://bitbucket.org/a/b" "https://bitbucket.org/a/b/src/C/f#lines-1:3")
                   ("git@github.com:a/b" "https://github.com/a/b/blob/C/f#L1-L3")))
    (should (equal link (zen/files--link url "C" "f" 1 3))))
  (should-error (zen/files--link "/srv/git/b.git" "C" "f" 1 1) :type 'user-error)
  (should-error (zen/files--link "https://example.org/b" "C" "f" 1 1) :type 'user-error))

(ert-deftest zen-files-delete-uses-the-trash-without-asking ()
  (zen-test/with-repository
   (goto-char (point-max))
   (insert "not saved")
   (let (trashed (delete-by-moving-to-trash t))
     (cl-letf (((symbol-function 'move-file-to-trash)
                (lambda (file)
                  (push (cons file (with-temp-buffer (insert-file-contents file) (buffer-string)))
                        trashed)))
               ((symbol-function 'yes-or-no-p) (lambda (&rest _) (ert-fail "It asked"))))
       (zen/delete-file)
       (should (equal path (caar trashed)))
       ;; Nothing typed is lost.
       (should (string-search "not saved" (cdar trashed)))
       (should-not (buffer-live-p buffer))))))

(ert-deftest zen-files-have-a-mode ()
  "Packages load after the core and put their modes first."
  (let ((auto-mode-alist (copy-sequence auto-mode-alist))
        (major-mode-remap-alist (copy-sequence major-mode-remap-alist)))
    (with-temp-buffer
      (insert-file-contents (expand-file-name "core/base.el" zen-test/root))
      (search-forward "(add-to-list 'major-mode-remap-alist")
      (goto-char (match-beginning 0)) (eval (read (current-buffer)) t)
      (search-forward "(dolist (entry '((\"/\\\\.")
      (goto-char (match-beginning 0)) (eval (read (current-buffer)) t))
    (push '("\\.md\\'" . markdown-mode) auto-mode-alist)
    (pcase-dolist (`(,file . ,mode) '(("/p/.gitignore" . conf-unix-mode) ("/p/.env" . conf-unix-mode)
                                      ("/p/.env.local" . conf-unix-mode)
                                      ("/p/a.service" . conf-unix-mode) ("/p/a.ebuild" . sh-mode)
                                      ("/p/a.md" . markdown-ts-mode)))
      (let ((found (assoc-default file auto-mode-alist #'string-match)))
        (should (eq mode (alist-get found major-mode-remap-alist found)))
        (when (eq found 'sh-mode) (should (fboundp found)))))))

(ert-deftest zen-hooks-name-real-functions ()
  ;; Consult removed a mode that a hook still named, and Embark Collect stopped with an error.
  (require 'embark-consult)
  (with-temp-buffer
    (dolist (file '("core/navigation.el" "core/completion.el"))
      (goto-char (point-max))
      (insert-file-contents (expand-file-name file zen-test/root)))
    (goto-char (point-min))
    (should-not (search-forward "consult-preview-at-point-mode" nil t)))
  (with-temp-buffer (embark-collect-mode) (should (derived-mode-p 'embark-collect-mode))))

(ert-deftest zen-files-state-is-not-recent ()
  ;; Recentf abbreviates the names, and the regexps with the whole path never matched.
  (let* ((user-emacs-directory (file-name-as-directory (make-temp-file "zen-state-" t)))
         (abbreviated-home-dir nil)
         (process-environment (cons (concat "HOME=" (directory-file-name user-emacs-directory))
                                    process-environment)))
    (unwind-protect
        (progn
          (make-directory (locate-user-emacs-file "var/tutor") t)
          (should (zen/state-file-p "~/var/tutor/garden.py"))
          (should (zen/state-file-p "~/var"))
          (should-not (zen/state-file-p "~/various/a.txt"))
          (should-not (zen/state-file-p "~/init.el")))
      (delete-directory user-emacs-directory t))))

(ert-deftest zen-files-state-is-not-a-project ()
  ;; The list asks with the project, not with its folder, and an error there stopped every
  ;; command that opens one, such as the terminal.
  (let* ((user-emacs-directory (file-name-as-directory (make-temp-file "zen-state-" t)))
         (state (locate-user-emacs-file "var/tutor/practice/"))
         (mine (locate-user-emacs-file "mine/"))
         (project-list-file (locate-user-emacs-file "projects.eld"))
         (project--list 'unset)
         (project-prune-zombie-projects nil) ; It drops the ones in /tmp.
         (zen/private-folders nil) ; The tests of security put all of /tmp there.
         (project-list-exclude (list #'zen/state-project-p)))
    (unwind-protect
        (progn
          (dolist (folder (list state mine))
            (make-directory folder t)
            (project-remember-project (list 'vc 'Git folder)))
          (should (equal (mapcar #'expand-file-name (project-known-project-roots))
                         (list (expand-file-name mine)))))
      (delete-directory user-emacs-directory t))))

(with-temp-buffer
  (insert-file-contents (expand-file-name "core/base.el" zen-test/root))
  (search-forward "(define-advice kill-ring-save")
  (goto-char (match-beginning 0))
  (eval (read (current-buffer)) t)
  (advice-remove 'kill-ring-save #'kill-ring-save@zen-line))

(ert-deftest zen-copy-takes-the-line-without-a-selection ()
  (with-temp-buffer
    (insert "one\ntwo\n\n")
    (goto-char 2)
    ;; Without any mark, Emacs failed after copying.
    (should-not (mark t))
    (let ((kill-ring nil) (interprogram-cut-function nil) (transient-mark-mode t)
          (inhibit-message t))
      (unwind-protect
          (progn
            (advice-add 'kill-ring-save :around #'kill-ring-save@zen-line)
            (call-interactively #'kill-ring-save)
            (should (equal (car kill-ring) "one"))
            ;; An old mark, not shown, is not a selection.
            (push-mark 6 t nil)
            (call-interactively #'kill-ring-save)
            (should (equal (car kill-ring) "one"))
            (push-mark 7 t t)
            (call-interactively #'kill-ring-save)
            (should (equal (car kill-ring) "ne\ntw"))
            (deactivate-mark)
            (goto-char (1- (point-max)))
            (goto-char (point-max))
            (should-error (call-interactively #'kill-ring-save) :type 'user-error))
        (advice-remove 'kill-ring-save #'kill-ring-save@zen-line)))))
