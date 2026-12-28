;;; zen-modeline.el --- A quiet mode line -*- lexical-binding: t; -*-

;; On the left, where I am: the state of Meow, the buffer and what is odd about it.  On the
;; right, how it is: what runs, the branch, the problems, the mode and the position.
;; What is normal is not said, and the other windows only say their name.

(require 'seq)
(require 'subr-x)
(declare-function meow-insert-mode-p "meow-util" ())
(declare-function meow-keypad-mode-p "meow-util" ())
(declare-function meow-beacon-mode-p "meow-util" ())
(declare-function meow-motion-mode-p "meow-util" ())
(declare-function meow-normal-mode-p "meow-util" ())
(declare-function nerd-icons-icon-for-buffer "nerd-icons" ())
(declare-function nerd-icons-octicon "nerd-icons" (name &rest args))
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function flymake-diagnostic-type "flymake" (diag))
(declare-function pdf-view-current-page "pdf-view" (&optional window))
(declare-function pdf-cache-number-of-pages "pdf-cache" ())

(defgroup zen/modeline nil "Mode line of Zenmacs." :group 'mode-line)
(defface zen/modeline-bar '((t :inherit highlight)) "Mark at the start of the line.")
(defface zen/modeline-name '((t :weight bold)) "Name of the buffer.")
(defface zen/modeline-modified '((t :inherit (warning bold))) "Name of a modified buffer.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-normal '((t :weight bold)) "Letter of the Normal state.")
(defface zen/modeline-insert '((t :inherit (success bold))) "Letter of the Insert state.")
(defface zen/modeline-motion '((t :inherit (font-lock-function-name-face bold)))
  "Letter of the Motion state.")
(defface zen/modeline-keypad '((t :inherit (warning bold))) "Letter of the Keypad state.")
(defface zen/modeline-beacon '((t :inherit (font-lock-keyword-face bold)))
  "Letter of the Beacon state.")

(defvar zen/modeline-branch-length 24 "Most characters of a branch that are shown.")

(defun zen/modeline--text (text &optional face help)
  "Return TEXT with FACE and HELP, safe from being read as a format."
  ;; A copy: without a sign to replace it is the same string, such as the name of the buffer.
  (let ((text (copy-sequence (string-replace "%" "%%" text))))
    (when face (add-face-text-property 0 (length text) face nil text))
    (when help (put-text-property 0 (length text) 'help-echo help text))
    text))

(defun zen/modeline--state ()
  "Return the letter of the state of Meow."
  (if (not (bound-and-true-p meow-global-mode)) ""
    (pcase-let ((`(,letter ,face ,name)
                 (cond ((meow-insert-mode-p) '("I" zen/modeline-insert "Insert: you type"))
                       ((meow-keypad-mode-p) '("K" zen/modeline-keypad "Keypad: a command"))
                       ((meow-beacon-mode-p) '("B" zen/modeline-beacon "Beacon: many places"))
                       ((meow-motion-mode-p) '("M" zen/modeline-motion "Motion: the keys of the mode"))
                       ((meow-normal-mode-p) '("N" zen/modeline-normal "Normal: letters are commands"))
                       (t '("·" zen/modeline-quiet "")))))
      (concat (zen/modeline--text letter face name) "  "))))

(defvar-local zen/modeline--icon nil "Icon of this buffer, as ((MODE . FILE) . ICON).")
(defun zen/modeline--icon ()
  "Return the icon of this buffer."
  (let ((key (cons major-mode buffer-file-name)))
    (unless (equal key (car zen/modeline--icon))
      (setq zen/modeline--icon
            (cons key (or (ignore-errors
                            (require 'nerd-icons)
                            (let ((icon (nerd-icons-icon-for-buffer)))
                              (and (stringp icon) (concat icon " "))))
                          ""))))
    (cdr zen/modeline--icon)))

(defun zen/modeline--name (active)
  "Return the name of the buffer, for an ACTIVE window or not."
  (let ((modified (and buffer-file-name (buffer-modified-p))))
    (concat
     (zen/modeline--text (buffer-name)
                         (cond ((not active) 'zen/modeline-quiet)
                               (modified 'zen/modeline-modified)
                               (t 'zen/modeline-name))
                         (if buffer-file-name (abbreviate-file-name buffer-file-name)
                           (abbreviate-file-name default-directory)))
     ;; A sign too, for who does not see the color.
     (when modified (zen/modeline--text " •" 'zen/modeline-modified "Not saved")))))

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

(defun zen/modeline--mode ()
  "Return the name of the mode, without the details that some add after it."
  (string-trim (substring-no-properties
                (cond ((stringp mode-name) (format-mode-line mode-name))
                      ((stringp (car-safe mode-name)) (car mode-name))
                      (t (format-mode-line mode-name))))))

(defun zen/modeline--position ()
  "Return the line and column, or the page."
  (zen/modeline--text
   (if (derived-mode-p 'pdf-view-mode)
       (or (ignore-errors (format "%d of %d" (pdf-view-current-page) (pdf-cache-number-of-pages)))
           "")
     (format "%s:%d" (format-mode-line "%l") (current-column)))))

(defun zen/modeline--space (width)
  "Return a space WIDTH pixels wide that also makes the line taller."
  ;; A terminal cannot draw it: there it is a plain space.
  (if (display-graphic-p)
      (propertize " " 'display `(space :width (,width) :height 1.45 :ascent 68))
    " "))

(defun zen/modeline-left ()
  "Return the left half of the mode line."
  (let ((active (mode-line-window-selected-p)))
    ;; The padding of the line covers the first three pixels of the mark.
    (concat (if active
                (propertize (zen/modeline--space 6) 'face 'zen/modeline-bar)
              (zen/modeline--space 6))
            "  "
            (when active (zen/modeline--state))
            (when active (zen/modeline--icon))
            (zen/modeline--name active)
            (when active (zen/modeline--odd)))))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (concat
     (string-join
      (delq nil (list (zen/modeline--process) (zen/modeline--debug) (zen/modeline--branch)
                      (zen/modeline--problems)
                      (zen/modeline--text (zen/modeline--mode)
                                          'zen/modeline-quiet)
                      (zen/modeline--position)))
      "   ")
     "  ")))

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
