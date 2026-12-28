;;; reading.el -*- lexical-binding: t; -*-
;; Generated from reading.org -- do not edit.

(defun zen/pdf-server ()
  "Find the PDF helper on PATH or in the local build directory."
  (or (executable-find "epdfinfo")
      (let ((local (expand-file-name "var/pdf-tools/epdfinfo" user-emacs-directory)))
        (and (file-executable-p local) local))))

(use-package pdf-tools
  :ensure t
  :demand t
  :config
  (when-let* ((server (zen/pdf-server)))
    (setq pdf-info-epdfinfo-program server)
    (pdf-tools-install-noverify)))
(use-package nov :ensure t :mode ("\\.epub\\'" . nov-mode))
(use-package elfeed :ensure t :commands (elfeed elfeed-add-feed)
  :custom (elfeed-db-directory (locate-user-emacs-file "var/elfeed/")))
(use-package devdocs :ensure t :commands (devdocs-install devdocs-lookup))
(use-package pomm :ensure t :commands pomm-start
  :custom (pomm-state-file-location (locate-user-emacs-file "var/pomm")))

(define-keymap :keymap zen/open-map
  "e" #'elfeed
  "d" #'devdocs-lookup
  "P" #'pomm-start)
