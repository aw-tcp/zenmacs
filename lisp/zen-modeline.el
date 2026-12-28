;;; zen-modeline.el --- One color, and the rest is text -*- lexical-binding: t; -*-

;; A block with the state of Meow is the only color while all is well.  It always takes the
;; same room, so the name beside it never moves.  Then comes what is unusual, and on the right
;; the problems, the branch and the position.  What is normal is not said.
;;
;; Only text and faces: no pictures, no icons and no packages.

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
(defface zen/modeline-name '((t :weight bold)) "Name of the buffer.")
(defface zen/modeline-modified '((t :inherit (warning bold))) "Mark of a buffer that is not saved.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-normal '((t :inherit font-lock-function-name-face :inverse-video t :weight bold))
  "Block of the Normal state.")
(defface zen/modeline-insert '((t :inherit success :inverse-video t :weight bold))
  "Block of the Insert state.")
(defface zen/modeline-motion '((t :inherit shadow :inverse-video t :weight bold))
  "Block of the Motion state.")
(defface zen/modeline-keypad '((t :inherit warning :inverse-video t :weight bold))
  "Block shown while the leader waits for a key.")
(defface zen/modeline-beacon '((t :inherit font-lock-keyword-face :inverse-video t :weight bold))
  "Block of the Beacon state.")
(defface zen/tab-current '((t :inherit highlight :weight bold)) "The current tab.")

(defvar zen/modeline-branch-length 24 "Most characters of a branch that are shown.")

(defun zen/modeline--text (text &optional face help)
  "Return TEXT with FACE and HELP, safe from being read as a format."
  ;; A copy: without a sign to replace it is the same string, such as the name of the buffer.
  (let ((text (copy-sequence (string-replace "%" "%%" text))))
    (when face (add-face-text-property 0 (length text) face nil text))
    (when help (put-text-property 0 (length text) 'help-echo help text))
    text))

(defun zen/modeline--state ()
  "Return the block with the state of Meow, or nothing without Meow."
  (if (not (bound-and-true-p meow-global-mode)) " "
    (pcase-let ((`(,letter ,face ,help)
                 (cond ((meow-insert-mode-p) '("I" zen/modeline-insert "Insert: you type"))
                       ((meow-keypad-mode-p) '("L" zen/modeline-keypad "Leader: waiting for a key"))
                       ((meow-beacon-mode-p) '("B" zen/modeline-beacon "Beacon: editing many places"))
                       ((meow-motion-mode-p) '("M" zen/modeline-motion "Motion: the letters of the mode"))
                       (t '("N" zen/modeline-normal "Normal: the letters are commands")))))
      (zen/modeline--text (concat " " letter " ") face help))))

(defun zen/modeline--narrow-p () "Whether this window has room for little."
  (< (window-width) 60))

(defun zen/modeline--name (active)
  "Return the name of the buffer, for an ACTIVE window or not."
  (concat
   (zen/modeline--text (truncate-string-to-width (string-trim (buffer-name))
                                                 (max 12 (/ (window-width) 2)) nil nil t)
                       (if active 'zen/modeline-name 'zen/modeline-quiet)
                       (abbreviate-file-name (or buffer-file-name default-directory)))
   (when (and buffer-file-name (buffer-modified-p))
     (zen/modeline--text " •" 'zen/modeline-modified "Not saved"))))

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
  "Return the branch of this file, or nil."
  (when (and vc-mode buffer-file-name)
    (let ((branch (replace-regexp-in-string
                   "\\`[^-:@!?]+[-:@!?]" "" (string-trim (substring-no-properties vc-mode)))))
      (unless (string-empty-p branch)
        (truncate-string-to-width branch zen/modeline-branch-length nil nil t)))))

(defun zen/modeline--severity (type)
  "Return how serious the Flymake diagnostics of TYPE are, as a number."
  (or (get type 'severity) (get (get type 'flymake-category) 'severity)
      (warning-numeric-level :error)))

(defun zen/modeline--problems ()
  "Return how many errors and warnings there are, as (ERRORS . WARNINGS)."
  (let ((errors 0) (warnings 0))
    (when (bound-and-true-p flymake-mode)
      (dolist (problem (flymake-diagnostics))
        (let ((level (zen/modeline--severity (flymake-diagnostic-type problem))))
          (cond ((>= level (warning-numeric-level :error)) (setq errors (1+ errors)))
                ((>= level (warning-numeric-level :warning)) (setq warnings (1+ warnings)))))))
    (cons errors warnings)))

(defun zen/modeline--health ()
  "Say how many errors and warnings there are, or nil without any."
  (pcase-let* ((`(,errors . ,warnings) (zen/modeline--problems))
               (say (lambda (number word face)
                      (when (> number 0)
                        (zen/modeline--text
                         (if (zen/modeline--narrow-p) (format "%d%s" number (substring word 0 1))
                           (format "%d %s%s" number word (if (= number 1) "" "s")))
                         face)))))
    (when-let* ((parts (delq nil (list (funcall say errors "error" 'error)
                                       (funcall say warnings "warning" 'warning)))))
      (string-join parts "  "))))

(defun zen/modeline--where ()
  "Return the branch, quiet, unless there is no room."
  (when-let* (((not (zen/modeline--narrow-p))) (branch (zen/modeline--branch)))
    (zen/modeline--text branch 'zen/modeline-quiet "Branch")))

(defun zen/modeline--position ()
  "Return the line and the column."
  (unless (derived-mode-p 'pdf-view-mode)
    (zen/modeline--text (format "%s:%d" (format-mode-line "%l") (1+ (current-column)))
                        'zen/modeline-quiet)))

(defun zen/modeline--page ()
  "Return the page of a PDF, which has no line numbers."
  (when (derived-mode-p 'pdf-view-mode)
    (ignore-errors
      (zen/modeline--text (format "%d of %d" (pdf-view-current-page) (pdf-cache-number-of-pages))
                          'zen/modeline-quiet))))

(defun zen/modeline--strut ()
  "Return a space without width that gives the line some room."
  (if (display-graphic-p)
      (propertize " " 'display '(space :width (0) :height 1.4 :ascent 69)) ""))

(defun zen/modeline-left ()
  "Return the left half of the mode line."
  (let ((active (mode-line-window-selected-p)))
    (concat (zen/modeline--strut)
            ;; As wide without the focus: the name stays in place.
            (if active (zen/modeline--state) "   ")
            "  " (zen/modeline--name active)
            (when active (zen/modeline--odd)))))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (concat (string-join (delq nil (list (zen/modeline--process) (zen/modeline--debug)
                                         (zen/modeline--health) (zen/modeline--where)
                                         (zen/modeline--page) (zen/modeline--position)))
                         "   ")
            " ")))

(defun zen/tab-label (name current)
  "Return the tab called NAME, which is the CURRENT one or not."
  (concat (zen/modeline--strut)
          (propertize (concat "  " (truncate-string-to-width name 28 nil nil t) "  ")
                      'face (if current 'zen/tab-current 'zen/modeline-quiet))))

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
