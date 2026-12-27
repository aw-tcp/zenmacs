;;; media.el -*- lexical-binding: t; -*-
;; Generated from media.org -- do not edit.

(use-package ready-player
  :ensure t
  :demand t
  :init
  (defun zen/dired-real-attributes (function &rest args)
    "Call FUNCTION with ARGS, seeing media files as they are.
Ready Player reports them as empty and refuses new ones, so big videos
would be copied here instead of in the background."
    (let ((file-name-handler-alist
           (seq-remove (lambda (handler)
                         (eq (cdr handler) 'ready-player-file-name-handler))
                       file-name-handler-alist)))
      (apply function args)))
  ;; Outside the advice of dired-async, which looks at the sizes.
  (advice-add 'dired-create-files :around #'zen/dired-real-attributes '((depth . -100)))
  :config
  ;; It refuses to look at a file that does not exist yet, and so nothing could be moved to
  ;; the trash, renamed or downloaded: all of them look at the new name first.
  (define-advice ready-player-file-name-handler (:around (handler operation &rest args) zen-new-file)
    "Say that a new media file does not exist, instead of signaling an error."
    (unless (and (eq operation 'file-attributes)
                 (not (file-remote-p (car args)))
                 (not (let ((file-name-handler-alist nil)) (file-attributes (car args)))))
      (apply handler operation args)))
  ;; It loads the collection from a process, where an error is only noise.
  (define-advice ready-player-load-dired-buffer (:around (load &rest args) zen-empty)
    "Say in words that a folder has nothing to play."
    (condition-case err
        (apply load args)
      (error (message "Nothing to play in %s: %s"
                      (abbreviate-file-name ready-player-my-media-collection-location)
                      (error-message-string err)))))
  (require 'xdg)
  (setopt ready-player-my-media-collection-location
          (or (xdg-user-dir "MUSIC") (expand-file-name "~/Music")))
  (make-directory ready-player-my-media-collection-location t)
  (ready-player-mode 1)
  ;; Opening a file plays it: neither a preview nor a restored session should.
  (with-eval-after-load 'consult
    (add-to-list 'consult-preview-excluded-files
                 (concat "\\." (regexp-opt (ready-player-supported-media) t) "\\'")))
  (with-eval-after-load 'easysession
    (add-to-list 'easysession-exclude-modes 'ready-player-major-mode)))

(define-keymap :keymap zen/open-map
  "p" #'ready-player-view-player)
