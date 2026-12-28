;;; zen-modeline.el --- A quiet mode line -*- lexical-binding: t; -*-

;; Two blocks that float on the background.  The left one holds the state of Meow, in its
;; color, and the buffer; the right one the problems and the branch.  What is unusual appears
;; between them.  The tabs are drawn in the same way.
;;
;; Each block is one picture, lower than the line, so that it floats: the background of text
;; would fill the whole height.  The corners are square on purpose.

(require 'svg)
(require 'seq)
(require 'subr-x)
(declare-function meow-insert-mode-p "meow-util" ())
(declare-function meow-keypad-mode-p "meow-util" ())
(declare-function meow-beacon-mode-p "meow-util" ())
(declare-function meow-motion-mode-p "meow-util" ())
(declare-function nerd-icons-icon-for-buffer "nerd-icons" ())
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function flymake-diagnostic-type "flymake" (diag))
(declare-function pdf-view-current-page "pdf-view" (&optional window))
(declare-function pdf-cache-number-of-pages "pdf-cache" ())

(defgroup zen/modeline nil "Mode line of Zenmacs." :group 'mode-line)
(defface zen/block '((t :inherit mode-line-inactive)) "Colors of the blocks.")
(defface zen/modeline-name '((t :weight bold)) "Name of the buffer.")
(defface zen/modeline-modified '((t :inherit (warning bold))) "Mark of a buffer that is not saved.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-normal '((t :inherit font-lock-function-name-face)) "Color of Normal.")
(defface zen/modeline-insert '((t :inherit success)) "Color of Insert.")
(defface zen/modeline-motion '((t :inherit font-lock-constant-face)) "Color of Motion.")
(defface zen/modeline-keypad '((t :inherit warning)) "Color of the leader.")
(defface zen/modeline-beacon '((t :inherit font-lock-keyword-face)) "Color of Beacon.")

(defvar zen/modeline-branch-length 24 "Most characters of a branch that are shown.")

(defun zen/modeline--text (text &optional face help)
  "Return TEXT with FACE and HELP, safe from being read as a format."
  ;; A copy: without a sign to replace it is the same string, such as the name of the buffer.
  (let ((text (copy-sequence (string-replace "%" "%%" text))))
    (when face (add-face-text-property 0 (length text) face nil text))
    (when help (put-text-property 0 (length text) 'help-echo help text))
    text))

;;; Blocks

(defun zen/block--color (face attribute)
  "Return the color of FACE for ATTRIBUTE, or the one of the frame."
  (let ((color (face-attribute face attribute nil t)))
    (if (and (stringp color) (color-name-to-rgb color))
        (apply #'color-rgb-to-hex (append (color-name-to-rgb color) '(2)))
      (if (eq attribute :foreground) "#d0d0d0" "#202020"))))

(defvar zen/block--font nil "Size of the font in use, as (NAME . PIXELS).")
(defun zen/block--font-size ()
  "Return the size of the font in pixels."
  (let ((name (face-font 'default)))
    (unless (equal name (car zen/block--font))
      (setq zen/block--font
            (cons name (or (ignore-errors (aref (font-info name) 2))
                           (round (* 0.75 (frame-char-height)))))))
    (cdr zen/block--font)))

(defvar zen/block--drawn (make-hash-table :test 'equal) "Pictures already described.")

(defun zen/block--picture (parts fill)
  "Return the picture of a block of color FILL with PARTS, as in `zen/block'."
  (let* ((cell (frame-char-width)) (size (zen/block--font-size))
         (family (face-attribute 'default :family))
         (key (list parts fill cell size family)))
    (or (gethash key zen/block--drawn)
        (let* ((height (+ size 10)) (base (round (+ (/ height 2.0) (* size 0.35))))
               (pad (+ cell 3)) (x pad) shapes)
          (when (> (hash-table-count zen/block--drawn) 300) (clrhash zen/block--drawn))
          (pcase-dolist (`(,text ,color . ,options) parts)
            (let ((width (if (plist-get options :icon) (* 2 cell) (* cell (string-width text))))
                  (pill (plist-get options :pill)))
              ;; The state paints the whole start of the block.
              (when pill
                (push (lambda (svg) (svg-rectangle svg 0 0 (+ width (* 2 pad)) height :fill pill))
                      shapes))
              (let ((x x))
                (push (lambda (svg)
                        (if (plist-get options :icon)
                            (svg-text svg text :x (+ x (* 0.75 cell)) :y (+ base 1) :fill color
                                      :text-anchor "middle" :font-size size
                                      :font-family "Symbols Nerd Font Mono")
                          (svg-text svg text :x x :y base :fill color :font-size size
                                    :font-family family
                                    :font-weight (if (plist-get options :bold) "bold" "500"))))
                      shapes))
              (setq x (+ x width (cond (pill (* 2 pad)) ((plist-get options :tight) (* 0.35 cell)) (t cell))))))
          (setq x (- x cell))
          (let* ((alone (and (null (cdr parts)) (plist-get (cddr (car parts)) :pill)))
                 (width (if alone (+ x cell) (+ x pad)))
                 (svg (svg-create width height)))
            (when alone (setq width (- width pad)) (dom-set-attribute svg 'width width))
            (svg-rectangle svg 0 0 width height :fill fill)
            (dolist (shape (nreverse shapes)) (funcall shape svg))
            (puthash key (svg-image svg :ascent 'center :scale 1) zen/block--drawn))))))

(defun zen/block (parts &optional fill help)
  "Return a block with PARTS, each (TEXT COLOR OPTION...), over the color FILL.
The options are :bold, :icon for a glyph of the icon font, :tight for no space after it, and
:pill COLOR to paint the start of the block, only for the first part.  HELP is
the text for the mouse.  Without pictures it is colored text."
  (let ((fill (or fill (zen/block--color 'zen/block :background))))
    (if (and (display-graphic-p) (image-type-available-p 'svg))
        (propertize (zen/modeline--text (mapconcat #'car parts " "))
                    'display (zen/block--picture parts fill) 'help-echo help)
      (mapconcat (pcase-lambda (`(,text ,color . ,options))
                   (zen/modeline--text
                    (if (plist-get options :pill) (concat " " text " ") text)
                    (if-let* ((pill (plist-get options :pill)))
                        `(:background ,pill :foreground ,color :weight bold)
                      `(:foreground ,color :weight ,(if (plist-get options :bold) 'bold 'normal)))
                    help))
                 parts " "))))

;;; Parts

(defun zen/modeline--state ()
  "Return the state of Meow as (NAME FACE HELP), or nil without Meow."
  (cond ((not (bound-and-true-p meow-global-mode)) nil)
        ((meow-insert-mode-p) '("Insert" zen/modeline-insert "You type"))
        ((meow-keypad-mode-p) '("Leader" zen/modeline-keypad "Waiting for a key"))
        ((meow-beacon-mode-p) '("Beacon" zen/modeline-beacon "Editing many places"))
        ((meow-motion-mode-p) '("Motion" zen/modeline-motion "The letters are the ones of the mode"))
        (t '("Normal" zen/modeline-normal "The letters are commands"))))

(defun zen/modeline--narrow-p () "Whether this window has room only for the name."
  (< (window-width) 60))

(defvar-local zen/modeline--icon nil "Icon of this buffer, as ((MODE . FILE) ICON FACE).")
(defun zen/modeline--icon ()
  "Return the icon of this buffer as a part of a block, or nil."
  (let ((key (cons major-mode buffer-file-name)))
    (unless (equal key (car zen/modeline--icon))
      (setq zen/modeline--icon
            (cons key (ignore-errors
                        (require 'nerd-icons)
                        (let* ((icon (nerd-icons-icon-for-buffer))
                               (face (get-text-property 0 'face icon)))
                          (list (substring-no-properties icon)
                                (or (plist-get (car (ensure-list (and (listp face) (listp (car face)) face)))
                                               :inherit)
                                    (and (listp face) (plist-get face :inherit))
                                    (and (symbolp face) face))))))))
    (pcase (cdr zen/modeline--icon)
      (`(,icon ,face) (list icon (zen/block--color (or face 'zen/block) :foreground) :icon t)))))

(defun zen/modeline--name (active)
  "Return the block with the name of the buffer, for an ACTIVE window or not."
  (let* ((state (and active (zen/modeline--state)))
         (modified (and buffer-file-name (buffer-modified-p)))
         (ink (zen/block--color (if active 'zen/block 'zen/modeline-quiet) :foreground))
         (name (truncate-string-to-width (string-trim (buffer-name))
                                         (max 12 (/ (window-width) 2)) nil nil t)))
    (zen/block
     (delq nil
           (list (when state
                   (list (if (zen/modeline--narrow-p) (substring (car state) 0 1) (car state))
                         (zen/block--color 'default :background)
                         :pill (zen/block--color (nth 1 state) :foreground) :bold t))
                 (when active (zen/modeline--icon))
                 (list name ink :bold active)
                 (when modified
                   (list "•" (zen/block--color 'zen/modeline-modified :foreground) :bold t))))
     nil
     (concat (abbreviate-file-name (or buffer-file-name default-directory))
             (when modified "\nNot saved") (when state (concat "\n" (car state) ": " (nth 2 state)))))))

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
  "Return the block with the problems and the branch, or nil without any."
  (pcase-let* ((`(,errors . ,warnings) (zen/modeline--problems))
               (branch (and (not (zen/modeline--narrow-p)) (zen/modeline--branch)))
               (quiet (zen/block--color 'zen/modeline-quiet :foreground))
               (count (lambda (number icon face)
                        (when (> number 0)
                          (let ((color (zen/block--color face :foreground)))
                            (list (list icon color :icon t :tight t)
                                  (list (number-to-string number) color :bold t)))))))
    (when-let* ((parts (append (funcall count errors "\uea87" 'error)
                               (funcall count warnings "\uea6c" 'warning)
                               (when branch (list (list "\ue725" quiet :icon t :tight t)
                                                  (list branch quiet))))))
      (zen/block parts nil (format "%d errors, %d warnings%s" errors warnings
                                     (if branch (concat "\nBranch " branch) ""))))))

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

(defun zen/modeline--strut (height)
  "Return a space without width that makes the line HEIGHT times as tall."
  (if (display-graphic-p)
      (propertize " " 'display `(space :width (0) :height ,height :ascent 66)) ""))

(defun zen/modeline-left ()
  "Return the left half of the mode line."
  (let ((active (mode-line-window-selected-p)))
    (concat (zen/modeline--strut 1.75) (zen/modeline--name active)
            (when active (zen/modeline--odd)))))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (string-join (delq nil (list (zen/modeline--process) (zen/modeline--debug)
                                 (zen/modeline--page) (zen/modeline--position)
                                 ;; Without it, some room before the edge.
                                 (or (zen/modeline--health) "")))
                 "  ")))

(defun zen/tab-block (name current)
  "Return the tab called NAME, which is the CURRENT one or not."
  (let ((name (truncate-string-to-width name 28 nil nil t)))
    (concat (zen/modeline--strut 1.75)
            (if current
                (zen/block (list (list name (zen/block--color 'default :background) :bold t))
                             (zen/block--color 'zen/modeline-normal :foreground))
              (zen/block (list (list name (zen/block--color 'zen/modeline-quiet :foreground))))))))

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
