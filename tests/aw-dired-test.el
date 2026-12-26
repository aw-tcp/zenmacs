;;; aw-dired-test.el --- Dired with the keys of Meow -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'ert)
(require 'dired)
(require 'dired-aux)
(require 'aw-tools)

(defmacro aw-test/with-folders (&rest body)
  "Run BODY with the folders ONE, holding a.txt, b.txt and sub/, and TWO."
  `(let* ((root (file-name-as-directory (make-temp-file "aw-dired-" t)))
          (one (expand-file-name "one/" root)) (two (expand-file-name "two/" root))
          (aw/dired-held nil) (inhibit-message t) (dired-kill-when-opening-new-dired-buffer nil))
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

(defun aw-test/names (folder) (directory-files folder nil "\\`[^.]"))

(ert-deftest aw-dired-copies-the-selection ()
  (aw-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (aw/dired-select 1)
   (dired-goto-file (expand-file-name "sub" one))
   (aw/dired-select 1)
   (aw/dired-copy)
   (dired two)
   (aw/dired-paste)
   (should (equal (aw-test/names two) '("a.txt" "sub")))
   (should (file-exists-p (expand-file-name "sub/c.txt" two)))
   (should (equal (aw-test/names one) '("a.txt" "b.txt" "sub")))))

(ert-deftest aw-dired-pastes-a-copy-beside-the-original ()
  (aw-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (aw/dired-copy) (aw/dired-paste) (aw/dired-paste)
   (should (equal (aw-test/names one) '("a (2).txt" "a (3).txt" "a.txt" "b.txt" "sub")))))

(ert-deftest aw-dired-moves-once-and-never-into-itself ()
  (aw-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "sub" one))
   (aw/dired-cut)
   (should-error (aw/dired-paste) :type 'user-error)
   (dired (expand-file-name "sub" one))
   (should-error (aw/dired-paste) :type 'user-error)
   (dired two)
   (aw/dired-paste)
   (should (equal (aw-test/names one) '("a.txt" "b.txt")))
   (should (equal (aw-test/names two) '("sub")))
   (should-error (aw/dired-paste) :type 'user-error)))

(ert-deftest aw-dired-keeps-the-target-unless-confirmed ()
  (aw-test/with-folders
   (write-region "mine" nil (expand-file-name "a.txt" two) nil 'silent)
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (aw/dired-copy)
   (dired two)
   (cl-letf (((symbol-function 'dired-query) #'ignore)) (aw/dired-paste))
   (should (equal "mine" (with-temp-buffer
                           (insert-file-contents (expand-file-name "a.txt" two))
                           (buffer-string))))))

(ert-deftest aw-dired-selects-and-renames ()
  (aw-test/with-folders
   (dired one)
   (dired-goto-file (expand-file-name "a.txt" one))
   (aw/dired-select 1)
   (should (equal (dired-get-marked-files t) '("a.txt")))
   (dired-goto-file (expand-file-name "a.txt" one))
   (aw/dired-select 1)
   (dired-goto-file (expand-file-name "a.txt" one))
   (cl-letf (((symbol-function 'read-string) (lambda (&rest _) "z.txt")))
     (aw/dired-rename))
   (should (equal (aw-test/names one) '("b.txt" "sub" "z.txt")))))

(ert-deftest aw-dired-copies-see-the-real-size-of-media ()
  (require 'ready-player)
  (aw-test/with-folders
   (let ((file (expand-file-name "clip.mp4" one))
         (file-name-handler-alist (copy-sequence file-name-handler-alist))
         (auto-mode-alist auto-mode-alist))
     (write-region "12345" nil file nil 'silent)
     (ready-player-add-to-auto-mode-alist)
     (should (= 0 (file-attribute-size (file-attributes file))))
     (should (= 5 (file-attribute-size (aw/dired-real-attributes #'file-attributes file))))
     (should-not (aw/dired-real-attributes
                  #'file-attributes (expand-file-name "new.mp4" two))))))

(provide 'aw-dired-test)
;;; aw-dired-test.el ends here
