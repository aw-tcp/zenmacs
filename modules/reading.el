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

(defun zen/reading-folder ()
  "Return the folder for the notes about this file."
  (if (and (fboundp 'zen/private-p) (zen/private-p)) default-directory zen/notes-directory))

(use-package org-noter
  :ensure t
  :commands (org-noter org-noter-insert-note)
  :custom
  (org-noter-always-create-frame nil)
  (org-noter-notes-search-path (list zen/notes-directory)))

(defun zen/document-notes ()
  "Open the notes of this PDF or EPUB, in a file with its name."
  (interactive)
  (unless (and buffer-file-name (derived-mode-p 'pdf-view-mode 'doc-view-mode 'nov-mode))
    (user-error "Open a PDF or an EPUB first"))
  (let* ((document buffer-file-name)
         (title (file-name-base document))
         (notes (expand-file-name (concat title ".org") (zen/reading-folder))))
    (unless (file-exists-p notes)
      (write-region (format "* %s\n:PROPERTIES:\n:NOTER_DOCUMENT: %s\n:END:\n"
                            title (abbreviate-file-name document))
                    nil notes nil 'quiet))
    ;; Started from the notes, it asks nothing.
    (with-current-buffer (find-file-noselect notes)
      (goto-char (point-min))
      (unless (search-forward ":NOTER_DOCUMENT:" nil t)
        (user-error "%s exists and is about something else" (abbreviate-file-name notes)))
      (org-noter))))

(defun zen/highlights-file ()
  "Return the file with the highlights of this one."
  (expand-file-name "marginalia.org" (zen/reading-folder)))

(use-package org-remark
  :ensure t
  :commands (org-remark-mark org-remark-open org-remark-delete)
  :custom (org-remark-notes-file-name #'zen/highlights-file)
  :hook ((elpaca-after-init . org-remark-global-tracking-mode)
         (nov-mode . org-remark-nov-mode)
         (eww-mode . org-remark-eww-mode)))

(define-keymap :keymap zen/open-map
  "e" #'elfeed
  "d" #'devdocs-lookup
  "r" #'zen/document-notes
  "h" #'org-remark-mark)
