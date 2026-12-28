;;; zen-modeline.el --- A quiet mode line -*- lexical-binding: t; -*-

;; The name of the buffer on a thin line, and nothing else while all is normal.  The color of
;; the name is the state of Meow.  What is unusual appears beside it, and the branch and the
;; problems on the right.  The line and the path are already on the screen: the numbers show
;; one and the top of the window the other.

(require 'seq)
(require 'subr-x)
(declare-function meow-insert-mode-p "meow-util" ())
(declare-function meow-keypad-mode-p "meow-util" ())
(declare-function meow-beacon-mode-p "meow-util" ())
(declare-function meow-motion-mode-p "meow-util" ())
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function flymake-diagnostic-type "flymake" (diag))
(declare-function pdf-view-current-page "pdf-view" (&optional window))
(declare-function pdf-cache-number-of-pages "pdf-cache" ())

(defgroup zen/modeline nil "Mode line of Zenmacs." :group 'mode-line)
(defface zen/modeline-line '((t :inherit shadow)) "Line above the window in use.")
(defface zen/modeline-line-inactive '((t :inherit shadow)) "Line above the other windows.")
(defface zen/modeline-name '((t :weight bold)) "Name of the buffer.")
(defface zen/modeline-modified '((t :inherit (warning bold))) "Mark of a buffer that is not saved.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-insert '((t :inherit (success bold))) "Name while you type.")
(defface zen/modeline-keypad '((t :inherit (warning bold))) "Name while the leader waits for a key.")
(defface zen/modeline-beacon '((t :inherit (font-lock-keyword-face bold)))
  "Name while Meow edits many places.")

(defvar zen/modeline-branch-length 24 "Most characters of a branch that are shown.")

(defun zen/modeline--text (text &optional face help)
  "Return TEXT with FACE and HELP, safe from being read as a format."
  ;; A copy: without a sign to replace it is the same string, such as the name of the buffer.
  (let ((text (copy-sequence (string-replace "%" "%%" text))))
    (when face (add-face-text-property 0 (length text) face nil text))
    (when help (put-text-property 0 (length text) 'help-echo help text))
    text))

(defun zen/modeline--state ()
  "Return the state of Meow as (LETTER FACE HELP)."
  (cond ((not (bound-and-true-p meow-global-mode)) '("" zen/modeline-name nil))
        ((meow-insert-mode-p) '("I" zen/modeline-insert "Insert: you type"))
        ((meow-keypad-mode-p) '("K" zen/modeline-keypad "Keypad: a command"))
        ((meow-beacon-mode-p) '("B" zen/modeline-beacon "Beacon: many places"))
        ((meow-motion-mode-p) '("M" zen/modeline-name "Motion: the keys of the mode"))
        (t '("N" zen/modeline-name "Normal: letters are commands"))))

(defun zen/modeline--name (active)
  "Return the name of the buffer, for an ACTIVE window or not."
  (pcase-let ((`(,letter ,face ,help) (zen/modeline--state)))
    (concat
     (when (and active (bound-and-true-p zen/state-letter) (not (string-empty-p letter)))
       (concat (zen/modeline--text letter face help) "  "))
     (zen/modeline--text (buffer-name) (if active face 'zen/modeline-quiet)
                         (concat (abbreviate-file-name (or buffer-file-name default-directory))
                                 (when (and active help) (concat "\n" help))))
     (when (and buffer-file-name (buffer-modified-p))
       (zen/modeline--text " •" 'zen/modeline-modified "Not saved")))))

(defun zen/modeline--odd ()
  "Return what is unusual about this buffer."
  (mapconcat
   (lambda (word) (concat "  " (zen/modeline--text word 'zen/modeline-quiet)))
   (delq nil
         (list (when-let* ((host (file-remote-p default-directory 'host))) (concat "@" host))
               (when (and buffer-file-name buffer-read-only) "read only")
               (when (buffer-narrowed-p) "narrowed")
               (when defining-kbd-macro "recording")
               (when (use-region-p)
                 (let ((lines (count-lines (region-beginning) (region-end)))
                       (size (- (region-end) (region-beginning))))
                   (if (> lines 1) (format "%d lines, %d" lines size) (format "%d" size))))))
   ""))

(defun zen/modeline--process ()
  "Return what the mode says about its process."
  (let ((text (string-trim (substring-no-properties (format-mode-line mode-line-process)))))
    (unless (string-empty-p text)
      (zen/modeline--text (string-remove-prefix ":" text) 'zen/modeline-quiet))))

(defun zen/modeline--debug ()
  "Say that a program is being debugged."
  (when (bound-and-true-p dape-active-mode) (zen/modeline--text "debugging" 'warning)))

(defun zen/modeline--branch ()
  "Return the branch of this file."
  (when (and vc-mode buffer-file-name)
    (let ((branch (replace-regexp-in-string
                   "\\`[^-:@!?]+[-:@!?]" "" (string-trim (substring-no-properties vc-mode)))))
      (unless (string-empty-p branch)
        (zen/modeline--text (truncate-string-to-width branch zen/modeline-branch-length nil nil t)
                            'zen/modeline-quiet branch)))))

(defun zen/modeline--severity (type)
  "Return how serious the Flymake diagnostics of TYPE are, as a number."
  (or (get type 'severity) (get (get type 'flymake-category) 'severity)
      (warning-numeric-level :error)))

(defun zen/modeline--problems ()
  "Return how many errors and warnings there are, and nothing when there are none."
  (when (bound-and-true-p flymake-mode)
    (let ((errors 0) (warnings 0))
      (dolist (problem (flymake-diagnostics))
        (let ((level (zen/modeline--severity (flymake-diagnostic-type problem))))
          (cond ((>= level (warning-numeric-level :error)) (setq errors (1+ errors)))
                ((>= level (warning-numeric-level :warning)) (setq warnings (1+ warnings))))))
      (let ((parts (delq nil
                         (list (when (> errors 0)
                                 (zen/modeline--text (format "%dE" errors) 'error "Errors"))
                               (when (> warnings 0)
                                 (zen/modeline--text (format "%dW" warnings) 'warning
                                                     "Warnings"))))))
        (when parts (string-join parts " "))))))

(defun zen/modeline--page ()
  "Return the page of a PDF, which has no line numbers."
  (when (derived-mode-p 'pdf-view-mode)
    (ignore-errors
      (zen/modeline--text (format "%d of %d" (pdf-view-current-page) (pdf-cache-number-of-pages))
                          'zen/modeline-quiet))))

(defun zen/modeline--strut ()
  "Return a space without width that makes the line taller."
  (if (display-graphic-p) (propertize " " 'display '(space :width (0) :height 1.45 :ascent 68)) ""))

(defun zen/modeline-left ()
  "Return the left half of the mode line."
  (let ((active (mode-line-window-selected-p)))
    (concat (zen/modeline--strut) " " (zen/modeline--name active)
            (when active (zen/modeline--odd)))))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (concat
     (string-join (delq nil (list (zen/modeline--process) (zen/modeline--debug)
                                  (zen/modeline--problems) (zen/modeline--branch)
                                  (zen/modeline--page)))
                  "   ")
     " ")))

(defconst zen/modeline-format
  '("%e" (:eval (zen/modeline-left)) mode-line-format-right-align (:eval (zen/modeline-right)))
  "The mode line of Zenmacs.")

(defun zen/modeline-setup ()
  "Use the mode line of Zenmacs, also in the buffers that exist already."
  (setq-default mode-line-format zen/modeline-format)
  (dolist (buffer (buffer-list))
    (with-current-buffer buffer
      (when (and (local-variable-p 'mode-line-format) mode-line-format
                 (member (buffer-name) '("*Messages*" "*scratch*")))
        (kill-local-variable 'mode-line-format)))))

(provide 'zen-modeline)
;;; zen-modeline.el ends here
