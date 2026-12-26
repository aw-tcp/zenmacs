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
  :bind (:map ready-player-major-mode-map
              ("t" . ready-player-toggle-play-stop)
              ("B" . ready-player-search-bookmarks))
  :config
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
