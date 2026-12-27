;;; zen-dired-test.el --- Dired with the keys of Meow -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'ert)
(require 'dired)
(require 'dired-aux)
(require 'zen-tools)

(defmacro zen-test/with-folders (&rest body)
  "Run BODY with the folders ONE, holding a.txt, b.txt and sub/, and TWO."
  `(let* ((root (file-name-as-directory (make-temp-file "zen-dired-" t)))
          (one (expand-file-name "one/" root)) (two (expand-file-name "two/" root))
          (zen/dired-held nil) (inhibit-message t) (dired-kill-when-opening-new-dired-buffer nil))
     (unwind-protect
         (save-window-excursion
           (make-directory (expand-file-name "sub" one) t) (make-directory two)
           (dolist (name '("a.txt" "b.txt" "sub/c.txt"))
             (write-region name nil (expand-file-name name one) nil 'silent))
           ,@body)
       (dolist (buffer (buffer-list))
         (when (string-prefix-p root (buffer-local-value 'default-directory buffer))
           (kill-buffer buffer)))
       (delete-directory root t))))

(defun zen-test/names (folder) (directory-files folder nil "\\`[^.]"))

(ert-deftest zen-dired-copies-the-selection ()
  (zen-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (dired-mark 1)
   (dired-goto-file (expand-file-name "sub" one))
   (dired-mark 1)
   (zen/dired-copy)
   (dired two)
   (zen/dired-paste)
   (should (equal (zen-test/names two) '("a.txt" "sub")))
   (should (file-exists-p (expand-file-name "sub/c.txt" two)))
   (should (equal (zen-test/names one) '("a.txt" "b.txt" "sub")))))

(ert-deftest zen-dired-copies-only-files ()
  (zen-test/with-folders
   (dired one)
   (goto-char (point-min))
   (should-error (zen/dired-copy) :type 'user-error)
   (should-not zen/dired-held)
   ;; With a region, the text.
   (let ((transient-mark-mode t) (kill-ring nil) (interprogram-cut-function nil))
     (set-mark (point)) (end-of-line) (activate-mark)
     (zen/dired-copy)
     (should (string-search "one" (car kill-ring))))))

(ert-deftest zen-dired-pastes-a-copy-beside-the-original ()
  (zen-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (zen/dired-copy) (zen/dired-paste) (zen/dired-paste)
   (should (equal (zen-test/names one) '("a (2).txt" "a (3).txt" "a.txt" "b.txt" "sub")))))

(ert-deftest zen-dired-moves-once-and-never-into-itself ()
  (zen-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "sub" one))
   (zen/dired-cut)
   (should-error (zen/dired-paste) :type 'user-error)
   (dired (expand-file-name "sub" one))
   (should-error (zen/dired-paste) :type 'user-error)
   (dired two)
   (zen/dired-paste)
   (should (equal (zen-test/names one) '("a.txt" "b.txt")))
   (should (equal (zen-test/names two) '("sub")))
   (should-error (zen/dired-paste) :type 'user-error)))

(ert-deftest zen-dired-keeps-the-target-unless-confirmed ()
  (zen-test/with-folders
   (write-region "mine" nil (expand-file-name "a.txt" two) nil 'silent)
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (zen/dired-copy)
   (dired two)
   (cl-letf (((symbol-function 'dired-query) #'ignore)) (zen/dired-paste))
   (should (equal "mine" (with-temp-buffer
                           (insert-file-contents (expand-file-name "a.txt" two))
                           (buffer-string))))))

(ert-deftest zen-dired-throws-away-media ()
  ;; Ready Player signaled an error for the new name in the trash, and the file stayed.
  (require 'ready-player)
  (zen-test/with-folders
   (let ((file (expand-file-name "clip.mp4" one)) (trash-directory two)
         (delete-by-moving-to-trash t)
         (file-name-handler-alist (copy-sequence file-name-handler-alist))
         (auto-mode-alist auto-mode-alist))
     (write-region "12345" nil file nil 'silent)
     (ready-player-add-to-auto-mode-alist)
     (with-temp-buffer
       (insert-file-contents (expand-file-name "modules/media.el" zen-test/root))
       (search-forward "(define-advice ready-player-file-name-handler")
       (goto-char (match-beginning 0))
       (eval (read (current-buffer)) t))
     (move-file-to-trash file)
     (should-not (directory-files one nil "clip"))
     (should (equal (zen-test/names two) '("clip.mp4"))))))

(ert-deftest zen-dired-hides-the-hidden-files-everywhere ()
  (zen-test/with-folders
   (dolist (name '(".secret" "a.elc")) (write-region "" nil (expand-file-name name one) nil 'silent))
   (let ((dired-listing-switches "-Al") (zen/dired-hide-hidden nil)
         (dired-mode-hook '(zen/dired-apply-hidden)))
     (dired one)
     (should (dired-goto-file (expand-file-name ".secret" one)))
     (zen/dired-toggle-hidden)
     (should-not (dired-goto-file (expand-file-name ".secret" one)))
     (should (dired-goto-file (expand-file-name "a.elc" one)))
     ;; Also in the folders opened later.
     (write-region "" nil (expand-file-name ".other" two) nil 'silent)
     (dired two)
     (should-not (dired-goto-file (expand-file-name ".other" two)))
     ;; A folder that no longer exists does not stop the others.
     (dired-noselect (expand-file-name "sub" one))
     (delete-directory (expand-file-name "sub" one) t)
     (zen/dired-toggle-hidden)
     (revert-buffer)
     (should (dired-goto-file (expand-file-name ".other" two))))))

(ert-deftest zen-dired-renames-in-git-only-inside-the-repository ()
  ;; Git refuses to move a file to another repository.
  (zen-test/with-folders
   (let ((dired-vc-rename-file t)
         (git (lambda (folder &rest args)
                (let ((default-directory folder))
                  (with-temp-buffer
                    (should (eq 0 (apply #'call-process "git" nil t nil "-c" "user.name=t"
                                         "-c" "user.email=t@t" args)))
                    (buffer-string))))))
     (dolist (folder (list one two)) (funcall git folder "init" "-q"))
     (funcall git one "add" ".")
     (funcall git one "commit" "-qm" "Files")
     (dired-rename-file (expand-file-name "a.txt" one) (expand-file-name "z.txt" one) nil)
     (should (string-match-p "^R  a.txt -> z.txt" (funcall git one "status" "--porcelain")))
     (dired-rename-file (expand-file-name "b.txt" one) (expand-file-name "b.txt" two) nil)
     (should (equal (zen-test/names two) '("b.txt")))
     (should-not (member "b.txt" (zen-test/names one))))))

(ert-deftest zen-dired-copies-see-the-real-size-of-media ()
  (require 'ready-player)
  (zen-test/with-folders
   (let ((file (expand-file-name "clip.mp4" one))
         (file-name-handler-alist (copy-sequence file-name-handler-alist))
         (auto-mode-alist auto-mode-alist))
     (write-region "12345" nil file nil 'silent)
     (ready-player-add-to-auto-mode-alist)
     (should (= 0 (file-attribute-size (file-attributes file))))
     (should (= 5 (file-attribute-size (zen/dired-real-attributes #'file-attributes file))))
     (should-not (zen/dired-real-attributes
                  #'file-attributes (expand-file-name "new.mp4" two))))))

(provide 'zen-dired-test)
;;; zen-dired-test.el ends here
