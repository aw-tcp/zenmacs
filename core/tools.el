;;; tools.el -*- lexical-binding: t; -*-
;; Generated from tools.org -- do not edit.

(defun zen/getting-started ()
  "Show the quick start without moving point in the configuration."
  (interactive)
  (let ((text (with-temp-buffer
                (insert-file-contents (locate-user-emacs-file "core/tools.org"))
                (goto-char (point-min))
                (re-search-forward "^\\*+ Getting started$")
                (buffer-substring (point) (progn (search-forward "#+begin_src")
                                                 (line-beginning-position))))))
    (with-help-window "*Zenmacs*" (princ text))))

(defun zen/doctor ()
  "Check local tools without starting servers or installing grammars."
  (interactive)
  (with-help-window "*Zenmacs doctor*"
    (princ (format "Emacs %s · %s\n\nExecutables\n" emacs-version (emacs-init-time)))
    (dolist (name (delete-dups (append (mapcar #'cdr (bound-and-true-p zen/eglot-servers))
                                      '("rg" "fd" "direnv" "unzip" "pandoc"))))
      (princ (format "  %-30s %s\n" name (or (executable-find name) "missing"))))
    (princ "\nGrammars\n")
    (dolist (lang '(bash c cpp css go html javascript json lua python qmljs rust tsx typescript yaml))
      (princ (format "  %-14s %s\n" lang (if (treesit-language-available-p lang) "OK" "missing"))))
    (princ "\nLibraries\n")
    (dolist (lib (append '(casual wgrep)
                         (when (memq 'prog zen/modules) '(envrc))
                         (when (memq 'git zen/modules) '(forge))
                         (when (memq 'org zen/modules) '(denote))
                         (when (memq 'reading zen/modules) '(pdf-tools nov elfeed devdocs pomm))))
      (princ (format "  %-14s %s\n" lib (if (locate-library (symbol-name lib)) "OK" "missing"))))
    (when (fboundp 'zen/pdf-server)
      (princ (if (zen/pdf-server) "  epdfinfo       OK\n" "  epdfinfo       missing\n")))))

(use-package casual
  :ensure t
  :bind (:map isearch-mode-map ("C-o" . casual-isearch-tmenu)))
(defun zen/casual ()
  "Open a menu for the current buffer."
  (interactive)
  (call-interactively
   (cond ((derived-mode-p 'dired-mode) #'casual-dired-tmenu)
         ((derived-mode-p 'ibuffer-mode) #'casual-ibuffer-tmenu)
         ((derived-mode-p 'calc-mode) #'casual-calc-tmenu)
         ((derived-mode-p 'org-agenda-mode) #'casual-agenda-tmenu)
         (t #'casual-editkit-main-tmenu))))

(use-package vundo
  :ensure t
  :commands vundo
  :custom
  (vundo-compact-display t)
  :config
  (setq vundo-glyph-alist vundo-unicode-symbols)
  ;; Meow turns j and k into C-n and C-p.
  (define-keymap :keymap vundo-mode-map
    "h" #'vundo-backward
    "l" #'vundo-forward
    "C-n" #'vundo-next
    "C-p" #'vundo-previous))

;; The defaults forget old changes too soon to be worth keeping on disk.
(setq undo-limit (* 8 1024 1024)
      undo-strong-limit (* 12 1024 1024)
      undo-outer-limit (* 96 1024 1024))

(use-package undo-fu-session
  :ensure t
  :demand t
  :custom
  (undo-fu-session-directory (locate-user-emacs-file "var/undo/"))
  (undo-fu-session-file-limit 500)
  (undo-fu-session-incompatible-files
   '("/COMMIT_EDITMSG\\'" "/git-rebase-todo\\'" "/\\.authinfo"))
  :config
  (with-file-modes #o700 ; It holds deleted text.
    (make-directory undo-fu-session-directory t))
  (undo-fu-session-global-mode 1))

(use-package helpful
  :ensure t
  :bind (("C-h f" . helpful-callable)
         ("C-h v" . helpful-variable)
         ("C-h k" . helpful-key)
         ("C-h o" . helpful-symbol)))
