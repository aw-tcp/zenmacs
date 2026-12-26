;;; security.el -*- lexical-binding: t; -*-
;; Generated from security.org -- do not edit.

(defvar zen/private-folders (list zen/engagements-directory)
  "Folders whose files leave no copies elsewhere, each ending in a slash.")

(defun zen/private-p (&optional file)
  "Return non-nil if FILE, or the current buffer, is in a private folder."
  (when-let* ((file (or file buffer-file-name default-directory))
              ((not (file-remote-p file)))
              (true (file-truename file)))
    (seq-some (lambda (folder)
                (string-prefix-p (file-name-as-directory (file-truename folder))
                                 (file-name-as-directory true)))
              zen/private-folders)))

(defun zen/private-setup ()
  "Keep the contents of a private file out of the state of Emacs."
  (when (and buffer-file-name (zen/private-p buffer-file-name))
    (setq-local backup-inhibited t)
    (auto-save-mode -1)))
;; Early, before the undo history is read.
(add-hook 'find-file-hook #'zen/private-setup -90)

;; Org writes the outline of each file to ~/.cache.  Its own option is read outside
;; the buffer when it writes, so a local value does nothing: never register the file.
(with-eval-after-load 'org-persist
  (define-advice org-persist-register (:before-until (_container &optional associated &rest _)
                                                     private)
    "Do not cache private files."
    (when-let* ((file (cond ((bufferp associated) (buffer-file-name (or (buffer-base-buffer associated)
                                                                        associated)))
                            ((stringp associated) associated)
                            ((plist-get associated :file)))))
      (zen/private-p file))))

(add-to-list 'recentf-exclude #'zen/private-p)
(with-eval-after-load 'undo-fu-session
  (add-to-list 'undo-fu-session-incompatible-files #'zen/private-p))

(define-advice save-place-to-alist (:before-until (&rest _) private)
  "Do not remember the place in private files."
  (and buffer-file-name (zen/private-p buffer-file-name)))

(with-eval-after-load 'project
  (define-advice project-remember-project (:before-until (project &rest _) private)
    "Do not list private folders among the projects; SPC S o does."
    (zen/private-p (project-root project))))

(defun zen/public-buffers (&rest args)
  "Return the buffers outside private folders, for the session.
ARGS are the ones of `buffer-list'."
  (seq-remove (lambda (buffer) (with-current-buffer buffer (zen/private-p)))
              (apply #'buffer-list args)))
(with-eval-after-load 'easysession
  (setq easysession-buffer-list-function #'zen/public-buffers))

(defun zen/refuse-agent (&rest _)
  "Signal an error in a private folder, before an agent starts there."
  (when (zen/private-p)
    (user-error "No agent here: %s is private"
                (abbreviate-file-name (or buffer-file-name default-directory)))))
(with-eval-after-load 'agent-shell
  (advice-add 'agent-shell--dwim :before #'zen/refuse-agent)
  (advice-add 'agent-shell--start :before #'zen/refuse-agent))

(defconst zen/severities '("Critical" "High" "Medium" "Low" "Info")
  "Severities of a finding, the worst first.")

(defconst zen/engagement-files
  '(("scope.org" . "#+title: %s

* Authorization
- Client ::
- Authorized by ::
- Document ::
- From ::
- To ::
- Emergency contact ::

* In scope
| Target | Notes |
|--------+-------|
|        |       |

* Out of scope

* Rules
")
    ("notes.org" . "#+title: %s: notes\n\n")
    ("findings.org" . "#+title: %s: findings\n\n"))
  "Files of a new engagement, as (NAME . TEXT); %s is its name.")

(defun zen/engagement-root ()
  "Return the folder of the current engagement, or of one chosen now."
  (or (locate-dominating-file default-directory "findings.org")
      (let ((names (and (file-directory-p zen/engagements-directory)
                        (seq-filter
                         (lambda (name)
                           (file-exists-p (expand-file-name (concat name "/findings.org")
                                                            zen/engagements-directory)))
                         (directory-files zen/engagements-directory nil "\\`[^.]")))))
        (unless names (user-error "No engagements yet; create one with SPC S n"))
        (file-name-as-directory
         (expand-file-name (completing-read "Engagement: " names nil t)
                           zen/engagements-directory)))))

(defun zen/engagement-new (name)
  "Create the folder of an engagement called NAME and open its scope."
  (interactive "sName of the engagement: ")
  (let* ((slug (string-trim (replace-regexp-in-string "[^[:alnum:]]+" "-" (downcase name))
                            "-" "-"))
         (folder (file-name-as-directory (expand-file-name slug zen/engagements-directory))))
    (when (string-empty-p slug) (user-error "Give it a name"))
    (when (file-exists-p folder) (user-error "It already exists: %s" folder))
    (with-file-modes #o700
      (make-directory (expand-file-name "evidence" folder) t))
    (with-file-modes #o600
      (pcase-dolist (`(,file . ,text) zen/engagement-files)
        (write-region (string-replace "%s" name text) nil
                      (expand-file-name file folder) nil 'quiet))
      ;; Makes it a project without Git.
      (write-region "" nil (expand-file-name ".project" folder) nil 'quiet))
    (find-file (expand-file-name "scope.org" folder))))

(defun zen/engagement-open ()
  "Open the notes of an engagement."
  (interactive)
  (find-file (expand-file-name "notes.org" (zen/engagement-root))))

(defun zen/engagement-scope ()
  "Open the scope of an engagement."
  (interactive)
  (find-file (expand-file-name "scope.org" (zen/engagement-root))))

(defun zen/engagement-note ()
  "Add an entry with the current time to the notes of an engagement."
  (interactive)
  (zen/engagement-open)
  (goto-char (point-max))
  (unless (bolp) (insert "\n"))
  (insert (format-time-string "* [%Y-%m-%d %a %H:%M] "))
  (meow-insert))

(defun zen/finding-new (title severity)
  "Add a finding called TITLE, of SEVERITY, to an engagement."
  (interactive (list (read-string "Finding: ")
                     (completing-read "Severity: " zen/severities nil t)))
  (find-file (expand-file-name "findings.org" (zen/engagement-root)))
  (goto-char (point-max))
  (unless (bolp) (insert "\n"))
  (insert (format "* %s\n:PROPERTIES:\n:SEVERITY: %s\n:TARGET:\n:FOUND:    %s\n:END:\n"
                  title severity (format-time-string "[%Y-%m-%d %a]")))
  (insert "** Summary\n")
  (save-excursion (insert "\n** Impact\n\n** Evidence\n\n** Recommendation\n")))

(defun zen/findings (file)
  "Return the findings in FILE as plists, the worst first."
  (with-temp-buffer
    (insert-file-contents file)
    (delay-mode-hooks (org-mode))
    (let (findings)
      (org-map-entries
       (lambda ()
         (let ((severity (or (org-entry-get nil "SEVERITY") "Info"))
               (target (or (org-entry-get nil "TARGET") ""))
               (title (org-get-heading t t t t)))
           (push (list :title title :severity severity :target target
                       ;; The end first: the body may start at a heading below.
                       :body (let ((end (save-excursion (org-end-of-subtree t t) (point))))
                               (save-excursion
                                 (org-end-of-meta-data t)
                                 (string-trim (buffer-substring-no-properties
                                               (min (point) end) end)))))
                 findings)))
       "LEVEL=1")
      ;; `sort' keeps the order of the file among equals.
      (sort (nreverse findings)
            :key (lambda (finding)
                   (or (seq-position zen/severities (plist-get finding :severity)) 99))))))

(defun zen/engagement-report ()
  "Write the report of an engagement from its scope and findings."
  (interactive)
  (require 'org)
  (let* ((root (zen/engagement-root))
         (path (lambda (name) (expand-file-name name root)))
         (report (funcall path "report.org")))
    (dolist (name '("scope.org" "findings.org"))
      (when-let* ((buffer (find-buffer-visiting (funcall path name))))
        (with-current-buffer buffer (when (buffer-modified-p) (save-buffer)))))
    (when-let* ((buffer (find-buffer-visiting report))
                ((buffer-modified-p buffer)))
      (user-error "Save or discard the changes to report.org first"))
    (let ((findings (zen/findings (funcall path "findings.org")))
          (scope (with-temp-buffer
                   (insert-file-contents (funcall path "scope.org"))
                   (buffer-string))))
      (with-file-modes #o600
        (with-temp-file report
          ;; The title comes from the scope; its headings go one level down.
          (let ((title (if (string-match "^#\\+title: *\\(.*\\)$" scope)
                           (match-string 1 scope)
                         "Report")))
            (insert (format "#+title: %s\n#+date: %s\n#+options: toc:2 num:t\n\n"
                            title (format-time-string "%Y-%m-%d"))))
          (insert "* Summary\n")
          (if (null findings)
              (insert "No findings.\n")
            (insert "| # | Finding | Severity | Target |\n|-+-+-+-|\n")
            (seq-do-indexed
             (lambda (finding index)
               (insert (format "| %d | %s | %s | %s |\n" (1+ index)
                               (string-replace "|" "\\vert{}" (plist-get finding :title))
                               (plist-get finding :severity) (plist-get finding :target))))
             findings))
          (insert "\n* Scope\n"
                  (replace-regexp-in-string
                   "^\\*" "**"
                   (string-trim (replace-regexp-in-string "^#\\+title:.*\n" "" scope)))
                  "\n\n* Findings\n")
          (dolist (finding findings)
            (insert (format "** %s\n- Severity :: %s\n- Target :: %s\n\n%s\n\n"
                            (plist-get finding :title) (plist-get finding :severity)
                            (plist-get finding :target)
                            (replace-regexp-in-string "^\\*" "**"
                                                      (plist-get finding :body)))))
          (delay-mode-hooks (org-mode))
          (org-table-map-tables #'org-table-align t))))
    (pop-to-buffer-same-window (find-file-noselect report t)) ; It just changed: no question.
    (revert-buffer t t t)
    (message "Report written")))

(defvar-keymap zen/security-map
  :doc "Security engagements."
  "n" #'zen/engagement-new
  "o" #'zen/engagement-open
  "s" #'zen/engagement-scope
  "a" #'zen/engagement-note
  "f" #'zen/finding-new
  "r" #'zen/engagement-report)
(zen/leader-group "S" "security" zen/security-map)
