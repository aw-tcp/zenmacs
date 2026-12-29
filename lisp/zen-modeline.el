;;; zen-modeline.el --- Two cuts in a dark band -*- lexical-binding: t; -*-

;; Only two things are cut in the band, with the color of the page: the name, whose sides
;; open towards the text, and the branch, whose sides lean the same way as the end of the
;; name.  So every slant after the name is parallel.  The rest is plain text with room around
;; it, and there is no color in Normal while all is well: the letter with the
;; state of Meow gets one in the others.  On the left, what this is: the state, the name and the
;; mode.  On the right, how and where: the problems, the branch and the position.
;;
;; It mixes three:
;; - Moody, as Alvaro Ramirez (xenodium) shows it in "From vanilla to your flavor": the cuts
;;   and where they go, and the modes behind a "…".
;; - The one of Gavin Jaeger-Freeborn (Gavinok): the position only in the window in use, and
;;   nothing that Emacs does not have.
;; - Mood-line: parts told apart by space alone, and the state of the keys first.
;;
;; Small icons, in the color of the text beside them, tell the kind of file, the branch and the
;; problems at a glance.  They come from Nerd Icons; without it there is only the text.
;;
;; Only text and faces, but for the cuts: small pictures as tall as the line.  In a
;; translucent window they are a stipple, the only drawing that Emacs makes translucent too.

(require 'seq)
(require 'subr-x)
(require 'svg)
(declare-function meow-insert-mode-p "meow-util" ())
(declare-function meow-keypad-mode-p "meow-util" ())
(declare-function meow-beacon-mode-p "meow-util" ())
(declare-function meow-motion-mode-p "meow-util" ())
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function flymake-diagnostic-type "flymake" (diag))
(declare-function nerd-icons-icon-for-buffer "nerd-icons" (&rest arg-overrides))
(declare-function nerd-icons-octicon "nerd-icons" (icon-name &rest args))
(declare-function pdf-view-current-page "pdf-view" (&optional window))
(declare-function pdf-cache-number-of-pages "pdf-cache" ())

(defgroup zen/modeline nil "Mode line of Zenmacs." :group 'mode-line)
(defface zen/modeline-name '((t :weight bold)) "Name of the buffer.")
(defface zen/modeline-ribbon '((t :inherit default)) "What is cut in the band.")
(defface zen/modeline-modified '((t :slant italic)) "Name of a buffer that is not saved.")
(defface zen/modeline-quiet '((t :inherit shadow)) "What matters less.")
(defface zen/modeline-normal '((t :inherit bold))
  "Letter of the Normal state.")
(defface zen/modeline-insert '((t :inherit (success bold)))
  "Letter of the Insert state.")
(defface zen/modeline-motion '((t :inherit (shadow bold)))
  "Letter of the Motion state.")
(defface zen/modeline-keypad '((t :inherit (warning bold)))
  "Letter shown while the leader waits for a key.")
(defface zen/modeline-beacon '((t :inherit (font-lock-keyword-face bold)))
  "Letter of the Beacon state.")
(defface zen/tab-current '((t :inherit highlight :weight bold)) "The current tab.")

(defvar zen/modeline-branch-length 24 "Most characters of a branch that are shown.")
(defvar zen/modeline-icons t "Whether the mode line shows icons.")

(defun zen/modeline--text (text &optional face help)
  "Return TEXT with FACE and HELP, safe from being read as a format."
  ;; A copy: without a sign to replace it is the same string, such as the name of the buffer.
  (let ((text (copy-sequence (string-replace "%" "%%" text))))
    (when face (add-face-text-property 0 (length text) face nil text))
    (when help (put-text-property 0 (length text) 'help-echo help text))
    text))

;;; Icons

(defvar-local zen/modeline--kind nil "Icon of this buffer, as ((NAME . MODE) . ICON).")

(defun zen/modeline--icon (name &optional face)
  "Return the Octicon NAME in FACE and a space, or nothing without icons."
  (if (not (and zen/modeline-icons (fboundp 'nerd-icons-octicon))) ""
    (concat (nerd-icons-octicon name :face face) (propertize " " 'face face))))

(defun zen/modeline--buffer-icon (&optional face)
  "Return the icon of this buffer in FACE and a space, or nothing without icons."
  (if (not (and zen/modeline-icons (fboundp 'nerd-icons-icon-for-buffer))) ""
    ;; Finding it compares the name with many patterns, too much for every redisplay.
    (let ((key (cons (buffer-name) major-mode)))
      (unless (equal key (car zen/modeline--kind))
        (setq zen/modeline--kind (cons key (nerd-icons-icon-for-buffer :face nil))))
      (let ((icon (cdr zen/modeline--kind)))
        (if (not (stringp icon)) ""
          (setq icon (concat icon " "))
          (when face (add-face-text-property 0 (length icon) face t icon))
          icon)))))

(defun zen/modeline--state ()
  "Return the letter of the state of Meow, in its color."
  (pcase-let ((`(,letter ,face ,help)
               (cond ((not (bound-and-true-p meow-global-mode)) '(" " nil nil))
                     ((meow-insert-mode-p) '("I" zen/modeline-insert "Insert: you type"))
                     ((meow-keypad-mode-p) '("L" zen/modeline-keypad "Leader: waiting for a key"))
                     ((meow-beacon-mode-p) '("B" zen/modeline-beacon "Beacon: editing many places"))
                     ((meow-motion-mode-p) '("M" zen/modeline-motion "Motion: the letters of the mode"))
                     (t '("N" zen/modeline-normal "Normal: the letters are commands")))))
    (zen/modeline--text (concat " " letter " ") face help)))

(defun zen/modeline--narrow-p () "Whether this window has room for little."
  (< (window-width) 60))

;;; Cuts

(defun zen/modeline--color (face)
  "Return the background of FACE in hexadecimal, or nil."
  (when-let* ((color (color-name-to-rgb (or (face-background face nil t) ""))))
    (apply #'color-rgb-to-hex (append color '(2)))))

(defun zen/modeline--translucent-p ()
  "Return non-nil if what is behind this frame shows through its background."
  (let ((alpha (frame-parameter nil 'alpha-background)))
    (cond ((integerp alpha) (< alpha 100)) ((floatp alpha) (< alpha 1.0)))))

(defvar zen/cut--pictures (make-hash-table :test 'equal) "Pictures of the cuts, by what they show.")

(defun zen/cut (left right side)
  "Return a cut between the background of the face LEFT and the one of RIGHT.
SIDE is `\\' or `/', the way it leans.  A terminal has no cuts.

A picture is always opaque, so in a translucent window it would show as a dark
block over a light wallpaper.  There the cut is only a space, which
`zen/modeline--place' paints once its place is known."
  (let* ((from (zen/modeline--color left)) (to (zen/modeline--color right))
         (height (round (* 1.45 (frame-char-height)))) (width (/ height 2)))
    (cond
     ((not (and (display-graphic-p) from to)) "")
     ((zen/modeline--translucent-p)
      ;; Only this toolkit was seen to paint a stipple as translucent as the rest.
      (if (not (eq (framep (selected-frame)) 'pgtk)) ""
        (apply #'propertize " " 'face right 'display `(space :width (,width))
               (unless (equal from to) (list 'zen/cut (list from to side width))))))
     ((not (image-type-available-p 'svg)) "")
     (t
      (let ((key (list from to side height)))
        (propertize
         " " 'face right 'display
         (or (gethash key zen/cut--pictures)
             (let ((svg (svg-create width height)))
               (svg-rectangle svg 0 0 width height :fill to)
               (svg-polygon svg (if (eq side ?/)
                                    `((0 . 0) (,width . 0) (0 . ,height))
                                  `((0 . 0) (,width . ,height) (0 . ,height)))
                            :fill from)
               (puthash key (svg-image svg :ascent 68 :scale 1) zen/cut--pictures)))))))))

(defun zen/cut--bits (side width height x y)
  "Return a bitmap of WIDTH by HEIGHT with what is left of a cut that leans to SIDE.
Emacs repeats a stipple from the corner of the frame, not from the text.  So the
drawing is turned around for the cut that starts at X and Y to be whole."
  (let* ((stride (/ (+ width 7) 8)) (bits (make-string (* stride height) 0)))
    (dotimes (row height)
      (let ((down (/ (+ 0.5 (mod (- row y) height)) height)))
        (dotimes (column width)
          (let ((across (/ (+ 0.5 (mod (- column x) width)) width))
                (byte (+ (* row stride) (/ column 8))))
            (when (< across (if (eq side ?/) (- 1 down) down))
              (aset bits byte (logior (aref bits byte) (ash 1 (% column 8)))))))))
    bits))

(defun zen/cut--face (from to side width x)
  "Return the face of a cut from FROM to TO that leans to SIDE, WIDTH wide, at X."
  (let* ((height (max 1 (window-mode-line-height)))
         (y (- (nth 3 (window-pixel-edges)) (window-bottom-divider-width) height))
         (key (list side width height (mod x width) (mod y height)))
         (bits (or (gethash key zen/cut--pictures)
                   (puthash key (apply #'zen/cut--bits key) zen/cut--pictures))))
    `(:foreground ,from :background ,to :stipple (,width ,height ,bits))))

(defun zen/modeline--width (text)
  "Return the width in pixels of TEXT in the mode line."
  (let ((text (string-replace "%%" "%" text)))
    (add-face-text-property 0 (length text) 'mode-line t text)
    (string-pixel-width text)))

(defun zen/modeline--place (text right)
  "Paint the cuts of TEXT, half of a mode line, which is the RIGHT one or the left one."
  (let ((start 0) (edges (window-pixel-edges)))
    (while (setq start (text-property-not-all start (length text) 'zen/cut nil text))
      (let ((x (if right
                   (- (nth 2 edges) (window-scroll-bar-width) (window-right-divider-width)
                      (zen/modeline--width (substring text start)))
                 (+ (car edges) (zen/modeline--width (substring text 0 start))))))
        (put-text-property start (1+ start) 'face
                           (apply #'zen/cut--face
                                  (append (get-text-property start 'zen/cut text) (list x)))
                           text)
        (setq start (1+ start))))
    text))

(defun zen/modeline--ribbon (text)
  "Return TEXT with the color of the page."
  (add-face-text-property 0 (length text) 'zen/modeline-ribbon t text)
  text)

(defun zen/modeline--name (active)
  "Return the name of the buffer, for an ACTIVE window or not.
It is in italics while it is not saved, which takes the same room and no sign."
  (let* ((modified (and buffer-file-name (buffer-modified-p)))
         (text (zen/modeline--text
                (truncate-string-to-width (string-trim (buffer-name))
                                          (max 12 (/ (window-width) 2)) nil nil t)
                (if active 'zen/modeline-name 'zen/modeline-quiet)
                (concat (abbreviate-file-name (or buffer-file-name default-directory))
                        (when modified "\nNot saved")))))
    (when modified (add-face-text-property 0 (length text) 'zen/modeline-modified nil text))
    (setq text (concat "  " (zen/modeline--buffer-icon (unless active 'zen/modeline-quiet))
                       text "  "))
    (if active
        (concat (zen/modeline--state) (zen/cut 'mode-line 'zen/modeline-ribbon ?\\)
                (zen/modeline--ribbon text)
                (zen/cut 'zen/modeline-ribbon 'mode-line ?/))
      ;; As wide without the focus: the name stays in place.
      (concat "   " (zen/cut 'mode-line-inactive 'mode-line-inactive ?\\) text))))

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
               (say (lambda (number word face icon)
                      (when (> number 0)
                        (concat
                         (zen/modeline--icon icon face)
                         (zen/modeline--text
                          (if (zen/modeline--narrow-p) (format "%d%s" number (substring word 0 1))
                            (format "%d %s%s" number word (if (= number 1) "" "s")))
                          face))))))
    (when-let* ((parts (delq nil (list (funcall say errors "error" 'error "nf-oct-x_circle")
                                       (funcall say warnings "warning" 'warning "nf-oct-alert")))))
      (string-join parts "  "))))

(defun zen/modeline--where ()
  "Return the branch cut in the band, unless there is no room."
  (when-let* (((not (zen/modeline--narrow-p))) (branch (zen/modeline--branch)))
    ;; Both sides lean as the end of the name does.
    (concat (zen/cut 'mode-line 'zen/modeline-ribbon ?/)
            (zen/modeline--ribbon (concat " " (zen/modeline--icon "nf-oct-git_branch")
                                          (zen/modeline--text branch nil "Branch") " "))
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
    (zen/modeline--place
     (concat (zen/modeline--strut)
             (zen/modeline--name active)
             (when active (concat "  " (zen/modeline--mode) (zen/modeline--odd))))
     nil)))

(defun zen/modeline-right ()
  "Return the right half of the mode line."
  (if (not (mode-line-window-selected-p)) ""
    (let ((branch (zen/modeline--where)) (position (or (zen/modeline--position) "")))
      (zen/modeline--place
       (concat (mapconcat (lambda (part) (concat part "   "))
                          (delq nil (list (zen/modeline--process) (zen/modeline--debug)
                                          (zen/modeline--notices) (zen/modeline--health)))
                          "")
               branch
               ;; Always as wide, or the branch would move with the cursor.
               (make-string (max 0 (- 7 (length position))) ?\s) position "  ")
       t))))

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
