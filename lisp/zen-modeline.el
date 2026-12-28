;;; zen-modeline.el --- Two cuts in a dark band -*- lexical-binding: t; -*-

;; Only two things are cut in the band, with the color of the page: the name, whose sides
;; open towards the text, and the branch, whose sides lean the same way as the end of the
;; name.  So every slant after the name is parallel.  The rest is plain text with room around
;; it.  The state of Meow fills the start of the band with its color, up to the first cut: it
;; is the only color while all is well, to be seen without looking for it.  On the left, what this is: the state, the name and the
;; mode.  On the right, how and where: the problems, the branch and the position.
;;
;; It mixes three:
;; - Moody, as Alvaro Ramirez (xenodium) shows it in "From vanilla to your flavor": the cuts
;;   and where they go, and the modes behind a "…".
;; - The one of Gavin Jaeger-Freeborn (Gavinok): the dot in a place of its own before the
;;   name, the position only in the window in use, and nothing that Emacs does not have.
;; - Mood-line: parts told apart by space alone, and the state of the keys first.
;;
;; Only text and faces, but for the cuts: small pictures as tall as the line.

(require 'seq)
(require 'subr-x)
(require 'svg)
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
(defface zen/modeline-ribbon '((t :inherit default)) "What is cut in the band.")
(defface zen/modeline-modified '((t :inherit (warning bold))) "Mark of a buffer that is not saved.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-normal '((t :inherit (font-lock-function-name-face bold) :inverse-video t))
  "Color of the Normal state.")
(defface zen/modeline-insert '((t :inherit (success bold) :inverse-video t))
  "Color of the Insert state.")
(defface zen/modeline-motion '((t :inherit (shadow bold) :inverse-video t))
  "Color of the Motion state.")
(defface zen/modeline-keypad '((t :inherit (warning bold) :inverse-video t))
  "Color shown while the leader waits for a key.")
(defface zen/modeline-beacon '((t :inherit (font-lock-keyword-face bold) :inverse-video t))
  "Color of the Beacon state.")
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
  "Return the state of Meow on its color, up to the cut where the name starts.
Every name has six letters, so that nothing moves; a narrow window shows the first."
  (pcase-let ((`(,name ,face ,help)
               (cond ((not (bound-and-true-p meow-global-mode)) '("" mode-line nil))
                     ((meow-insert-mode-p) '("Insert" zen/modeline-insert "You type"))
                     ((meow-keypad-mode-p) '("Leader" zen/modeline-keypad "Waiting for a key"))
                     ((meow-beacon-mode-p) '("Beacon" zen/modeline-beacon "Editing many places"))
                     ((meow-motion-mode-p) '("Motion" zen/modeline-motion "The letters of the mode"))
                     (t '("Normal" zen/modeline-normal "The letters are commands")))))
    (propertize (zen/cut face 'zen/modeline-ribbon ?\\
                         (concat " " (if (zen/modeline--narrow-p) (substring name 0 (min 1 (length name)))
                                       name)
                                 " "))
                'help-echo help)))

(defun zen/modeline--narrow-p () "Whether this window has room for little."
  (< (window-width) 60))

;;; Cuts

(defun zen/modeline--color (face)
  "Return the background of FACE in hexadecimal as it looks on the screen, or nil.
In a translucent window Emacs lets what is behind show through the background of
the text but not through a picture.  A dark gray, measured over a real one,
stands for it, so that one does not see where one ends and the other starts."
  (when-let* ((color (color-name-to-rgb (or (face-background face nil t) ""))))
    (let* ((alpha (frame-parameter nil 'alpha-background))
           (alpha (cond ((integerp alpha) (/ alpha 100.0)) ((floatp alpha) alpha) (t 1.0))))
      (apply #'color-rgb-to-hex
             (append (mapcar (lambda (value) (+ (* alpha value) (* (- 1 alpha) 0.14))) color)
                     '(2))))))

(defvar zen/cut--pictures (make-hash-table :test 'equal) "Pictures of the cuts, by what they show.")

(defun zen/cut (left right side &optional text)
  "Return a cut between the background of the face LEFT and the one of RIGHT.
SIDE is `\\' or `/', the way it leans.  TEXT goes before it, on the color of LEFT and
in the same picture.  A terminal has no cuts, only the text."
  (let ((from (zen/modeline--color left)) (to (zen/modeline--color right))
        (text (or text "")))
    (if (not (and (display-graphic-p) (image-type-available-p 'svg) from to))
        (propertize text 'face left)
      (let* ((height (round (* 1.45 (frame-char-height))))
             (start (* (length text) (frame-char-width))) (width (+ start (/ height 2)))
             (ink (or (face-foreground left nil t) "#000000"))
             (family (face-attribute 'default :family))
             (key (list from to side height text ink family)))
        (propertize
         (if (string-empty-p text) " " text) 'face right 'display
         (or (gethash key zen/cut--pictures)
             (let ((svg (svg-create width height)))
               (svg-rectangle svg 0 0 width height :fill to)
               (svg-polygon svg (if (eq side ?/)
                                    `((0 . 0) (,width . 0) (,start . ,height) (0 . ,height))
                                  `((0 . 0) (,start . 0) (,width . ,height) (0 . ,height)))
                            :fill from)
               (unless (string-empty-p text)
                 (svg-text svg (string-trim text) :x (/ start 2.0) :y (* 0.68 height)
                           :text-anchor "middle" :font-family family :font-weight "bold"
                           :font-size (* 0.75 (frame-char-height)) :fill ink))
               (puthash key (svg-image svg :ascent 68 :scale 1) zen/cut--pictures))))))))

(defun zen/modeline--ribbon (text)
  "Return TEXT with the color of the page."
  (add-face-text-property 0 (length text) 'zen/modeline-ribbon t text)
  text)

(defun zen/modeline--name (active)
  "Return the name of the buffer, for an ACTIVE window or not.
The mark of a buffer not saved has a place of its own, so the name does not move."
  (let ((text (concat
               (if (and buffer-file-name (buffer-modified-p))
                   (zen/modeline--text " • " 'zen/modeline-modified "Not saved")
                 "   ")
               (zen/modeline--text (truncate-string-to-width (string-trim (buffer-name))
                                                             (max 12 (/ (window-width) 2)) nil nil t)
                                   (if active 'zen/modeline-name 'zen/modeline-quiet)
                                   (abbreviate-file-name (or buffer-file-name default-directory)))
               "   ")))
    (if active
        (concat (zen/modeline--state) (zen/modeline--ribbon text)
                (zen/cut 'zen/modeline-ribbon 'mode-line ?/))
      ;; As wide without the focus: the name stays in place.
      (concat (zen/cut 'mode-line-inactive 'mode-line-inactive ?\\
                       (make-string (if (zen/modeline--narrow-p) 3 8) ?\s))
              text))))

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
  "Return the branch cut in the band, unless there is no room."
  (when-let* (((not (zen/modeline--narrow-p))) (branch (zen/modeline--branch)))
    ;; Both sides lean as the end of the name does.
    (concat (zen/cut 'mode-line 'zen/modeline-ribbon ?/)
            (zen/modeline--ribbon (concat " " (zen/modeline--text branch nil "Branch") " "))
            (zen/cut 'zen/modeline-ribbon 'mode-line ?/))))

(defun zen/modeline--position ()
  "Return the line and the column, or the page."
  (if (derived-mode-p 'pdf-view-mode) (zen/modeline--page)
    (zen/modeline--text (format "%s:%d" (format-mode-line "%l") (1+ (current-column))))))

(defun zen/modeline--mode ()
  "Return the major mode, which opens its menu, and a mark with the one of the minor modes."
  (unless (zen/modeline--narrow-p)
    (let ((name (string-trim (substring-no-properties
                              (if (stringp (car-safe mode-name)) (car mode-name)
                                (format-mode-line mode-name))))))
      (concat (propertize (zen/modeline--text name nil "Menu of the mode")
                          'local-map mode-line-major-mode-keymap 'mouse-face 'mode-line-highlight)
              (propertize (zen/modeline--text " …" 'zen/modeline-quiet "Minor modes")
                          'local-map (define-keymap "<mode-line> <down-mouse-1>" mode-line-mode-menu)
                          'mouse-face 'mode-line-highlight)))))

(defun zen/modeline--notices ()
  "Return what other parts of Emacs want on the screen, such as the clock of a task."
  (let ((text (string-trim (format-mode-line global-mode-string))))
    (unless (or (string-empty-p text) (zen/modeline--narrow-p))
      (string-replace "%" "%%" text))))

(defun zen/modeline--page ()
  "Return the page of a PDF, which has no line numbers."
  (when (derived-mode-p 'pdf-view-mode)
    (ignore-errors
      (zen/modeline--text (format "%d of %d" (pdf-view-current-page) (pdf-cache-number-of-pages))
                          'zen/modeline-quiet))))

(defun zen/modeline--strut ()
  "Return a space without width that gives the line some room."
  (if (display-graphic-p)
      (propertize " " 'display '(space :width (0) :height 1.45 :ascent 68)) ""))

(defun zen/modeline-left ()
  "Return the left half of the mode line."
  (let ((active (mode-line-window-selected-p)))
    (concat (zen/modeline--strut)
            (zen/modeline--name active)
            (when active (concat "  " (zen/modeline--mode) (zen/modeline--odd))))))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (let ((branch (zen/modeline--where)) (position (or (zen/modeline--position) "")))
      (concat (mapconcat (lambda (part) (concat part "   "))
                         (delq nil (list (zen/modeline--process) (zen/modeline--debug)
                                         (zen/modeline--notices) (zen/modeline--health)))
                         "")
              branch
              ;; Always as wide, or the branch would move with the cursor.
              (make-string (max 0 (- 7 (length position))) ?\s) position "  "))))

(defun zen/tab-label (name current)
  "Return the tab called NAME, which is the CURRENT one or not."
  (concat (zen/modeline--strut)
          (propertize (concat "  " (truncate-string-to-width name 28 nil nil t) "  ")
                      'face (if current 'zen/tab-current 'tab-bar))))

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
