;;; tools.el -*- lexical-binding: t; -*-
;; Generated from tools.org -- do not edit.

(defconst zen/version "0.2.0" "Version of Zenmacs.")

(defun zen/doctor-programs ()
  "Return the programs that Zenmacs uses, as (NAME . PURPOSE)."
  (append
   '(("git" . "packages and updates") ("cc" . "building the spelling module")
     ("rg" . "search in files") ("fd" . "search for files"))
   (when (memq 'prog zen/modules)
     (append '(("direnv" . "tools of each project")
               ("ruff" . "checking and formatting Python")
               ("shellcheck" . "checking shell scripts")
               ("shfmt" . "formatting shell scripts")
               ("clang-format" . "formatting C and C++")
               ("prettier" . "formatting the languages of the web")
               ("gdb" . "debugging C and C++")
               ("dlv" . "debugging Go")
               ("lldb-dap" . "debugging Rust, and C and C++ too"))
             ;; One line for each server, with every language that it knows.
             (let (servers)
               (pcase-dolist (`(,name . ,properties) (bound-and-true-p zen/languages))
                 (when-let* ((server (plist-get properties :server))
                             (program (if (consp server) (car server) server)))
                   (push (symbol-name name) (alist-get program servers nil nil #'equal))))
               (mapcar (lambda (entry)
                         (cons (car entry) (concat "language server: "
                                                   (string-join (reverse (cdr entry)) ", "))))
                       (nreverse servers)))))
   (when (memq 'org zen/modules) '(("pandoc" . "export to DOCX")))
   (when (memq 'reading zen/modules) '(("unzip" . "EPUB files")))
   (when (memq 'mail zen/modules) '(("mu" . "mail") ("secret-tool" . "password of the mail")))
   (when (memq 'bitwarden zen/modules)
     `((,zen/bitwarden-program . "passwords") ("wl-copy" . "copying passwords on Wayland")))))

(defun zen/doctor-line (name found purpose)
  "Print a line about NAME, if it was FOUND and its PURPOSE."
  (princ (format "  %s %-28s %s\n" (if found "ok     " "MISSING") name purpose)))

(defun zen/doctor ()
  "Check local tools without starting servers or installing grammars."
  (interactive)
  (with-help-window "*Zenmacs doctor*"
    (princ (format "Zenmacs %s · Emacs %s · %s\n" zen/version emacs-version (emacs-init-time)))
    (princ "\nEverything is optional but Git: a missing line only turns off its purpose.\n")
    (princ "\nEmacs\n")
    (zen/doctor-line "tree-sitter" (treesit-available-p) "syntax colors and structure")
    (zen/doctor-line "SQLite" (sqlite-available-p) "issues and pull requests in Forge")
    (zen/doctor-line "native compilation" (native-comp-available-p) "speed")
    (princ "\nPrograms\n")
    (pcase-dolist (`(,name . ,purpose) (zen/doctor-programs))
      (zen/doctor-line name (executable-find name) purpose))
    (when (bound-and-true-p zen/debugpy-python)
      (zen/doctor-line "debugpy" (file-executable-p zen/debugpy-python)
                       "debugging Python; modules/prog.org says how to install it"))
    (when (fboundp 'zen/pdf-server)
      (zen/doctor-line "epdfinfo" (zen/pdf-server) "PDF files; M-x pdf-tools-install builds it"))
    (princ "\nFonts\n")
    (if (not (display-graphic-p))
        (princ "  Open a graphical window to check them.\n")
      (pcase-dolist (`(,family . ,purpose)
                     `((,(car (split-string zen/font ":")) . "code")
                       (,zen/prose-font . "prose")
                       ("Symbols Nerd Font Mono" . "icons; M-x nerd-icons-install-fonts")))
        (zen/doctor-line family (find-font (font-spec :family family)) purpose)))
    (when (memq 'prog zen/modules)
      (princ "\nGrammars\n")
      (dolist (lang '(bash c cpp css go html javascript json lua markdown markdown-inline
                         python qmljs rust toml tsx typescript yaml))
        (zen/doctor-line lang (treesit-language-available-p lang) "asked on the first file")))))

(use-package casual
  :ensure t
  :commands (casual-ibuffer-tmenu casual-calc-tmenu casual-agenda-tmenu)
  :bind (:map isearch-mode-map ("C-c ?" . casual-isearch-tmenu)))

(use-package dwim-shell-command :ensure t :commands dwim-shell-command)
(keymap-set zen/open-map "x" #'dwim-shell-command)

(use-package vundo
  :ensure t
  :commands vundo
  :custom
  (vundo-compact-display t)
  :config
  (setq vundo-glyph-alist vundo-unicode-symbols)
  ;; Meow turns j and k into these, which moved through the lines of the drawing.
  (define-keymap :keymap vundo-mode-map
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
  :defer t)
