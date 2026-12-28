;;; zen-files.el --- Paths and links of the current file -*- lexical-binding: t; -*-

(require 'project)
(require 'seq)
(require 'subr-x)
(declare-function dired-get-filename "dired" (&optional localp no-error-if-not-filep))

(defun zen/files--current ()
  "Return the file of this buffer, the one at point in Dired, or this folder."
  (or (and (derived-mode-p 'dired-mode) (dired-get-filename nil t))
      (buffer-file-name (buffer-base-buffer))
      default-directory))

(defun zen/files--lines ()
  "Return the lines of the selection as (FIRST . LAST), or the one at point twice."
  (if (use-region-p)
      (cons (line-number-at-pos (region-beginning) t)
            ;; A selection of whole lines ends at the start of the next one.
            (line-number-at-pos (max (region-beginning) (1- (region-end))) t))
    (let ((line (line-number-at-pos nil t))) (cons line line))))

(defun zen/files--copy (text)
  "Copy TEXT and show it."
  (kill-new text)
  (message "Copied: %s" text))

(defun zen/copy-path ()
  "Copy the whole path of this file, or of the one at point in Dired."
  (interactive)
  (zen/files--copy (expand-file-name (zen/files--current))))

(defun zen/copy-place ()
  "Copy the path inside the project and the lines, such as src/main.c:12-20.
Compilers write places like this, and coding agents understand them."
  (interactive)
  (let* ((file (expand-file-name (zen/files--current)))
         (project (project-current))
         (lines (zen/files--lines)))
    (zen/files--copy
     (concat (if project (file-relative-name file (project-root project))
               (abbreviate-file-name file))
             (cond ((not buffer-file-name) "")
                   ((= (car lines) (cdr lines)) (format ":%d" (car lines)))
                   (t (format ":%d-%d" (car lines) (cdr lines))))))))

(defun zen/delete-file ()
  "Move the file of this buffer to the trash and close the buffer."
  (interactive)
  (let ((file (or (buffer-file-name (buffer-base-buffer))
                  (user-error "This buffer has no file")))
        (buffer (or (buffer-base-buffer) (current-buffer))))
    (unless (file-exists-p file) (user-error "The file is not on the disk"))
    ;; What was not saved goes to the trash with it.
    (with-current-buffer buffer
      (when (and (buffer-modified-p) (verify-visited-file-modtime))
        (let ((before-save-hook nil) (after-save-hook nil)) (save-buffer)))
      (set-buffer-modified-p nil))
    (delete-file file t)
    (kill-buffer buffer)
    (message "In the trash: %s" (abbreviate-file-name file))))

;;; Links

(defvar zen/link-formats
  '(("gitlab" "/-/blob/%s/%s" "#L%d" "-%d")
    ("codeberg\\|gitea\\|forgejo" "/src/commit/%s/%s" "#L%d" "-L%d")
    ("bitbucket" "/src/%s/%s" "#lines-%d" ":%d")
    ("github" "/blob/%s/%s" "#L%d" "-L%d"))
  "How each site writes a link, as (HOST PATH LINE LAST-LINE).
HOST is a regexp.  PATH receives the commit and the file.")

(defun zen/files--git (&rest args)
  "Return the output of Git with ARGS, or nil if it fails."
  (with-temp-buffer
    (when (eq 0 (apply #'process-file "git" nil '(t nil) nil args))
      (string-trim-right (buffer-string) "\n"))))

(defun zen/files--remote-parts (url)
  "Return the host and the repository in the address URL of a remote, or nil."
  (when (or (string-match "\\`[a-z+]+://\\(?:[^/@]*@\\)?\\([^/:]+\\)\\(?::[0-9]+\\)?/\\(.+\\)\\'" url)
            ;; The short form of SSH.
            (string-match "\\`\\(?:[^/@]*@\\)?\\([^/:]+\\):\\(.+\\)\\'" url))
    (let ((host (match-string 1 url)) (path (match-string 2 url)))
      (cons host (string-remove-suffix ".git" (string-trim path "/" "/"))))))

(defun zen/files--link (url commit file first last)
  "Return the link to the lines FIRST to LAST of FILE at COMMIT, in the remote URL."
  (let* ((parts (or (zen/files--remote-parts url)
                    (user-error "The remote is not a site: %s" url)))
         (format (or (cdr (seq-find (lambda (entry) (string-match-p (car entry) (car parts)))
                                    zen/link-formats))
                     (user-error "Unknown site %s; see `zen/link-formats'" (car parts)))))
    (concat "https://" (car parts) "/" (cdr parts)
            (format (nth 0 format) commit
                    (mapconcat #'url-hexify-string (split-string file "/") "/"))
            (format (nth 1 format) first)
            (unless (= first last) (format (nth 2 format) last)))))

(defun zen/copy-link ()
  "Copy a link to these lines in the site of the repository.
It names the commit, so it shows the same text when the branch goes on."
  (interactive)
  (require 'url-util)
  (let* ((path (or (buffer-file-name (buffer-base-buffer))
                   (user-error "This buffer has no file")))
         (default-directory (file-name-directory path))
         (file (or (zen/files--git "ls-files" "--full-name" "--" (file-name-nondirectory path))
                   (user-error "This file is not in a Git repository")))
         (branch (zen/files--git "symbolic-ref" "--short" "--quiet" "HEAD"))
         (remote (or (and branch (zen/files--git "config" (format "branch.%s.remote" branch)))
                     (car (split-string (or (zen/files--git "remote") "") "\n" t))
                     (user-error "This repository has no remote")))
         (url (or (zen/files--git "remote" "get-url" remote)
                  (user-error "No address for the remote %s" remote)))
         ;; The site only knows the commits that were pushed.
         (commit (or (let ((refs (concat "--remotes=" remote)))
                       (if (string-empty-p
                            (or (zen/files--git "rev-list" "-1" "HEAD" "--not" refs) "-"))
                           (zen/files--git "rev-parse" "HEAD")
                         (zen/files--git "merge-base" "HEAD" "@{upstream}")))
                     (user-error "Push this branch first")))
         (lines (zen/files--lines)))
    (when (string-empty-p file) (user-error "Git does not follow this file"))
    (unless (zen/files--git "cat-file" "-e" (concat commit ":" file))
      (user-error "Push this file first"))
    (zen/files--copy (zen/files--link url commit file (car lines) (cdr lines)))
    (unless (and (not (buffer-modified-p))
                 (zen/files--git "diff" "--quiet" commit "--" (file-name-nondirectory path)))
      (message "Copied, but the file changed since the last push: check the lines"))))

(provide 'zen-files)
;;; zen-files.el ends here
