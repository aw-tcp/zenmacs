;;; zen-workspaces.el --- Explicit project tabs -*- lexical-binding: t; -*-

;; Only visible, local project files in the main window tree are saved.
;; Other windows (including Dired and side windows) and missing files drop
;; out of the layout; the remaining siblings share the available space.
;; Nothing runs at startup or on tab changes.

(require 'cl-lib)
(require 'project)
(require 'tab-bar)

(defvar zen/workspace-directory (locate-user-emacs-file "var/workspaces/")
  "Directory containing one JSON snapshot per canonical project root.")

(defun zen/workspace--root (&optional directory)
  "Use DIRECTORY, the tab's project, or the current buffer's project."
  (let ((dir (or directory
                 (alist-get 'zen-root (assq 'current-tab (tab-bar-tabs))))))
    (when (file-remote-p (or dir default-directory))
      (user-error "Choose a local project"))
    (unless dir
      (when-let* ((project (project-current)))
        (setq dir (project-root project))))
    (unless (and dir (not (file-remote-p dir)) (file-directory-p dir))
      (user-error "No local project found"))
    (file-name-as-directory (file-truename dir))))

(defun zen/workspace--file (root)
  "Return the file with the snapshot of the project in ROOT."
  (expand-file-name (concat (secure-hash 'sha256 root) ".json")
                    zen/workspace-directory))

(defun zen/workspace--tab-number (root)
  "Return the number of the tab of the project in ROOT, or nil."
  ;; Display names can collide, even with unrelated, automatically named tabs.
  (when-let* ((index (cl-position root (tab-bar-tabs)
                                 :key (lambda (tab) (alist-get 'zen-root tab))
                                 :test #'equal)))
    (1+ index)))

(defun zen/workspace--mark-tab (root)
  "Give this tab to the project in ROOT, with a name no other tab has."
  (let* ((tabs (tab-bar-tabs))
         (current (assq 'current-tab tabs))
         (names (cl-loop for tab in tabs unless (eq tab current)
                         collect (alist-get 'name tab)))
         (base (if (equal root "/") root
                 (file-name-nondirectory (directory-file-name root))))
         (name base)
         (n 1))
    (while (member name names)
      (setq name (format "%s<%d>" base (cl-incf n))))
    (setf (alist-get 'zen-root (cdr current)) root)
    (let ((inhibit-message t)) (tab-bar-rename-tab name))))

;; JSON nodes: [size, path, point, selected] or [size, direction, children].
;; Size is the weight in the parent's split, not an absolute requirement.
(defun zen/workspace--snapshot (window root &optional horizontal)
  "Describe WINDOW and the ones inside, with the files under ROOT.
HORIZONTAL says which size counts."
  (let ((size (window-size window horizontal)))
    (if (window-live-p window)
        (let ((file (buffer-file-name (window-buffer window))))
          (when (and file (not (file-remote-p file))
                     (file-in-directory-p file root) (file-regular-p file))
            (vector size (file-truename file) (window-point window)
                    (if (eq window (selected-window)) t :false))))
      (let* ((right (window-combination-p window t))
             (children
              (cl-loop for child = (window-child window) then (window-next-sibling child)
                       while child
                       for node = (zen/workspace--snapshot child root right)
                       when node collect node)))
        (when children
          (vector size (if right "right" "below") (vconcat children)))))))

(defun zen/workspace-save ()
  "Save the current tab's visible project files, points and splits.
Claim an unmarked tab for the current project.  Never save buffer contents."
  (interactive)
  (let* ((root (zen/workspace--root))
         (number (zen/workspace--tab-number root))
         (tree (zen/workspace--snapshot (window-main-window) root)))
    (when (and number (not (alist-get 'zen-root (assq 'current-tab (tab-bar-tabs)))))
      (user-error "This project is open in another tab"))
    (unless tree (user-error "No file of the project is visible"))
    (make-directory zen/workspace-directory t)
    (let* ((file (zen/workspace--file root))
           (temp (make-temp-file file))
           (coding-system-for-write 'no-conversion))
      (unwind-protect
          (progn
            (write-region (json-serialize (vector 1 root tree)) nil temp nil 'silent)
            (rename-file temp file t))
        (when (file-exists-p temp) (delete-file temp))))
    (unless number (zen/workspace--mark-tab root))
    (message "Workspace saved")))

(defun zen/workspace--validate (node root)
  "Validate NODE before visiting any files.  Prune missing files."
  (unless (and (vectorp node) (> (length node) 0)
               (integerp (aref node 0)) (> (aref node 0) 0))
    (user-error "Invalid layout"))
  (pcase node
    (`[,_ ,(and file (pred stringp)) ,(and pos (pred integerp)) ,(or `t `:false)]
     (unless (and (> pos 0) (string-prefix-p root file)
                  (not (file-remote-p file)) (equal file (file-truename file)))
       (user-error "Invalid file in the workspace"))
     (when (and (file-regular-p file) (file-readable-p file)) node))
    (`[,size ,(and side (or "right" "below")) ,(and children (pred vectorp))]
     (when-let* ((live (delq nil (mapcar (lambda (child)
                                          (zen/workspace--validate child root))
                                        children))))
       (vector size side live)))
    (_ (user-error "Invalid layout"))))

(defun zen/workspace--read (root)
  "Return the snapshot saved for the project in ROOT."
  (let ((file (zen/workspace--file root)))
    (unless (file-readable-p file) (user-error "No workspace saved for this project"))
    (with-temp-buffer
      (set-buffer-multibyte nil)
      (insert-file-contents-literally file)
      (pcase (condition-case nil (json-parse-string (buffer-string))
               (json-parse-error nil))
        (`[1 ,(pred (equal root)) ,tree]
         (or (zen/workspace--validate tree root)
             (user-error "None of the saved files is available")))
        (_ (user-error "Invalid workspace"))))))

(defun zen/workspace--display (tree window)
  "Rebuild TREE in WINDOW, returning the window to select, if any."
  (pcase tree
    (`[,_ ,file ,pos ,selected]
     (let* ((enable-local-eval nil)
            (buffer (or (find-buffer-visiting file) (find-file-noselect file))))
       (set-window-buffer window buffer)
       (set-window-point window (with-current-buffer buffer
                                  (max (point-min) (min pos (point-max)))))
       (and (eq selected t) window)))
    (`[,_ ,side ,children]
     (let ((right (equal side "right"))
           (total (cl-loop for child in children sum (aref child 0)))
           selected)
       (while children
         (let* ((child (pop children))
                (weight (aref child 0))
                (size (round (* (window-size window right) weight) total))
                (next (and children (split-window window (max 1 size)
                                                  (if right 'right 'below)))))
           (setq selected (or (zen/workspace--display child window) selected)
                 total (- total weight)
                 window next)))
       selected))))

(defun zen/workspace-restore (&optional directory)
  "Reapply the saved layout for DIRECTORY or the current project.
Only replace the project's own tab; create one if necessary."
  (interactive)
  (let* ((root (zen/workspace--root directory))
         (tree (zen/workspace--read root))
         (number (zen/workspace--tab-number root))
         (tab-bar-new-tab-choice t)
         (ignore-window-parameters t))
    (if number (tab-bar-select-tab number) (tab-bar-new-tab))
    (let ((before (current-window-configuration)) done)
      (unwind-protect
          (progn
            (delete-other-windows)
            (set-window-dedicated-p nil nil)
            (when-let* ((selected (zen/workspace--display tree (selected-window))))
              (select-window selected))
            (unless number (zen/workspace--mark-tab root))
            (setq done t))
        (unless done
          (if number (set-window-configuration before) (tab-bar-close-tab)))))
    (message "Workspace restored")))

(defun zen/workspace-open (directory)
  "Switch to DIRECTORY's live tab, restore its snapshot, or start in Dired."
  (interactive (list (project-prompt-project-dir "Project: ")))
  (let* ((root (zen/workspace--root directory))
         (number (zen/workspace--tab-number root)))
    (cond
     (number (tab-bar-select-tab number))
     ((file-exists-p (zen/workspace--file root)) (zen/workspace-restore root))
     (t (let* ((buffer (dired-noselect root))
               (tab-bar-new-tab-choice (lambda () buffer)))
          (tab-bar-new-tab)
          (zen/workspace--mark-tab root))))))

(provide 'zen-workspaces)
;;; zen-workspaces.el ends here
