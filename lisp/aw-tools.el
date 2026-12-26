;;; aw-tools.el --- Focus, files and debugging -*- lexical-binding: t; -*-

(require 'hl-line)
(require 'subr-x)
(declare-function olivetti-mode "olivetti" (&optional arg))
(defvar aw/debug-map)

(defvar-local aw/zen--state nil)
(defvar-local aw/zen--stop-olivetti nil)

(defun aw/zen--center ()
  "Enable Olivetti if needed and return a function that undoes it."
  (unless (bound-and-true-p olivetti-mode)
    (unless (or (fboundp 'olivetti-mode) (require 'olivetti nil t))
      (user-error "Install Olivetti to use Zen mode"))
    ;; On exit Olivetti also deletes local settings made before it started.
    (let* ((keys '(olivetti-mode olivetti-body-width split-window-preferred-function
                   visual-line-mode))
           (locals (buffer-local-variables))
           (saved (mapcar (lambda (key) (assq key locals)) keys)))
      (olivetti-mode 1)
      (lambda ()
        (olivetti-mode -1)
        (mapc #'kill-local-variable keys)
        (dolist (pair saved)
          (when pair (set (make-local-variable (car pair)) (cdr pair))))))))

(define-minor-mode aw/zen-mode
  "Center the text and hide the bars, line numbers and line highlight."
  :lighter nil
  (cond
   ((and aw/zen-mode (not aw/zen--state))
    (condition-case err
        (setq aw/zen--stop-olivetti (aw/zen--center))
      (error (setq aw/zen-mode nil) (signal (car err) (cdr err))))
    (setq aw/zen--state
          (buffer-local-set-state
           mode-line-format nil header-line-format nil tab-line-format nil
           display-line-numbers nil hl-line-mode nil global-hl-line-mode nil))
    (hl-line-unhighlight)
    (global-hl-line-unhighlight))
   ((and (not aw/zen-mode) aw/zen--state)
    (when aw/zen--stop-olivetti (funcall aw/zen--stop-olivetti))
    (buffer-local-restore-state aw/zen--state)
    (kill-local-variable 'aw/zen--state)
    (kill-local-variable 'aw/zen--stop-olivetti))))

;;; Dired

(defvar dired-mode-map)
(defvar dired-movement-style)
(defvar dired-create-empty-file-in-current-directory)
(declare-function dired-get-filename "dired" (&optional localp no-error-if-not-filep))
(declare-function dired-up-directory "dired")
(declare-function dired-prev-marked-file "dired")
(declare-function dired-next-marked-file "dired")
(declare-function dired-create-empty-file "dired-aux")
(declare-function dired-do-kill-lines "dired-aux")

(with-eval-after-load 'dired
  (setq dired-movement-style 'cycle-files
        dired-create-empty-file-in-current-directory t)
  (keymap-set dired-mode-map "-" #'dired-up-directory)
  (keymap-set dired-mode-map "[" #'dired-prev-marked-file)
  (keymap-set dired-mode-map "]" #'dired-next-marked-file)
  (keymap-set dired-mode-map "C-c +" #'dired-create-empty-file)
  (keymap-set dired-mode-map "C-c C-r" #'wdired-change-to-wdired-mode)
  ;; Meow uses k to move and SPC k is the help group.
  (keymap-set dired-mode-map "C-k" #'dired-do-kill-lines)
  (keymap-set dired-mode-map "TAB" #'aw/dired-preview)
  ;; Each key does to files what it does to text in Meow.  The capitals of Dired
  ;; stay as they were.
  (define-keymap :keymap dired-mode-map
    "h" #'dired-up-directory
    "l" #'dired-find-file
    "f" #'dired-goto-file
    "/" #'consult-line
    "x" #'aw/dired-select
    ";" #'dired-toggle-marks
    "g" #'dired-unmark-all-marks
    "u" #'dired-undo
    "y" #'aw/dired-copy
    "s" #'aw/dired-cut
    "p" #'aw/dired-paste
    "d" #'dired-do-delete
    "c" #'aw/dired-rename
    "i" #'wdired-change-to-wdired-mode
    "a" #'dired-create-empty-file
    "A" #'dired-create-directory
    "r" #'revert-buffer-quick
    "," #'dired-sort-toggle-or-edit
    "?" #'aw/dired-help))

(defvar dired-re-mark)
(defvar dired-recursive-copies)
(declare-function dired-mark "dired" (arg &optional interactive))
(declare-function dired-unmark "dired" (arg &optional interactive))
(declare-function dired-unmark-all-marks "dired")
(declare-function dired-get-marked-files "dired")
(declare-function dired-current-directory "dired" (&optional localp))
(declare-function dired-create-files "dired-aux")
(declare-function dired-copy-file "dired-aux")
(declare-function dired-rename-file "dired-aux")

(defvar aw/dired-held nil "Files waiting to be pasted, as (OPERATION . FILES).")

(defun aw/dired-help ()
  "Show the keys of Dired that follow Meow."
  (interactive)
  (message "%s" "hl up/open · x select · ; invert · g clear · [] marked · y copy · s cut · p paste
d trash · c rename · i edit names · aA new file/folder · u undo marks
f go to file · / search · TAB preview · o other window · r reload · , sort"))

(defun aw/dired-select (arg)
  "Mark the file at point, or unmark it, and move down.  ARG repeats."
  (interactive "p")
  (if (save-excursion (beginning-of-line) (looking-at-p dired-re-mark))
      (dired-unmark arg)
    (dired-mark arg)))

(defun aw/dired--hold (operation)
  "Hold the marked files, or the one at point, for OPERATION."
  (let ((files (dired-get-marked-files)))
    (setq aw/dired-held (cons operation files))
    (dired-unmark-all-marks)
    (message "%s: %s · p pastes in any folder"
             (if (eq operation 'move) "Cut" "Copied")
             (if (cdr files) (format "%d files" (length files))
               (file-name-nondirectory (car files))))))

(defun aw/dired-copy ()
  "Copy the marked files, to be pasted in another folder."
  (interactive)
  (aw/dired--hold 'copy))

(defun aw/dired-cut ()
  "Cut the marked files.  They stay in place until pasted."
  (interactive)
  (aw/dired--hold 'move))

(defun aw/dired--free-name (file)
  "Return a name beside FILE that nobody uses."
  (let* ((folder (file-directory-p file))
         (base (if folder file (file-name-sans-extension file)))
         (extension (if folder "" (or (file-name-extension file t) "")))
         (n 2) name)
    (while (file-exists-p (setq name (format "%s (%d)%s" base n extension)))
      (setq n (1+ n)))
    name))

(defun aw/dired-paste ()
  "Copy or move the files held by `aw/dired-copy' or `aw/dired-cut' here.
Files pasted into their own folder get a new name; others ask before
overwriting."
  (interactive)
  (require 'dired-aux)
  (let* ((dired-recursive-copies 'always)
         (move (eq (car aw/dired-held) 'move))
         (target (dired-current-directory))
         (here (lambda (file) (file-equal-p (file-name-directory file) target)))
         (files (seq-filter #'file-exists-p (cdr aw/dired-held))))
    (unless files (user-error "Nothing to paste: y copies and s cuts"))
    (dolist (file files)
      (when (and (file-directory-p file) (not (file-symlink-p file))
                 (file-in-directory-p target file))
        (user-error "Cannot paste %s inside itself" (file-name-nondirectory file)))
      (when (and move (funcall here file))
        (user-error "%s is already here" (file-name-nondirectory file))))
    (when move (setq aw/dired-held nil))
    (dired-create-files
     (if move #'dired-rename-file #'dired-copy-file)
     (if move "Move" "Copy")
     files
     (lambda (file)
       (if (funcall here file)
           (aw/dired--free-name file)
         (expand-file-name (file-name-nondirectory file) target))))))

(defun aw/dired-rename ()
  "Change the name of each marked file, or of the one at point."
  (interactive)
  (require 'dired-aux)
  (dolist (file (dired-get-marked-files))
    (let* ((old (file-name-nondirectory file))
           (new (read-string (format "Rename %s to: " old) old)))
      (when (string-empty-p new) (user-error "The name is empty"))
      (unless (equal new old)
        (dired-create-files #'dired-rename-file "Rename" (list file)
                            (lambda (_)
                              (expand-file-name new (file-name-directory file))))))))

(defvar-local aw/dired--preview nil "Pair (FILE . BUFFER) of the current preview.")

(defun aw/dired--close-preview ()
  (when (buffer-live-p (cdr aw/dired--preview))
    (kill-buffer (cdr aw/dired--preview)))
  (setq aw/dired--preview nil))

(defun aw/dired--preview-text (file)
  "Read up to 64 KiB of FILE without visiting it or running its modes."
  (when (file-remote-p file)
    (user-error "Only local files can be previewed"))
  (let ((file-name-handler-alist nil))
    (unless (and (file-regular-p file) (file-readable-p file))
      (user-error "Choose a readable text file"))
    (with-temp-buffer
      (insert-file-contents-literally file nil 0 65536)
      (when (search-forward "\0" nil t)
        (user-error "Binary files have no preview"))
      (decode-coding-region (point-min) (point-max) 'utf-8)
      (buffer-string))))

(defun aw/dired-preview ()
  "Show the start of the file at point in Dired.  Repeat to close it."
  (interactive)
  (unless (derived-mode-p 'dired-mode)
    (user-error "The preview works in Dired"))
  (when (file-remote-p default-directory)
    (user-error "Only local folders have previews"))
  (let* ((file (or (dired-get-filename nil t) (user-error "Choose a file")))
         (close (and (equal file (car aw/dired--preview))
                     (buffer-live-p (cdr aw/dired--preview))
                     (get-buffer-window (cdr aw/dired--preview)))))
    (aw/dired--close-preview)
    (unless close
      (let* ((text (aw/dired--preview-text file))
             (buffer (generate-new-buffer (format "*Preview: %s*" (file-name-nondirectory file)))))
        (with-current-buffer buffer
          (buffer-disable-undo)
          (insert text)
          (goto-char (point-min))
          (set-buffer-modified-p nil)
          (setq-local buffer-read-only t truncate-lines t))
        (setq aw/dired--preview (cons file buffer))
        (add-hook 'kill-buffer-hook #'aw/dired--close-preview nil t)
        (add-hook 'quit-window-hook #'aw/dired--close-preview nil t)
        (unless (display-buffer buffer '((display-buffer-in-side-window)
                                         (side . right) (slot . 3) (window-width . 0.42)))
          (aw/dired--close-preview)
          (user-error "No room for the preview"))))))

;;; Debugging

(defvar dape-info-variable-table-aligned)
(defvar dape-info-stack-buffer-addresses)
(defvar dape-breakpoint-margin-string)

(with-eval-after-load 'dape
  (setq dape-info-variable-table-aligned t
        dape-info-stack-buffer-addresses nil
        dape-breakpoint-margin-string "●")
  (set-face-attribute 'dape-breakpoint-face nil :inherit 'error)
  (set-face-attribute 'dape-source-line-face nil :inherit 'highlight :extend t)
  (set-face-attribute 'dape-header-line-active-face nil :weight 'bold))

(defun aw/debug-menu ()
  "Show the debugger keys and wait for one.  C-g cancels."
  (interactive)
  (when (bound-and-true-p which-key-mode)
    (which-key-show-keymap 'aw/debug-map t))
  (set-transient-map aw/debug-map nil nil "Debugger · %k · C-g cancels"))

(defvar which-key-show-prefix)
(defvar which-key-prefix-prefix)
(defvar which-key-replacement-alist)

(with-eval-after-load 'which-key
  ;; ASCII only: Iosevka draws ▸ and … two columns wide while Emacs counts one,
  ;; which pushes the next columns out of line.
  (setq which-key-show-prefix 'top
        which-key-prefix-prefix "+"
        which-key-ellipsis "...")
  (set-face-attribute 'which-key-key-face nil :weight 'bold))

(defvar aw/which-key--rule nil)

(defun aw/which-key-labels (catalog)
  "Show the titles of CATALOG in Which-Key without changing any binding.
Each entry looks like (:command COMMAND :title TITLE)."
  (require 'which-key)
  ;; One rule for the whole catalog, also after reloading.
  (let ((titles (make-hash-table :test #'equal)))
    (dolist (entry catalog)
      (when-let* ((command (plist-get entry :command))
                  ((symbolp command))
                  (title (plist-get entry :title)))
        (puthash (symbol-name command) title titles)))
    (setq which-key-replacement-alist (delq aw/which-key--rule which-key-replacement-alist)
          aw/which-key--rule
          (cons (cons nil (concat "\\`" (regexp-opt (hash-table-keys titles)) "\\'"))
                (lambda (binding) (cons (car binding) (gethash (cdr binding) titles)))))
    (push aw/which-key--rule which-key-replacement-alist)))

(provide 'aw-tools)
;;; aw-tools.el ends here
