;;; zen-tools.el --- Focus, files and debugging -*- lexical-binding: t; -*-

(require 'hl-line)
(require 'subr-x)
(declare-function olivetti-mode "olivetti" (&optional arg))
(defvar zen/debug-map)

(defvar-local zen/zen--state nil "What Zen mode hid, to bring it back.")
(defvar-local zen/zen--stop-olivetti nil "Function that undoes the centering of Zen mode.")

(defun zen/zen--center ()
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

(define-minor-mode zen/zen-mode
  "Center the text and hide the bars, line numbers and line highlight."
  :lighter nil
  (cond
   ((and zen/zen-mode (not zen/zen--state))
    (condition-case err
        (setq zen/zen--stop-olivetti (zen/zen--center))
      (error (setq zen/zen-mode nil) (signal (car err) (cdr err))))
    (setq zen/zen--state
          (buffer-local-set-state
           mode-line-format nil header-line-format nil tab-line-format nil
           display-line-numbers nil hl-line-mode nil global-hl-line-mode nil))
    (hl-line-unhighlight)
    (global-hl-line-unhighlight))
   ((and (not zen/zen-mode) zen/zen--state)
    (when zen/zen--stop-olivetti (funcall zen/zen--stop-olivetti))
    (buffer-local-restore-state zen/zen--state)
    (kill-local-variable 'zen/zen--state)
    (kill-local-variable 'zen/zen--stop-olivetti))))

;;; Dired

(defvar dired-mode-map)
(defvar dired-movement-style)
(defvar dired-create-empty-file-in-current-directory)
(declare-function dired-get-filename "dired" (&optional localp no-error-if-not-filep))
(declare-function dired-prev-marked-file "dired")
(declare-function dired-next-marked-file "dired")
(declare-function dired-create-empty-file "dired-aux")
(declare-function dired-do-kill-lines "dired-aux")

;; The keys of Dired stay as Emacs has them, but for three good ones that were wasted.
(defvar zen/dired-moved
  '(("h" dired-up-directory "C-h m")      ; It was `describe-mode'.
    ("l" dired-find-file "M-l")           ; It was `dired-do-redisplay'.
    ("e" wdired-change-to-wdired-mode "RET") ; It opened, as RET and f do.
    ("?" zen/dired-help "C-h m")) ; It listed a few keys in one line.
  "Keys of Dired with a better use, as (KEY COMMAND WHERE).
WHERE is the key that does what KEY did.")

;; These were free, or did nothing in a folder; a test compares them with the original map.
(defvar zen/dired-layer
  '(("M-l" . dired-do-redisplay)
    ("TAB" . zen/dired-preview)
    ("," . zen/dired-toggle-hidden)
    ("/" . consult-line)
    ("[" . dired-prev-marked-file)
    ("]" . dired-next-marked-file)
    ("M-w" . zen/dired-copy)
    ("C-w" . zen/dired-cut)
    ("C-y" . zen/dired-paste)
    ("C-c +" . dired-create-empty-file))
  "Keys that Zenmacs adds to Dired, as (KEY . COMMAND).")

(with-eval-after-load 'dired
  (setq dired-movement-style 'cycle-files
        dired-create-empty-file-in-current-directory t)
  (pcase-dolist (`(,key . ,command) zen/dired-layer)
    (keymap-set dired-mode-map key command))
  (pcase-dolist (`(,key ,command ,_) zen/dired-moved)
    (keymap-set dired-mode-map key command))
  (add-hook 'dired-mode-hook #'zen/dired-apply-hidden))

(defvar dired-recursive-copies)
(declare-function dired-unmark-all-marks "dired")
(declare-function dired-get-marked-files "dired")
(declare-function dired-current-directory "dired" (&optional localp))
(declare-function dired-create-files "dired-aux")
(declare-function dired-copy-file "dired-aux")
(declare-function dired-rename-file "dired-aux")

(defvar zen/dired-held nil "Files waiting to be pasted, as (OPERATION . FILES).")

(defvar zen/dired-help-rows
  '(("Go" ("j k" nil "move") ("h" dired-up-directory "up") ("l" dired-find-file "open")
     ("o" dired-find-file-other-window "beside") ("M-j" nil "to a file")
     ("/" consult-line "search") ("q" quit-window "leave"))
    ("Mark" ("m" dired-mark "mark") ("u" dired-unmark "unmark") ("U" dired-unmark-all-marks "none")
     ("t" dired-toggle-marks "the others") ("[" dired-prev-marked-file "previous")
     ("]" dired-next-marked-file "next"))
    ("Act" ("C" dired-do-copy "copy") ("R" dired-do-rename "rename, move")
     ("D" dired-do-delete "trash") ("Z" dired-do-compress "compress")
     ("+" dired-create-directory "new folder") ("C-c +" dired-create-empty-file "new file"))
    ("Carry" ("M-w" zen/dired-copy "copy") ("C-w" zen/dired-cut "cut")
     ("C-y" zen/dired-paste "paste here"))
    ("Later" ("d" dired-flag-file-deletion "flag") ("x" dired-do-flagged-delete "trash the flagged"))
    ("Edit" ("e" wdired-change-to-wdired-mode "names as text")
     ("w" dired-copy-filename-as-kill "copy the name"))
    ("See" ("TAB" zen/dired-preview "preview") ("," zen/dired-toggle-hidden "hidden files")
     ("(" dired-hide-details-mode "details") ("s" dired-sort-toggle-or-edit "by date")
     ("g" revert-buffer "again")))
  "What `zen/dired-help' shows, as (TITLE (KEY COMMAND LABEL)...).
The keys without a command are the ones of Meow.")

(defun zen/dired-help ()
  "Show the keys of Dired by what they are for."
  (interactive)
  (let ((message-log-max nil))
    (message "%s"
             (mapconcat
              (lambda (row)
                (concat (propertize (format "%-6s" (car row)) 'face 'shadow)
                        (mapconcat (lambda (entry)
                                     (concat (propertize (car entry) 'face 'help-key-binding)
                                             " " (nth 2 entry)))
                                   (cdr row) "   ")))
              zen/dired-help-rows "\n"))))

(defvar dired-omit-files)
(defvar dired-omit-extensions)
(defvar dired-omit-verbose)
(autoload 'dired-omit-mode "dired-x" nil t)

(defvar zen/dired-hide-hidden nil
  "Whether Dired hides the files whose name starts with a dot.")

(defun zen/dired-apply-hidden ()
  "Follow `zen/dired-hide-hidden' in this Dired buffer."
  (when (or zen/dired-hide-hidden (bound-and-true-p dired-omit-mode))
    ;; Only the hidden files: by default it also takes the compiled ones.
    (setq-local dired-omit-files "\\`[.]" dired-omit-extensions nil dired-omit-verbose nil)
    (dired-omit-mode (if zen/dired-hide-hidden 1 -1))))

(defun zen/dired-toggle-hidden ()
  "Hide or show the files whose name starts with a dot, in every folder."
  (interactive)
  (setq zen/dired-hide-hidden (not zen/dired-hide-hidden))
  (dolist (buffer (buffer-list))
    (with-current-buffer buffer
      (when (and (derived-mode-p 'dired-mode)
                 ;; A folder deleted meanwhile cannot be read again.
                 (or (file-remote-p default-directory) (file-directory-p default-directory)))
        (zen/dired-apply-hidden))))
  (message (if zen/dired-hide-hidden "Hidden files: not shown" "Hidden files: shown")))

(defun zen/repository (file)
  "Return the root of the repository that holds FILE, which may not exist, or nil."
  (when-let* ((folder (locate-dominating-file (file-name-directory (expand-file-name file))
                                              #'file-directory-p))
              (backend (ignore-errors (vc-responsible-backend folder)))
              (root (ignore-errors (vc-call-backend backend 'root folder))))
    (file-truename root)))

(defvar dired-vc-rename-file)
(define-advice dired-rename-file (:around (rename file newname &rest args) zen-same-repository)
  "Rename in Git only inside one repository.
Git refuses to move a file to another one, and the file stayed where it was."
  (let ((dired-vc-rename-file
         (and dired-vc-rename-file
              (not (file-remote-p file))
              (equal (zen/repository file) (zen/repository newname)))))
    (apply rename file newname args)))

(defun zen/dired--hold (operation)
  "Hold the marked files, or the one at point, for OPERATION."
  (let ((files (or (dired-get-marked-files) (user-error "Put the cursor on a file"))))
    (setq zen/dired-held (cons operation files))
    (dired-unmark-all-marks)
    (message "%s: %s · C-y pastes in any folder"
             (if (eq operation 'move) "Cut" "Copied")
             (if (cdr files) (format "%d files" (length files))
               (file-name-nondirectory (car files))))))

(defun zen/dired-copy ()
  "Copy the marked files, to be pasted in another folder.
With a region, copy its text as everywhere."
  (interactive)
  (if (use-region-p)
      (kill-ring-save (region-beginning) (region-end) t)
    (zen/dired--hold 'copy)))

(defun zen/dired-cut ()
  "Cut the marked files.  They stay in place until pasted.
With a region, take its text as everywhere."
  (interactive)
  (if (use-region-p)
      (kill-region (region-beginning) (region-end) t)
    (zen/dired--hold 'move)))

(defun zen/dired--free-name (file)
  "Return a name beside FILE that nobody uses."
  (let* ((folder (file-directory-p file))
         (base (if folder file (file-name-sans-extension file)))
         (extension (if folder "" (or (file-name-extension file t) "")))
         (n 2) name)
    (while (file-exists-p (setq name (format "%s (%d)%s" base n extension)))
      (setq n (1+ n)))
    name))

(defun zen/dired-paste ()
  "Copy or move the files held by `zen/dired-copy' or `zen/dired-cut' here.
Files pasted into their own folder get a new name; others ask before
overwriting."
  (interactive)
  (require 'dired-aux)
  (let* ((dired-recursive-copies 'always)
         (move (eq (car zen/dired-held) 'move))
         (target (dired-current-directory))
         (here (lambda (file) (file-equal-p (file-name-directory file) target)))
         (files (seq-filter #'file-exists-p (cdr zen/dired-held))))
    (unless files (user-error "Nothing to paste: M-w copies and C-w cuts"))
    (dolist (file files)
      (when (and (file-directory-p file) (not (file-symlink-p file))
                 (file-in-directory-p target file))
        (user-error "Cannot paste %s inside itself" (file-name-nondirectory file)))
      (when (and move (funcall here file))
        (user-error "%s is already here" (file-name-nondirectory file))))
    (when move (setq zen/dired-held nil))
    (dired-create-files
     (if move #'dired-rename-file #'dired-copy-file)
     (if move "Move" "Copy")
     files
     (lambda (file)
       (if (funcall here file)
           (zen/dired--free-name file)
         (expand-file-name (file-name-nondirectory file) target))))))

(defvar-local zen/dired--preview nil "Pair (FILE . BUFFER) of the current preview.")

(defun zen/dired--close-preview ()
  "Close the preview of this Dired buffer."
  (when (buffer-live-p (cdr zen/dired--preview))
    (kill-buffer (cdr zen/dired--preview)))
  (setq zen/dired--preview nil))

(defun zen/dired--preview-text (file)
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

(defun zen/dired--preview-image (file)
  "Return the image in FILE, made to fit the preview, or nil if it is not one."
  (when (and (display-graphic-p) (not (file-remote-p file)) (file-readable-p file))
    ;; Not visiting it, so a private image leaves no copy.
    (when-let* ((type (image-supported-file-p file)))
      (create-image file type nil
                    :max-width (round (* 0.4 (frame-pixel-width)))
                    :max-height (round (* 0.8 (frame-pixel-height)))))))

(defun zen/dired-preview ()
  "Show the image or the start of the text at point in Dired.
Repeat to close it."
  (interactive)
  (unless (derived-mode-p 'dired-mode)
    (user-error "The preview works in Dired"))
  (when (file-remote-p default-directory)
    (user-error "Only local folders have previews"))
  (let* ((file (or (dired-get-filename nil t) (user-error "Choose a file")))
         (close (and (equal file (car zen/dired--preview))
                     (buffer-live-p (cdr zen/dired--preview))
                     (get-buffer-window (cdr zen/dired--preview)))))
    (zen/dired--close-preview)
    (unless close
      (let* ((image (zen/dired--preview-image file))
             (text (if image (propertize " " 'display image) (zen/dired--preview-text file)))
             (buffer (generate-new-buffer (format "*Preview: %s*" (file-name-nondirectory file)))))
        (with-current-buffer buffer
          (buffer-disable-undo)
          (insert text)
          (goto-char (point-min))
          (set-buffer-modified-p nil)
          (setq-local buffer-read-only t truncate-lines t))
        (setq zen/dired--preview (cons file buffer))
        (add-hook 'kill-buffer-hook #'zen/dired--close-preview nil t)
        (add-hook 'quit-window-hook #'zen/dired--close-preview nil t)
        (unless (display-buffer buffer '((display-buffer-in-side-window)
                                         (side . right) (slot . 3) (window-width . 0.42)))
          (zen/dired--close-preview)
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

(defun zen/debug-menu ()
  "Show the debugger keys and wait for one.  C-g cancels."
  (interactive)
  (when (bound-and-true-p which-key-mode)
    (which-key-show-keymap 'zen/debug-map t))
  (set-transient-map zen/debug-map nil nil "Debugger · %k · C-g cancels"))

(defvar which-key-show-prefix)
(defvar which-key-prefix-prefix)
(defvar which-key-replacement-alist)

(with-eval-after-load 'which-key
  ;; ASCII only: Iosevka draws ▸ and … two columns wide while Emacs counts one,
  ;; which pushes the next columns out of line.
  (setq which-key-show-prefix 'top
        which-key-prefix-prefix "+"
        which-key-ellipsis "...")
  (set-face-attribute 'which-key-key-face nil :weight 'bold)
  (advice-add 'which-key--show-buffer-side-window :after #'zen/which-key-fit))

(defvar which-key--buffer)

(defun zen/which-key-fit (&rest _)
  "Fit the window of Which-Key to its keys.
It only does so for a new window: going from a long menu to a short one, as
from SPC to SPC o, left the difference empty."
  (when-let* ((window (get-buffer-window which-key--buffer)))
    (let ((window-min-height 1))
      (fit-window-to-buffer window nil 1))))

(defvar zen/which-key--rule nil "Rule that gives Which-Key the titles of the guide.")

(defun zen/which-key-labels (catalog)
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
    (setq which-key-replacement-alist (delq zen/which-key--rule which-key-replacement-alist)
          zen/which-key--rule
          (cons (cons nil (concat "\\`" (regexp-opt (hash-table-keys titles)) "\\'"))
                (lambda (binding) (cons (car binding) (gethash (cdr binding) titles)))))
    (push zen/which-key--rule which-key-replacement-alist)))

(provide 'zen-tools)
;;; zen-tools.el ends here
