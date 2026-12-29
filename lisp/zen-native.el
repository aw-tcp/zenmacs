;;; zen-native.el --- The keys of Emacs, with better commands -*- lexical-binding: t; -*-
;; The keys stay where every Emacs has them; what they run shows a list, a preview or both.
;; Remapping the command, and not the key, also covers its other keys and its menu.

(defconst zen/isearch-limit (* 20 1024 1024)
  "Size of the buffer, in characters, where Isearch starts to be the better search.")

(defun zen/better-search (command)
  "Return COMMAND, or what searches better in this buffer, or nil for Isearch."
  (cond
   ;; Consult refuses the minibuffer.  A macro repeats keys, and needs a search without a
   ;; list, both while recording and while running.
   ((or (minibufferp) defining-kbd-macro executing-kbd-macro) nil)
   ;; The buffer of a PDF is not its text; its mode teaches Isearch to look in the pages.
   ((derived-mode-p '(pdf-view-mode doc-view-mode image-mode)) nil)
   ;; Isearch goes on to the next node, which Consult only does with its own command.
   ((derived-mode-p 'Info-mode) #'consult-info)
   ;; Consult reads every line before showing the first: a huge log would freeze Emacs.
   ((> (buffer-size) zen/isearch-limit) nil)
   (t command)))

(defvar zen/better-commands
  '((isearch-forward . consult-line)
    (isearch-backward . consult-line)
    (isearch-forward-regexp . consult-line)
    (isearch-backward-regexp . consult-line)
    (switch-to-buffer . consult-buffer)
    (switch-to-buffer-other-window . consult-buffer-other-window)
    (switch-to-buffer-other-frame . consult-buffer-other-frame)
    (switch-to-buffer-other-tab . consult-buffer-other-tab)
    (project-switch-to-buffer . consult-project-buffer)
    (project-find-regexp . consult-ripgrep)
    (list-buffers . ibuffer)
    (list-directory . consult-dir)
    (yank-pop . consult-yank-pop)
    (goto-line . consult-goto-line)
    (imenu . consult-imenu)
    (org-goto . consult-org-heading)
    (bookmark-jump . consult-bookmark)
    (jump-to-register . consult-register)
    (repeat-complex-command . consult-complex-command)
    (previous-matching-history-element . consult-history)
    (next-matching-history-element . consult-history)
    (comint-history-isearch-backward-regexp . consult-history)
    (eshell-previous-matching-input . consult-history)
    (query-replace . visual-replace)
    (query-replace-regexp . visual-replace-regexp)
    (dabbrev-completion . cape-dabbrev)
    (ispell-word . jinx-correct)
    (describe-function . helpful-callable)
    (describe-variable . helpful-variable)
    (describe-symbol . helpful-symbol)
    (describe-command . helpful-command)
    (describe-bindings . embark-bindings))
  "Commands of Emacs and the ones that run on their keys, as (NATIVE . BETTER).")

(defvar zen/better-keys
  '(("C-x o" . ace-window)
    ("C-x u" . vundo))
  "Keys whose command has others, and so changes only here, as (KEY . COMMAND).")

(pcase-dolist (`(,native . ,better) zen/better-commands)
  (keymap-global-set
   (format "<remap> <%s>" native)
   (if (string-prefix-p "isearch-" (symbol-name native))
       `(menu-item "" ,better :filter zen/better-search)
     better)))
(pcase-dolist (`(,key . ,command) zen/better-keys)
  (keymap-global-set key command))

(provide 'zen-native)
;;; zen-native.el ends here
