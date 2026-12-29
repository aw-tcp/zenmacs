;;; zen-menu.el --- What can I do here? -*- lexical-binding: t; -*-

;; One key asks it anywhere.  Where a package already has a good menu, that one opens;
;; elsewhere the menu comes from the tables below.  Each line also shows the key in the
;; leader, so using the menu teaches how to do without it.

(require 'cl-lib)
(require 'seq)
(require 'transient)
(require 'zen-key-guide)
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function org-at-table-p "org" (&optional table-type))
(declare-function org-in-src-block-p "org" (&optional inside element))
(declare-function zen/language-get "zen-languages" (property))
(declare-function zen/dired-help "zen-tools" ())
(defvar smerge-begin-re)

(defun zen/menu-server-p () "Whether a language server works here."
  (and (fboundp 'eglot-managed-p) (eglot-managed-p)))
(defun zen/menu-problem-p () "Whether this line has an error or a warning."
  (and (bound-and-true-p flymake-mode)
       (flymake-diagnostics (pos-bol) (min (point-max) (1+ (pos-eol))))))
(defun zen/menu-problems-p () "Whether this buffer has errors or warnings."
  (and (bound-and-true-p flymake-mode) (flymake-diagnostics)))
(defun zen/menu-runs-p () "Whether this language can run a file."
  (and buffer-file-name (fboundp 'zen/language-get) (zen/language-get :run)))
(defun zen/menu-repl-p () "Whether this language has a REPL."
  (and (fboundp 'zen/language-get) (zen/language-get :repl)))
(defun zen/menu-tests-p () "Whether this language has tests."
  (and buffer-file-name (fboundp 'zen/language-get) (zen/language-get :test)))
(defun zen/menu-changed-p () "Whether this file has changes not committed."
  (and (bound-and-true-p diff-hl-mode)
       (seq-some (lambda (overlay) (overlay-get overlay 'diff-hl))
                 (overlays-in (point-min) (point-max)))))
(defun zen/menu-conflict-p () "Whether this file has a merge conflict."
  (and buffer-file-name
       (save-excursion (goto-char (point-min))
                       (re-search-forward "^<<<<<<< " nil t))))

(defun zen/menu-library-p () "Whether there are references to cite."
  (bound-and-true-p zen/bibliography))
(defun zen/menu-git-p () "Whether Git has this file."
  (and buffer-file-name (eq (vc-backend buffer-file-name) 'Git)))

(defconst zen/menu-code
  '(("Conflict" ("C" zen/conflicts "resolve it" zen/menu-conflict-p))
    ("Go"
     ("d" xref-find-definitions "definition")
     ("u" xref-find-references "uses")
     ("i" consult-imenu "a symbol of this file")
     ("b" xref-go-back "back"))
    ("Change"
     ("r" eglot-rename "rename the symbol" zen/menu-server-p)
     ("a" eglot-code-actions "fixes offered" zen/menu-server-p)
     ("o" eglot-code-action-organize-imports "imports" zen/menu-server-p)
     ("f" apheleia-format-buffer "format"))
    ("Read"
     ("k" zen/show-doc "documentation")
     ("E" zen/agent-explain "ask the agent to explain"))
    ("Problems"
     ("n" flymake-goto-next-error "next" zen/menu-problems-p)
     ("l" consult-flymake "list" zen/menu-problems-p)
     ("F" zen/agent-fix "ask the agent to fix it" zen/menu-problem-p))
    ("Run"
     ("x" zen/run-file "this file" zen/menu-runs-p)
     ("s" zen/repl-send "send to the REPL" zen/menu-repl-p)
     ("t" zen/test-at-point "the test here" zen/menu-tests-p)
     ("T" zen/test-file "the tests of this file" zen/menu-tests-p)
     ("c" zen/run-target "a target of the project"))
    ("Changes"
     ("h" diff-hl-show-hunk "show this one" zen/menu-changed-p)
     ("]" diff-hl-next-hunk "next" zen/menu-changed-p)
     ("S" diff-hl-stage-dwim "stage this one" zen/menu-changed-p)
     ("p" git-timemachine "the past of this file" zen/menu-git-p)
     ("R" zen/agent-review "ask the agent to review" zen/menu-changed-p)))
  "Menu of the code.")

(defconst zen/menu-text
  '(("Conflict" ("C" zen/conflicts "resolve it" zen/menu-conflict-p))
    ("Go"
     ("o" consult-outline "to a heading")
     ("/" consult-line "to a line"))
    ("Spelling"
     ("z" jinx-correct "correct a word")
     ("Z" jinx-correct-all "correct them all")
     ("l" jinx-languages "languages"))
    ("Write"
     ("i" tempel-insert "a template")
     ("e" cape-emoji "an emoji"))
    ("See"
     ("c" zen/zen-mode "a calm page")
     ("w" visual-line-mode "long lines")
     ("p" variable-pitch-mode "the other font"))
    ("Agent" ("E" zen/agent-explain "explain this")))
  "Menu of the text without a mode of its own.")

(defconst zen/menu-org
  '(("Table"
     ("TAB" org-table-align "align" org-at-table-p)
     ("I" org-table-insert-row "new row" org-at-table-p)
     ("O" org-table-insert-column "new column" org-at-table-p)
     ("K" org-table-kill-row "delete the row" org-at-table-p)
     ("^" org-table-sort-lines "sort" org-at-table-p))
    ("Code"
     ("x" org-babel-execute-src-block "run it" org-in-src-block-p)
     ("'" org-edit-special "edit it apart" org-in-src-block-p))
    ("Task"
     ("t" org-todo "state")
     ("s" org-schedule "a day to do it")
     ("d" org-deadline "a day it is due")
     ("p" org-priority "priority")
     ("g" org-set-tags-command "tags"))
    ("Time"
     ("c" org-clock-in "start the clock")
     ("C" org-clock-out "stop it")
     ("." org-timestamp "write a date"))
    ("Heading"
     ("n" org-insert-heading-respect-content "new")
     ("m" org-refile "move elsewhere")
     ("a" org-archive-subtree "archive")
     ("o" consult-outline "go to another"))
    ("Write"
     ("l" org-insert-link "a link")
     ("i" tempel-insert "a template")
     ("y" zen/paste-picture "the picture copied")
     ("@" zen/cite "a citation" zen/menu-library-p)
     ("f" org-footnote-action "a footnote"))
    ("File"
     ("e" org-export-dispatch "export")
     ("w" zen/org-docx "as DOCX")
     ("v" org-link-preview "show the pictures")))
  "Menu of Org.")

(defconst zen/menu-pdf
  '(("Go" ("o" pdf-outline "contents") ("g" pdf-view-goto-page "to a page")
     ("s" pdf-occur "search") ("b" pdf-history-backward "back"))
    ("Write" ("n" zen/document-notes "notes beside it"))
    ("See" ("w" pdf-view-fit-width-to-window "whole width")
     ("p" pdf-view-fit-page-to-window "whole page")
     ("m" pdf-view-midnight-minor-mode "dark pages")))
  "Menu of the PDF files.")

(defconst zen/menu-results
  '(("Results" ("n" next-error "next") ("p" previous-error "previous")
     ("g" recompile "run again")
     ("e" wgrep-change-to-wgrep-mode "edit them in place" zen/menu-grep-p)
     ("k" kill-compilation "stop")))
  "Menu of the compilations and searches.")
(defun zen/menu-grep-p () "Whether this is a list of matches." (derived-mode-p 'grep-mode))

(defvar zen/menus
  '((dired-mode . zen/dired-help)
    (ibuffer-mode . casual-ibuffer-tmenu)
    (calc-mode . casual-calc-tmenu)
    (org-agenda-mode . casual-agenda-tmenu)
    (magit-mode . magit-dispatch)
    (agent-shell-mode . agent-shell-help-menu)
    (compilation-mode . zen/menu-results)
    (pdf-view-mode . zen/menu-pdf)
    (org-mode . zen/menu-org)
    (prog-mode . zen/menu-code)
    (conf-mode . zen/menu-code)
    (yaml-ts-mode . zen/menu-code)
    (toml-ts-mode . zen/menu-code)
    (html-mode . zen/menu-code)
    (text-mode . zen/menu-text))
  "What `zen/menu' opens in each mode, as (MODE . MENU).
MENU is a command, or a variable with groups like (TITLE (KEY COMMAND LABEL [WHEN])...).
A command that does not exist here is left out, and so is one whose function WHEN says no.")

(defun zen/menu--rows (groups)
  "Return GROUPS with only what works in this buffer."
  (delq nil
        (mapcar (lambda (group)
                  (when-let* ((rows (seq-filter
                                     (lambda (row)
                                       (and (commandp (nth 1 row))
                                            (or (null (nth 3 row))
                                                (and (fboundp (nth 3 row))
                                                     (ignore-errors (funcall (nth 3 row)))))))
                                     (cdr group))))
                    (cons (car group) rows)))
                groups)))

(defun zen/menu--leader-keys ()
  "Return the keys of the leader as (COMMAND . KEY)."
  (mapcar (lambda (entry) (cons (plist-get entry :command) (plist-get entry :key)))
          (zen/key-catalog)))

(defvar zen/menu--groups nil "What the open menu shows.")

(defface zen/menu-leader '((t :inherit shadow :slant italic)) "Key of the leader in the menu.")

(defun zen/menu--hint (command keys)
  "Return the key of COMMAND in KEYS as a quiet note, or an empty text."
  (if-let* ((key (alist-get command keys)))
      (concat "  " (propertize key 'face 'zen/menu-leader))
    ""))

(defun zen/menu--lines (groups keys width)
  "Share GROUPS in lines of columns that fit in WIDTH.  KEYS are the ones of the leader."
  (let ((used 0) line lines)
    (dolist (group groups)
      (let ((size (apply #'max (+ 3 (length (car group)))
                         (mapcar (lambda (row)
                                   (+ 6 (length (nth 0 row)) (length (nth 2 row))
                                      (length (zen/menu--hint (nth 1 row) keys))))
                                 (cdr group)))))
        (when (and line (> (+ used size) width))
          (push (nreverse line) lines)
          (setq line nil used 0))
        (push group line)
        (setq used (+ used size))))
    (nreverse (cons (nreverse line) lines))))

(defun zen/menu--children (_)
  "Return the parts of the menu for `zen/menu--groups'."
  (let ((keys (zen/menu--leader-keys)))
    (transient-parse-suffixes
     'zen/menu--show
     (mapcar (lambda (line)
               (vconcat
                (mapcar (lambda (group)
                          (vconcat
                           (list (car group))
                           (mapcar (lambda (row)
                                     (list (nth 0 row)
                                           (concat (nth 2 row) (zen/menu--hint (nth 1 row) keys))
                                           (nth 1 row)))
                                   (cdr group))))
                        line)))
             (zen/menu--lines zen/menu--groups keys (- (frame-width) 6))))))

(transient-define-prefix zen/menu--show ()
  "What can be done here."
  [:class transient-subgroups :setup-children zen/menu--children])

;;;###autoload
(defun zen/menu ()
  "Show what can be done here."
  (interactive)
  (let ((menu (or (cdr (seq-find (lambda (entry) (derived-mode-p (car entry))) zen/menus))
                  'zen/menu-text)))
    (if (commandp menu)
        (call-interactively menu)
      (let ((groups (zen/menu--rows (symbol-value menu))))
        (setq zen/menu--groups groups)
        (transient-setup 'zen/menu--show)))))

(provide 'zen-menu)
;;; zen-menu.el ends here
