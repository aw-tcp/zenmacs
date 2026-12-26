;;; zen-security-test.el --- Engagements and private folders -*- lexical-binding: t; -*-
(require 'ert)
(require 'org)
(require 'saveplace)
(require 'recentf)
(defvar zen/engagements-directory temporary-file-directory)
;; The module only adds hooks and keys, so load all of it.
(load (expand-file-name "modules/security.el" zen-test/root) nil t)

(defmacro zen-test/with-engagement (&rest body)
  "Run BODY in a new engagement called \"Example Client\"."
  `(let* ((parent (file-name-as-directory (make-temp-file "zen-engagements-" t)))
          (zen/engagements-directory parent)
          (zen/private-folders (list parent))
          (root (expand-file-name "example-client/" parent)))
     (unwind-protect
         (save-window-excursion
           (zen/engagement-new "Example Client")
           (let ((default-directory root)) ,@body))
       (dolist (buffer (buffer-list))
         (when-let* ((file (buffer-file-name buffer))
                     ((string-prefix-p parent file)))
           (with-current-buffer buffer (set-buffer-modified-p nil))
           (kill-buffer buffer)))
       (delete-directory parent t))))

(ert-deftest zen-engagement-is-only-mine ()
  (zen-test/with-engagement
   (should (= #o700 (file-modes root)))
   (dolist (file '("scope.org" "notes.org" "findings.org"))
     (should (= #o600 (file-modes (expand-file-name file root)))))
   (should-error (zen/engagement-new "Example Client") :type 'user-error)))

(ert-deftest zen-engagement-report-puts-the-worst-first ()
  (zen-test/with-engagement
   (zen/finding-new "Old banner" "Info")
   (insert "The version is shown.")
   (zen/finding-new "Weak | password" "Critical")
   (zen/finding-new "No lockout" "Medium")
   (zen/engagement-report)
   (let ((text (buffer-string)))
     (should (string-match-p "^#\\+title: Example Client$" text))
     (should (string-match-p "^\\*\\* Authorization$" text))
     (should (string-match-p "The version is shown\\." text))
     (should (string-match-p "^\\*\\*\\* Impact$" text))
     (should (= 3 (how-many "^\\*\\*\\* Recommendation$" (point-min) (point-max))))
     (should-not (string-match-p "PROPERTIES" text))
     (let ((place (lambda (title) (string-match (concat "^\\*\\* " (regexp-quote title)) text))))
       (should (< (funcall place "Weak | password") (funcall place "No lockout")
                  (funcall place "Old banner")))))
   ;; Again, over the previous one.
   (zen/engagement-report)
   (should (= #o600 (file-modes (expand-file-name "report.org" root))))))

(ert-deftest zen-private-files-leave-no-copies ()
  (zen-test/with-engagement
   (let* ((backups (file-name-as-directory (make-temp-file "zen-backups-" t)))
          (backup-directory-alist `(("." . ,backups)))
          (auto-save-file-name-transforms `((".*" ,backups t)))
          (auto-save-default t) (make-backup-files t) (vc-make-backup-files t)
          (save-place-alist nil)
          (find-file-hook '(zen/private-setup)))
     (unwind-protect
         (with-current-buffer (find-file-noselect (expand-file-name "notes.org" root))
           (zen/private-setup)
           (should-not buffer-auto-save-file-name)
           (should-not org-element-cache-persistent)
           (insert "secret") (save-buffer)
           (insert " more") (do-auto-save t) (save-buffer)
           (should-not (directory-files backups nil "[^.]"))
           (should (zen/private-p))
           (should-not (memq (current-buffer) (zen/public-buffers))))
       (delete-directory backups t)))
   (should-not (zen/private-p temporary-file-directory))
   (should-error (zen/refuse-agent) :type 'user-error)
   (with-temp-buffer
     (setq default-directory temporary-file-directory)
     (zen/refuse-agent))))
