;;; zen-modeline-test.el --- The mode line -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)
(require 'flymake)
(require 'zen-modeline)
(defvar meow-global-mode)

(defun zen-test/modeline ()
  "Return the text of both halves, as if this window was the selected one."
  (cl-letf (((symbol-function 'mode-line-window-selected-p) #'always))
    (concat (substring-no-properties (zen/modeline-left)) "|"
            (substring-no-properties (zen/modeline-right)))))

(ert-deftest zen-modeline-survives-a-strange-name ()
  "A percent sign in a name would be read as a format."
  (with-temp-buffer
    (rename-buffer "100%b done" t)
    (should (string-search "100%%b done" (zen-test/modeline)))))

(ert-deftest zen-modeline-says-only-what-is-unusual ()
  (with-temp-buffer
    (setq buffer-file-name "/tmp/zen.txt")
    (insert "one\ntwo\n")
    (set-buffer-modified-p nil)
    (should-not (string-search "narrowed" (zen-test/modeline)))
    (narrow-to-region 1 3)
    (setq buffer-read-only t)
    (should (string-search "narrowed" (zen-test/modeline)))
    (should (string-search "read only" (zen-test/modeline)))
    (setq buffer-file-name nil)))

(ert-deftest zen-modeline-reads-the-branch ()
  (with-temp-buffer
    (setq buffer-file-name "/tmp/zen.txt")
    (pcase-dolist (`(,mode . ,branch) '((" Git-main" . "main") (" Git:feature/a-b" . "feature/a-b")
                                        (" Git@new" . "new")))
      (setq-local vc-mode mode)
      (should (equal branch (substring-no-properties (zen/modeline--branch)))))
    (setq buffer-file-name nil)))

(ert-deftest zen-modeline-counts-the-problems ()
  (with-temp-buffer
    (setq-local flymake-mode t)
    (should (equal '(0 . 0) (cl-letf (((symbol-function 'flymake-diagnostics) #'ignore)) (zen/modeline--problems))))
    (cl-letf (((symbol-function 'flymake-diagnostics) (lambda (&rest _) '(:error :warning :warning :note)))
              ((symbol-function 'flymake-diagnostic-type) #'identity))
      (should (equal '(1 . 2) (zen/modeline--problems))))))

(ert-deftest zen-modeline-of-the-other-windows-is-only-the-name ()
  (with-temp-buffer
    (cl-letf ((zen/modeline-icons nil)
              ((symbol-function 'mode-line-window-selected-p) #'ignore))
      (should (equal (string-trim (buffer-name)) (string-trim (substring-no-properties (zen/modeline-left)))))
      (should (equal "" (zen/modeline-right))))))

(ert-deftest zen-modeline-leaves-the-name-of-the-buffer-alone ()
  ;; The colors were written on the name itself, and went wherever it was used.
  (with-temp-buffer
    (zen-test/modeline)
    (should-not (text-properties-at 0 (buffer-name)))))

(ert-deftest zen-modeline-name-never-moves ()
  "The state, the focus and the leader change the block, not the place of the name."
  (let ((meow-global-mode t) state places)
    (cl-letf (((symbol-function 'meow-insert-mode-p) (lambda () (eq state 'insert)))
              ((symbol-function 'meow-keypad-mode-p) (lambda () (eq state 'keypad)))
              ((symbol-function 'meow-beacon-mode-p) (lambda () (eq state 'beacon)))
              ((symbol-function 'meow-motion-mode-p) (lambda () (eq state 'motion))))
      (with-temp-buffer
        (rename-buffer "zen-name" t)
        (dolist (focus '(always ignore))
          (cl-letf (((symbol-function 'mode-line-window-selected-p) focus))
            (dolist (now '(normal insert keypad beacon motion))
              (setq state now)
              (push (string-search "zen-name" (zen/modeline-left)) places))))
        (should (car places))
        (should (= 1 (length (delete-dups places))))))))

(ert-deftest zen-modeline-says-the-problems-in-words ()
  (cl-letf ((zen/modeline-icons nil)
            ((symbol-function 'zen/modeline--problems) (lambda () '(1 . 2)))
            ((symbol-function 'window-width) (lambda (&rest _) 100)))
    (should (equal "1 error  2 warnings" (substring-no-properties (zen/modeline--health))))
    (cl-letf (((symbol-function 'window-width) (lambda (&rest _) 40)))
      (should (equal "1e  2w" (substring-no-properties (zen/modeline--health)))))
    (cl-letf (((symbol-function 'zen/modeline--problems) (lambda () '(0 . 0))))
      (should-not (zen/modeline--health)))))

(ert-deftest zen-modeline-shows-icons ()
  (cl-letf (((symbol-function 'window-width) (lambda (&rest _) 100))
            ((symbol-function 'mode-line-window-selected-p) #'always)
            ((symbol-function 'zen/modeline--branch) (lambda () "main"))
            ((symbol-function 'zen/modeline--problems) (lambda () '(1 . 2))))
    (with-temp-buffer
      (rename-buffer "zen-name" t)
      (emacs-lisp-mode)
      (let ((plain (let ((zen/modeline-icons nil)) (zen-test/modeline)))
            (full (zen-test/modeline)))
        ;; An icon and a space for the file, the errors, the warnings and the branch.
        (should (= (length full) (+ 8 (length plain))))
        (should (string-search (concat (substring-no-properties (nerd-icons-octicon "nf-oct-git_branch"))
                                       " main")
                               full)))
      ;; Another mode has another icon, although the last one is remembered.
      (let ((before (substring-no-properties (zen/modeline--buffer-icon 'default))))
        (python-mode)
        (should-not (equal before (substring-no-properties (zen/modeline--buffer-icon 'default))))))))

(ert-deftest zen-modeline-not-saved-is-in-italics ()
  (with-temp-buffer
    (rename-buffer "zen-name" t)
    (setq buffer-file-name "/tmp/zen-name")
    (insert "text")
    (let* ((changed (zen/modeline--name t))
           (place (string-search "zen-name" changed))
           (faces (lambda (text) (ensure-list (get-text-property place 'face text)))))
      (should (memq 'zen/modeline-modified (funcall faces changed)))
      (set-buffer-modified-p nil)
      (let ((saved (zen/modeline--name t)))
        (should-not (memq 'zen/modeline-modified (funcall faces saved)))
        ;; The same text: nothing moves.
        (should (equal (substring-no-properties changed) (substring-no-properties saved)))))
    (setq buffer-file-name nil)))

(ert-deftest zen-modeline-mode-opens-menus ()
  (with-temp-buffer
    (emacs-lisp-mode)
    (cl-letf (((symbol-function 'window-width) (lambda (&rest _) 100)))
      (let ((mode (zen/modeline--mode)))
        (should (string-prefix-p "ELisp" (upcase-initials (substring-no-properties mode)) t))
        (should (keymapp (get-text-property 0 'local-map mode)))
        (should (keymapp (get-text-property (1- (length mode)) 'local-map mode)))))
    (cl-letf (((symbol-function 'window-width) (lambda (&rest _) 40)))
      (should-not (zen/modeline--mode)))))

(ert-deftest zen-cut-shows-both-colors-and-is-drawn-once ()
  (skip-unless (image-type-available-p 'svg))
  (cl-letf (((symbol-function 'display-graphic-p) #'always)
            ((symbol-function 'frame-char-height) (lambda (&rest _) 24))
            ((symbol-function 'zen/modeline--color)
             (lambda (face) (if (eq face 'mode-line) "#010203" "#a0b0c0"))))
    (let* ((cut (zen/cut 'mode-line 'zen/modeline-ribbon ?/))
           (data (plist-get (cdr (get-text-property 0 'display cut)) :data)))
      (should (string-search "#010203" data))
      (should (string-search "#a0b0c0" data))
      (should (eq (get-text-property 0 'display cut)
                  (get-text-property 0 'display (zen/cut 'mode-line 'zen/modeline-ribbon ?/))))
      (should-not (equal data (plist-get (cdr (get-text-property
                                               0 'display (zen/cut 'mode-line 'zen/modeline-ribbon ?\\)))
                                         :data)))))
  (cl-letf (((symbol-function 'display-graphic-p) #'ignore))
    (should (equal "" (zen/cut 'mode-line 'zen/modeline-ribbon ?/)))))

(ert-deftest zen-cut-is-no-picture-in-a-translucent-window ()
  ;; The pictures are opaque, and were seen as dark blocks over a light wallpaper.
  (cl-letf (((symbol-function 'display-graphic-p) #'always)
            ((symbol-function 'zen/modeline--color) #'symbol-name)
            ((symbol-function 'framep) (lambda (_) 'pgtk)))
    (dolist (alpha '(93 0.93))
      (cl-letf (((symbol-function 'frame-parameter) (lambda (&rest _) alpha)))
        (let ((cut (zen/cut 'left 'right ?/)))
          (should (eq 'space (car (get-text-property 0 'display cut))))
          (should (equal '("left" "right" ?/) (take 3 (get-text-property 0 'zen/cut cut)))))
        ;; Without the focus both sides are the same: only the room is left.
        (should-not (get-text-property 0 'zen/cut (zen/cut 'left 'left ?/)))
        ;; Other toolkits: straight sides.
        (cl-letf (((symbol-function 'framep) (lambda (_) 'x)))
          (should (equal "" (zen/cut 'left 'right ?/))))))))

(ert-deftest zen-cut-follows-the-place-of-the-text ()
  "The stipple starts at the corner of the frame, so the drawing turns with the text."
  (cl-flet ((left-p (bits width x y)
              (/= 0 (logand (aref bits (+ (* y (/ (+ width 7) 8)) (/ x 8))) (ash 1 (% x 8))))))
    (dolist (place '((0 0) (5 3) (16 33)))
      (pcase-let* ((`(,x ,y) place) (width 17) (height 34)
                   (lean (zen/cut--bits ?/ width height x y))
                   (back (zen/cut--bits ?\\ width height x y))
                   (at (lambda (bits column row)
                         (left-p bits width (mod (+ x column) width) (mod (+ y row) height)))))
        (should (funcall at lean 0 0))
        (should-not (funcall at lean 16 33))
        (should (funcall at lean 15 0))
        (should-not (funcall at lean 1 33))
        (should (funcall at back 0 33))
        (should-not (funcall at back 16 0))
        (should (funcall at back 15 33))))))

(ert-deftest zen-modeline-branch-does-not-move-with-the-cursor ()
  (cl-letf (((symbol-function 'mode-line-window-selected-p) #'always)
            ((symbol-function 'zen/modeline--where) (lambda () "main")))
    (let ((places (mapcar (lambda (position)
                            (cl-letf (((symbol-function 'zen/modeline--position) (lambda () position)))
                              (let ((text (zen/modeline-right)))
                                (- (length text) (string-search "main" text)))))
                          '("9:1" "10:12" "1000:80"))))
      (should (= 1 (length (delete-dups places)))))))
