;;; bark-theme.el --- Bark on top of Modus from Emacs 31 -*- lexical-binding: t; -*-

(eval-and-compile (require-theme 'modus-themes))

;; `zen/load-theme' says which palette.
(defvar bark-file (or (bound-and-true-p zen/theme-file) zen/palette-file) "Palette of the theme.")
(setq bark-file (or (bound-and-true-p zen/theme-file) zen/palette-file))

;; Each group starts with the color name in palette.json, followed by the
;; matching roles in Modus.  No mode or package is enabled here.
;; Hex by hand: before the first graphical frame, Emacs rounds named colors.
(defun bark-mix (color base amount)
  "Mix AMOUNT (0 to 1) of the hex COLOR into the hex BASE."
  (let ((channel (lambda (hex start) (string-to-number (substring hex start (+ start 2)) 16))))
    (concat "#" (mapconcat (lambda (start)
                             (format "%02x" (round (+ (* amount (funcall channel color start))
                                                      (* (- 1 amount) (funcall channel base start))))))
                           '(1 3 5)))))

(defconst bark-palette
  (let* ((data (with-temp-buffer
                 (insert-file-contents bark-file)
                 (json-parse-buffer :object-type 'alist)))
         (roles (alist-get 'roles data))
         (ansi (alist-get 'ansi data))
         (colors nil))
    ;; A palette may give every change the same background.  Then mix them from
    ;; the colors of the signs, so that added and removed lines differ.
    (let ((role (lambda (name) (alist-get name roles))))
      (when (equal (funcall role 'diff_add_bg) (funcall role 'diff_delete_bg))
        (dolist (name '(diff_add diff_change diff_delete))
          (setf (alist-get (intern (format "%s_bg" name)) roles)
                (bark-mix (funcall role name) (funcall role 'bg) 0.16))))
      ;; The words that changed inside a line.
      (dolist (name '(diff_add diff_change diff_delete))
        (setf (alist-get (intern (format "%s_word" name)) roles)
              (bark-mix (funcall role name) (funcall role 'bg) 0.36))))
    (dolist (group
             '((bg bg-main fringe bg-line-number-inactive bg-diff-context bg-tab-current)
               (fg fg-main variable variable-use)
               (outer bg-dim bg-mode-line-inactive bg-tab-bar)
               (line bg-hl-line bg-inactive bg-tab-other bg-line-number-active bg-prose-block-contents)
               (paper bg-mode-line-active bg-hover-secondary bg-paren-expression)
               (border border)
               (paper border-mode-line-active)
               (outer border-mode-line-inactive)
               (active fg-mode-line-active)
               (muted fg-dim fg-mode-line-inactive fg-space)
               (line_number fg-line-number-inactive)
               (cursor cursor fg-line-number-active)
               (visual bg-region bg-hover bg-search-lazy)
               (fg fg-region)
               (selected bg-active bg-completion bg-search-static)
               (selected_fg fg-search-lazy fg-search-static)
               (match bg-paren-match)
               (match_fg fg-paren-match)
               (current_search bg-search-current)
               (bg fg-search-current)
               ;; Classic syntax and Tree-sitter.
               (comment comment docstring)
               (keyword keyword)
               (function fnname fnname-call)
               (builtin builtin)
               (type type)
               (constant constant number)
               (member property)
               (preprocessor preprocessor)
               (string string fg-prose-code fg-prose-verbatim)
               (escape rx-backslash)
               (regexp rx-construct)
               (delimiter bracket delimiter punctuation)
               (operator operator)
               (link fg-link underline-link fg-link-symbolic underline-link-symbolic)
               (heading fg-heading-0)
               (markdown_h1 fg-heading-1)
               (markdown_h2 fg-heading-2)
               (markdown_h3 fg-heading-3)
               (markdown_h4 fg-heading-4)
               (markdown_h5 fg-heading-5)
               (markdown_h6 fg-heading-6 fg-heading-7 fg-heading-8)
               ;; Diagnostics, version control and diffs.
               (diagnostic_error err underline-err modeline-err fg-removed fg-removed-intense)
               (diagnostic_warn warning underline-warning modeline-warning)
               (diagnostic_info info modeline-info)
               (diagnostic_hint underline-note)
               (diff_add fg-added fg-added-intense bg-added-fringe)
               (diff_change fg-changed fg-changed-intense bg-changed-fringe)
               (diff_delete bg-removed-fringe)
               (diff_add_bg bg-added bg-added-faint bg-sage bg-green-subtle bg-green-nuanced)
               (diff_change_bg bg-changed bg-changed-faint bg-lavender bg-blue-subtle bg-blue-nuanced bg-cyan-subtle bg-cyan-nuanced)
               (diff_delete_bg bg-removed bg-removed-faint bg-clay bg-red-subtle bg-red-nuanced bg-space-err)
               (diff_add_word bg-added-refine)
               (diff_change_word bg-changed-refine)
               (diff_delete_word bg-removed-refine)
               (visual bg-ochre bg-yellow-subtle bg-magenta-subtle)
               (paper bg-yellow-nuanced bg-magenta-nuanced)
               (control rust maroon pink fg-clay)
               (copper gold fg-ochre)
               (green olive fg-sage)
               (blue fg-alt indigo fg-lavender)
               (teal slate)))
      (let ((hex (or (alist-get (car group) roles)
                     (error "Bark: missing color: %s" (car group)))))
        (dolist (key (cdr group)) (push (list key hex) colors))))
    ;; The same 16 ANSI colors as Foot, also in Shell and Eshell.
    (let ((i 0))
      (dolist (name '(black red green yellow blue magenta cyan white))
        (let ((normal (aref ansi i)) (bright (aref ansi (+ i 8))))
          (dolist (prefix '(fg-term bg-term))
            (push (list (intern (format "%s-%s" prefix name)) normal) colors)
            (push (list (intern (format "%s-%s-bright" prefix name)) bright) colors))
          (unless (memq name '(black white))
            (dolist (suffix '("" "-warmer" "-cooler" "-faint" "-intense"))
              (push (list (intern (concat (symbol-name name) suffix))
                          (if (member suffix '("-cooler" "-intense")) bright normal)) colors))
            (push (list (intern (format "bg-%s-intense" name)) (alist-get 'match roles)) colors)
            (push (list (intern (format "bg-graph-%s-0" name)) bright) colors)
            (push (list (intern (format "bg-graph-%s-1" name)) normal) colors)))
        (setq i (1+ i))))
    colors))

(defun bark-light-p ()
  "Return non-nil if the background of the palette is light."
  (let ((bg (cadr (assq 'bg-main bark-palette))))
    (> (apply #'+ (mapcar (lambda (start) (string-to-number (substring bg start (+ start 2)) 16))
                          '(1 3 5)))
       384)))

;; Extra faces, used once their packages load.
(defconst bark-faces
  '(`(zen/modeline-normal ((,c :background ,blue :foreground ,bg-main :weight bold)))
    `(zen/modeline-motion ((,c :background ,fg-dim :foreground ,bg-main :weight bold)))
    `(zen/modeline-insert ((,c :background ,green :foreground ,bg-main :weight bold)))
    `(zen/modeline-keypad ((,c :background ,yellow :foreground ,bg-main :weight bold)))
    `(zen/modeline-beacon ((,c :background ,magenta :foreground ,bg-main :weight bold)))
    `(meow-normal-cursor ((,c :background ,cursor)))
    `(meow-insert-cursor ((,c :background ,green)))
    `(meow-motion-cursor ((,c :background ,blue)))
    `(meow-keypad-cursor ((,c :background ,yellow)))
    `(meow-beacon-cursor ((,c :background ,magenta)))
    `(meow-indicator ((,c :foreground ,fg-mode-line-active :weight bold)))
    `(meow-position-highlight-number ((,c :foreground ,cyan :weight bold)))
    `(meow-position-highlight-reverse-number ((,c :foreground ,yellow :weight bold)))))

(modus-themes-theme 'bark 'bark "Bark — colors from `zen/palette-file'."
                    (if (bark-light-p) 'light 'dark)
                    (if (bark-light-p) 'modus-themes-operandi-palette
                      'modus-themes-vivendi-palette)
                    nil
                    'bark-palette 'bark-faces)

;;; bark-theme.el ends here
