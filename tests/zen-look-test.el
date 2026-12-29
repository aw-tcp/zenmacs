;;; zen-look-test.el --- Colors and menus -*- lexical-binding: t; -*-
(require 'ert)
(require 'json)
(require 'which-key)
(require 'zen-tools)
(defvar zen/palette-file)
(defvar bark-palette)
(defvar zen/theme-file nil)
(defvar zen/appearance 'dark)
(defvar zen/system-appearance nil)
(defvar zen/light-palette-file nil)

(ert-deftest zen-diff-tells-added-from-removed ()
  "A palette with one background for every change still gives three."
  (let* ((source (expand-file-name "themes/bark-theme.el" zen-test/root))
         (text (with-temp-buffer (insert-file-contents source) (buffer-string)))
         (roles nil) (start 0) (file (make-temp-file "palette-")))
    ;; Every color the theme asks for, all gray except the ones of the signs.
    (while (string-match "(\\([a-z_0-9]+\\) " text start)
      (setf (alist-get (intern (match-string 1 text)) roles) "#202020")
      (setq start (match-end 0)))
    (setf (alist-get 'bg roles) "#101010" (alist-get 'diff_add roles) "#00ff00"
          (alist-get 'diff_change roles) "#0000ff" (alist-get 'diff_delete roles) "#ff0000")
    (unwind-protect
        (let ((zen/palette-file file))
          (with-temp-file file
            (insert (json-serialize `((roles . ,roles) (ansi . ,(make-vector 16 "#808080"))))))
          (makunbound 'bark-palette)
          (load source nil t)
          (let ((colors (mapcar (lambda (name) (cadr (assq name bark-palette)))
                                '(bg-added bg-changed bg-removed bg-added-refine
                                  bg-changed-refine bg-removed-refine))))
            (should (equal (car colors) "#0d360d"))
            (should (= 6 (length (delete-dups colors))))))
      (delete-file file))))

(ert-deftest zen-which-key-shrinks-for-a-shorter-menu ()
  (save-window-excursion
    (delete-other-windows)
    (let ((which-key--buffer (get-buffer-create " *zen-test-keys*")))
      (unwind-protect
          (let ((window (display-buffer-in-side-window
                         which-key--buffer '((side . bottom) (window-height . 12)))))
            (with-current-buffer which-key--buffer (insert "a\nb\nc"))
            (should (> (window-height window) 8))
            (zen/which-key-fit)
            (should (<= (window-height window) 5)))
        (kill-buffer which-key--buffer)))))

(ert-deftest zen-default-palette-is-complete ()
  "The palette of the distribution loads and keeps the changes apart."
  (dolist (case '(("themes/zen.json" . "#171715") ("themes/bark.json" . "#101010")))
    (let ((zen/palette-file (expand-file-name (car case) zen-test/root)))
      (makunbound 'bark-palette)
      (load (expand-file-name "themes/bark-theme.el" zen-test/root) nil t)
      (should (equal (cadr (assq 'bg-main bark-palette)) (cdr case)))
      (should-not (equal (cadr (assq 'bg-added bark-palette))
                         (cadr (assq 'bg-removed bark-palette)))))))

(ert-deftest zen-palettes-can-be-read ()
  "Every color of text has a contrast of 4.5 or more, as WCAG AA asks."
  (dolist (name '("zen" "zen-light" "bark-light"))
    (let* ((roles (alist-get 'roles (with-temp-buffer
                                      (insert-file-contents
                                       (expand-file-name (format "themes/%s.json" name) zen-test/root))
                                      (json-parse-buffer :object-type 'alist))))
           (dark (alist-get 'roles (with-temp-buffer
                                     (insert-file-contents
                                      (expand-file-name "themes/bark.json" zen-test/root))
                                     (json-parse-buffer :object-type 'alist))))
           (light (lambda (hex)
                    (apply #'+ (cl-mapcar
				(lambda (start weight)
                                  (let ((c (/ (string-to-number (substring hex start (+ 2 start)) 16) 255.0)))
                                    (* weight (if (<= c 0.03928) (/ c 12.92)
						(expt (/ (+ c 0.055) 1.055) 2.4)))))
				'(1 3 5) '(0.2126 0.7152 0.0722)))))
           (contrast (lambda (a b) (let ((a (funcall light a)) (b (funcall light b)))
                                     (/ (+ (max a b) 0.05) (+ (min a b) 0.05)))))
           (bg (alist-get 'bg roles)))
      (should (equal (sort (mapcar #'car roles)) (sort (mapcar #'car dark))))
      (dolist (role '(fg comment muted string escape regexp keyword type constant function builtin
			 heading markdown_h1 markdown_h2 markdown_h3 markdown_h4 markdown_h5
			 markdown_h6 link delimiter operator line_number control copper teal
			 diagnostic_error diagnostic_warn diagnostic_info diagnostic_hint))
	(ert-info ((format "%s: %s" name role))
          (should (>= (funcall contrast (alist-get role roles) bg) 4.5))))
      (should (>= (funcall contrast (alist-get 'current_search roles) bg) 4.5))
      (should (>= (funcall contrast (alist-get 'selected_fg roles) (alist-get 'selected roles)) 4.5)))))

(ert-deftest zen-appearance-follows-only-when-asked ()
  (let* ((user-emacs-directory zen-test/root) (zen/light-palette-file nil)
         (dark (locate-user-emacs-file "themes/zen.json"))
         (light (locate-user-emacs-file "themes/zen-light.json")))
    (cl-flet ((palette (appearance system file)
                (let ((zen/appearance appearance) (zen/system-appearance system)
                      (zen/palette-file file))
                  (zen/palette))))
      (should (equal light (palette 'auto 'light dark)))
      (should (equal dark (palette 'auto 'dark dark)))
      (should (equal dark (palette 'auto nil dark)))
      (should (equal dark (palette 'dark 'light dark)))
      (should (equal light (palette 'light 'dark dark)))
      ;; Each palette has its own light version.
      (should (equal (locate-user-emacs-file "themes/bark-light.json")
                     (palette 'auto 'light (locate-user-emacs-file "themes/bark.json"))))
      ;; A palette that another program writes is left alone.
      (should (equal "/mine.json" (palette 'auto 'light "/mine.json")))
      (let ((zen/light-palette-file "/my-light.json"))
        (should (equal "/my-light.json" (palette 'auto 'light "/mine.json"))))
      ;; Without a palette, the Modus themes.
      (should-not (palette 'auto 'light nil))))
  (should (eq 'light (zen/portal-appearance '((2)))))
  (should (eq 'dark (zen/portal-appearance '(1))))
  (should-not (zen/portal-appearance '((0)))))

(ert-deftest zen-theme-knows-when-it-is-light ()
  (dolist (case '(("themes/zen.json") ("themes/zen-light.json" . t)
                  ("themes/bark.json") ("themes/bark-light.json" . t)))
    (let ((zen/theme-file (expand-file-name (car case) zen-test/root)))
      (makunbound 'bark-palette)
      (load (expand-file-name "themes/bark-theme.el" zen-test/root) nil t)
      (should (eq (cdr case) (and (bark-light-p) t))))))

(ert-deftest zen-theme-extras-draw-no-boxes ()
  "They are opaque, and showed as dark frames in a translucent window."
  (let (set)
    (cl-letf (((symbol-function 'face-background) (lambda (&rest _) "#101010"))
              ((symbol-function 'face-foreground) (lambda (&rest _) "#d0d0d0"))
              ((symbol-function 'custom-theme-set-faces)
               (lambda (_theme &rest faces) (setq set (append faces set)))))
      (zen/theme-extras))
    (should (assq 'zen/tab-current set))
    (dolist (face '(mode-line-active header-line tab-bar tab-bar-tab))
      (let ((spec (cadr (car (cadr (assq face set))))))
        ;; The band is darker than the page, and the path belongs to the page.
        (should (eq (eq face 'header-line) (equal "#101010" (plist-get spec :background))))
        (should (plist-member spec :box))
        (should-not (plist-get spec :box))))))
