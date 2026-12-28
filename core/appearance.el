;;; appearance.el -*- lexical-binding: t; -*-
;; Generated from appearance.org -- do not edit.

(use-package nerd-icons
  :ensure t
  :defer t
  :custom
  (nerd-icons-scale-factor 0.9)
  (nerd-icons-default-adjust 0.15))

(use-package doom-modeline
  :ensure t
  :custom
  (doom-modeline-height 28)
  (doom-modeline-bar-width 2)
  (doom-modeline-modal-icon nil) ; The Meow state is a plain colored letter.
  (meow-replace-state-name-list
   '((normal . "N") (insert . "I") (motion . "M") (keypad . "K") (beacon . "B")))
  (doom-modeline-buffer-file-name-style 'file-name)
  (doom-modeline-major-mode-color-icon nil)
  (doom-modeline-buffer-encoding nil)
  (doom-modeline-env-version nil)
  (doom-modeline-percent-position nil)
  (doom-modeline-workspace-name nil)
  (doom-modeline-check 'simple)
  (doom-modeline-vcs-max-length 20)
  :config
  (column-number-mode 1)
  ;; Keep the built-in layouts for Dired, Magit and other special buffers.
  (doom-modeline-def-modeline 'main
    '(bar window-state modals matches buffer-info remote-host selection-info)
    '(compilation debug process vcs check major-mode buffer-position))
  ;; Its own dashboard line would come back over the hidden one.
  (setq doom-modeline-mode-alist (assq-delete-all 'dashboard-mode doom-modeline-mode-alist))
  (doom-modeline-mode 1))

;; Popups, the dashboard and Agent Shell do not need a mode line.
(use-package hide-mode-line
  :ensure t
  :hook ((dashboard-mode . hide-mode-line-mode)
         (agent-shell-mode . hide-mode-line-mode)
         (popper-open-popup . hide-mode-line-mode))
  :config
  (defun zen/show-mode-line (&optional buffer)
    "Show the mode line of BUFFER again once it stops being a popup."
    (with-current-buffer (or buffer (current-buffer))
      (hide-mode-line-mode -1)))
  (with-eval-after-load 'popper
    (advice-add 'popper-raise-popup :after #'zen/show-mode-line)))

(use-package spacious-padding
  :ensure t
  :demand t
  :custom
  (spacious-padding-widths
   '( :internal-border-width 12
      :header-line-width 4
      :mode-line-width 3
      :tab-width 4
      :right-divider-width 1
      :fringe-width 8))
  :config
  (spacious-padding-mode 1))

(require 'color)
(require 'filenotify)

(defvar zen/palette-watch nil "Active file watch, if any.")
(defvar zen/palette-timer nil "Pending theme reload, if any.")

(defun zen/mix (color base amount)
  "Mix AMOUNT (0 to 1) of COLOR into BASE; return a hex color."
  (let ((a (color-name-to-rgb color))
        (b (color-name-to-rgb base)))
    (if (and a b)
        (apply #'color-rgb-to-hex
               (append (cl-mapcar (lambda (x y) (+ (* amount x) (* (- 1 amount) y))) a b)
                       '(2)))
      base)))

;; Named, so that a new palette also colors a dashboard already open.
(dolist (face '(zen/banner-1 zen/banner-2 zen/banner-3 zen/banner-4 zen/banner-5
                zen/banner-text zen/banner-shadow zen/banner-shade))
  (custom-declare-face face '((t)) "Lettering of the dashboard." :group 'faces))

(defun zen/banner-faces (green bg)
  "Return the settings of the lettering, mixed from GREEN and the background BG."
  (append
   (cl-mapcar (lambda (face color) `(,face ((t (:foreground ,color :background ,color)))))
              '(zen/banner-1 zen/banner-2 zen/banner-3 zen/banner-4 zen/banner-5)
              (list (zen/mix "#ffffff" green 0.55) (zen/mix "#ffffff" green 0.28) green
                    (zen/mix green bg 0.8) (zen/mix green bg 0.64)))
   (let ((shadow (zen/mix green bg 0.28)))
     `((zen/banner-text ((t (:foreground ,green))))
       (zen/banner-shadow ((t (:foreground ,shadow))))
       (zen/banner-shade ((t (:foreground ,shadow :background ,shadow))))))))

(defun zen/theme-extras (&rest _)
  "Color what the theme does not cover."
  (let ((bg (face-background 'default nil t))
        (fg (face-foreground 'default nil t)))
    (when (and (color-name-to-rgb bg) (color-name-to-rgb fg))
      (let* ((dim-bg (zen/mix "#000000" bg 0.3))
             (accent (face-foreground 'font-lock-function-name-face nil t))
             (copper (face-foreground 'font-lock-constant-face nil t))
             (sage (face-foreground 'font-lock-string-face nil t))
             (panel (zen/mix fg bg 0.05))
             (edge (zen/mix accent bg 0.42))
             (selection (zen/mix accent bg 0.24))
             (quiet (zen/mix fg bg 0.62)))
        (apply #'custom-theme-set-faces 'user (zen/banner-faces sage bg))
        (custom-theme-set-faces
         'user
         ;; Keep the gutter quiet except at the insertion point.
         `(line-number ((t (:foreground ,quiet))))
         `(window-divider ((t (:foreground ,(zen/mix fg bg 0.18)))))
         `(line-number-current-line ((t (:foreground ,accent :weight bold))))
         `(tab-bar-tab ((t (:foreground ,fg :weight bold :overline ,accent))))
         `(tab-bar-tab-inactive ((t (:foreground ,quiet :overline nil))))
         ;; The theme gives the extension the color of plain text.
         `(diredfl-file-suffix ((t (:foreground ,sage))))
         ;; Agenda: big titles, and a color only for what is late or due.
         `(org-agenda-structure ((t (:foreground ,accent :weight bold :height 1.25))))
         `(org-agenda-date-today ((t (:foreground ,quiet :weight normal :underline nil))))
         `(org-agenda-date-weekend-today ((t (:foreground ,quiet :weight normal :underline nil))))
         `(org-scheduled-previously ((t (:foreground ,copper))))
         `(org-scheduled-today ((t (:foreground ,fg))))
         `(org-scheduled ((t (:foreground ,fg))))
         `(org-time-grid ((t (:foreground ,(zen/mix fg bg 0.3)))))
         `(ibuffer-filter-group-name ((t (:foreground ,accent :weight bold))))
         `(doom-modeline-bar ((t (:background ,copper))))
         `(doom-modeline-bar-inactive ((t (:background ,panel))))
         `(doom-modeline-buffer-modified ((t (:foreground ,copper :weight bold))))
         ;; Agent Shell: separate user input, tool activity and Markdown.
         `(agent-shell-model ((t (:foreground ,copper :weight bold))))
         `(agent-shell-buffer-name ((t (:foreground ,accent :weight bold))))
         `(agent-shell-prompt ((t (:foreground ,sage :weight bold))))
         `(agent-shell-input ((t (:foreground ,fg :weight medium))))
         `(agent-shell-section-heading ((t (:foreground ,accent :weight bold))))
         `(agent-shell-section-annotation ((t (:foreground ,quiet))))
         `(agent-shell-secondary ((t (:foreground ,quiet))))
         `(agent-shell-markdown-header-1 ((t (:foreground ,copper :weight bold :height 1.12))))
         `(agent-shell-markdown-header-2 ((t (:foreground ,sage :weight bold :height 1.06))))
         `(agent-shell-markdown-header-3 ((t (:foreground ,accent :weight bold))))
         `(agent-shell-markdown-inline-code ((t (:foreground ,sage :background ,panel :inherit fixed-pitch))))
         `(agent-shell-markdown-source-block ((t (:background ,panel :extend t :inherit fixed-pitch))))
         `(agent-shell-markdown-source-block-language ((t (:foreground ,copper :weight bold))))
         `(dashboard-banner-logo-title ((t (:foreground ,fg :weight light :height 1.5))))
         `(dashboard-heading ((t (:foreground ,accent :weight bold :height 1.1))))
         `(dashboard-items-face ((t (:weight medium)))) ; A font here would hide the icons.
         `(dashboard-navigator ((t (:foreground ,fg :background ,panel :weight medium
                                    :box (:line-width (10 . 5) :color ,panel)))))
         ;; Both completion menus use the same surface and selection.
         `(minibuffer-prompt ((t (:foreground ,accent :weight bold))))
         `(vertico-current ((t (:background ,selection :extend t))))
         `(corfu-default ((t (:background ,panel :foreground ,fg :inherit fixed-pitch))))
         `(corfu-current ((t (:background ,selection :foreground ,fg))))
         `(corfu-border ((t (:background ,edge))))
         `(corfu-bar ((t (:background ,accent))))
         `(auto-dim-other-buffers ((t (:background ,dim-bg :foreground ,(zen/mix fg bg 0.7)))))
         `(auto-dim-other-buffers-hide ((t (:background ,dim-bg :foreground ,dim-bg))))
         `(vertico-posframe ((t (:inherit default :background ,panel))))
         `(vertico-posframe-border ((t (:background ,edge))))
         `(vertico-posframe-border-2 ((t (:background ,edge))))
         `(vertico-posframe-border-3 ((t (:background ,edge))))
         `(vertico-posframe-border-4 ((t (:background ,edge))))
         `(vertico-posframe-border-fallback ((t (:background ,edge)))))))))
(zen/theme-extras)
(add-hook 'enable-theme-functions #'zen/theme-extras)

(defun zen/reload-theme ()
  "Load the Bark theme again, keeping the current one if the palette is broken."
  (interactive)
  (setq zen/palette-timer nil)
  (condition-case err
      (progn
        ;; Fails early on a half-written file.
        (with-temp-buffer
          (insert-file-contents zen/palette-file)
          (json-parse-buffer :object-type 'alist))
        (load-theme 'bark t)
        (when (fboundp 'doom-modeline-refresh-bars)
          (doom-modeline-refresh-bars)))
    (error (message "Palette not applied: %s" (error-message-string err)))))

(defun zen/palette-changed (event)
  "Schedule a theme reload when EVENT is about the palette."
  (when (seq-some (lambda (file)
                    (and (stringp file)
                         (equal (file-name-nondirectory file)
                                (file-name-nondirectory zen/palette-file))))
                  (cddr event))
    (when (timerp zen/palette-timer) (cancel-timer zen/palette-timer))
    (setq zen/palette-timer (run-with-timer 0.3 nil #'zen/reload-theme))))

(defun zen/watch-palette ()
  "Watch the palette; its directory survives the file being replaced."
  (when zen/palette-watch (file-notify-rm-watch zen/palette-watch))
  (setq zen/palette-watch
        (when (and zen/palette-file (file-exists-p zen/palette-file))
          (file-notify-add-watch (file-name-directory zen/palette-file)
                                 '(change) #'zen/palette-changed))))
(zen/watch-palette)

(defun zen/launcher-size (buffer)
  "Fit the launcher to its parent frame, leaving room around the edges."
  (let* ((cols (frame-width))
         (width (max 1 (min 104 (- cols 8) (max 56 (round (* cols 0.55))))))
         (rows (buffer-local-value 'vertico-count buffer))
         (height (min (1+ rows) (max 2 (- (frame-height) 4)))))
    (list :width width :min-width width :min-height height :height height)))

(use-package vertico-posframe
  :ensure t
  :after vertico
  :demand t
  :custom
  (vertico-posframe-border-width 1)
  (vertico-posframe-size-function #'zen/launcher-size)
  (vertico-posframe-parameters '((left-fringe . 12) (right-fringe . 12)))
  :config
  (require 'vertico-multiform)
  (setq vertico-multiform-commands
        '((consult-line (:not posframe))
          (consult-line-multi (:not posframe))
          (consult-ripgrep (:not posframe))
          (zen/search-here (:not posframe))
          (vertico-repeat (:not posframe))
          (consult-git-grep (:not posframe))
          (zen/search-todos (:not posframe))
          (zen/search-notes (:not posframe))
          (consult-eglot-symbols (:not posframe))
          (consult-imenu (:not posframe))
          (consult-imenu-multi (:not posframe))
          (consult-outline (:not posframe))
          (consult-mark (:not posframe))
          (consult-global-mark (:not posframe))
          (consult-goto-line (:not posframe))
          (consult-flymake (:not posframe))
          (consult-yank-pop (:not posframe))
          (consult-theme (:not posframe))
          (consult-xref (:not posframe))
          (xref-find-definitions (:not posframe))
          (xref-find-references (:not posframe))
          (jinx-correct (:not posframe) grid (vertico-grid-annotate . 20)
                        (vertico-count . 4))
          (jinx-correct-all (:not posframe) grid (vertico-grid-annotate . 20)
                            (vertico-count . 4))
          (t posframe (vertico-count . 12))))
  (vertico-multiform-mode 1))

(use-package auto-dim-other-buffers
  :ensure t
  :demand t
  :custom
  (auto-dim-other-buffers-dim-on-focus-out nil)
  (auto-dim-other-buffers-dim-on-switch-to-minibuffer nil)
  ;; The tour is read from another window.
  (auto-dim-other-buffers-never-dim-buffer-functions
   (list (lambda (buffer) (equal (buffer-name buffer) "*Zenmacs tutor*"))))
  :config
  (auto-dim-other-buffers-mode 1))

(use-package winpulse
  :ensure t
  :demand t
  :custom
  (winpulse-brightness 20)       ; How far the background moves, from 0 to 255.
  (winpulse-duration 0.4)
  (winpulse-step-interval 0.025) ; Short steps, for a smooth fade.
  (winpulse-ignore-minibuffer-focus t)
  ;; The floating terminal already stands out when it opens.
  (winpulse-excluded-buffer-patterns '("\\` \\*Minibuf-" "\\`\\*float-terminal\\*"))
  :config
  (defun zen/winpulse-cleanup (window)
    "Remove the flash of WINDOW, even if it is closed or changed buffers."
    (let ((timer (window-parameter window 'winpulse--timer))
          (cookie (window-parameter window 'winpulse--cookie)))
      (when (timerp timer) (cancel-timer timer))
      (when cookie
        (dolist (buffer (buffer-list))
          (with-current-buffer buffer (face-remap-remove-relative cookie))))
      (dolist (parameter '(winpulse--active winpulse--timer winpulse--cookie))
        (set-window-parameter window parameter nil))
      ;; With other remaps in the buffer, removing one does not redraw it.
      (when (window-live-p window) (force-window-update window))))

  (defun zen/winpulse-expire (window)
    "Make sure the flash of WINDOW ends, even if its animation stops halfway.
Swapping windows drops their parameters, and with them the timer: left alone,
it would redraw the window forever."
    (when-let* ((timer (window-parameter window 'winpulse--timer))
                (buffer (window-buffer window)))
      (run-at-time (+ winpulse-duration 0.2) nil
                   (lambda ()
                     (cancel-timer timer)
                     (when (memq (window-parameter window 'winpulse--timer)
                                 (list timer nil))
                       (zen/winpulse-cleanup window)
                       (zen/winpulse-forget buffer))))))

  (defun zen/winpulse-forget (buffer)
    "Remove the flashes left in BUFFER by windows that lost track of them."
    (when (buffer-live-p buffer)
      (with-current-buffer buffer
        (dolist (spec (cdr (assq 'default face-remapping-alist)))
          (when (equal (car-safe (cdr-safe spec)) '(:window winpulse--active t))
            (face-remap-remove-relative (cons 'default spec)))))))

  (advice-add 'winpulse--cleanup-window :override #'zen/winpulse-cleanup)
  (advice-add 'winpulse-window :after #'zen/winpulse-expire)
  (when zen/flash-windows (winpulse-mode 1)))

(defun zen/tab-name ()
  "Name a tab after its project, or its buffer outside projects."
  (let ((buffer (window-buffer (or (minibuffer-selected-window) (selected-window)))))
    (with-current-buffer buffer
      (if-let* (((not (file-remote-p default-directory)))
                (project (project-current)))
          (project-name project)
        (buffer-name buffer)))))

(defun zen/tab-format (tab _index)
  "Format TAB with some padding and no buttons."
  (propertize (concat "  " (alist-get 'name tab) "  ")
              'face (funcall tab-bar-tab-face-function tab)))

(setq tab-bar-show 1
      tab-bar-close-button-show nil
      tab-bar-new-tab-choice "*scratch*"
      tab-bar-tab-name-function #'zen/tab-name
      tab-bar-tab-name-format-function #'zen/tab-format
      tab-bar-format '(tab-bar-format-tabs tab-bar-separator))

(use-package pixel-scroll
  :ensure nil
  :demand t
  :custom
  (pixel-scroll-precision-interpolate-page t)
  (pixel-scroll-precision-interpolation-total-time 0.15) ; Length of the glide.
  (pixel-scroll-precision-interpolation-between-scroll 0.005)
  :config
  (defvar zen/scroll-lines 4
    "Lines moved by each step of the mouse wheel.")

  (defun zen/smooth-scroll (event)
    "Scroll by wheel EVENT, animating the steps of a plain mouse wheel."
    (interactive "e")
    (let* ((window (mwheel-event-window event))
           (window (if (framep window) (frame-selected-window window) window))
           (origin (selected-window))
           (line (frame-char-height (window-frame window)))
           (pixels (cdr-safe (nth 4 event))))
      (with-selected-window window
        (condition-case err
            (if (and pixels (< (abs pixels) (* 1.5 line)))
                (let ((delta (round pixels)))
                  (cond ((< delta 0) (pixel-scroll-precision-scroll-down (- delta)))
                        ((> delta 0) (pixel-scroll-precision-scroll-up delta))))
              (pixel-scroll-precision-interpolate
               (* (if (eq (event-basic-type event) 'wheel-down) -1 1)
                  zen/scroll-lines line)
               origin 1.0))
          ((beginning-of-buffer end-of-buffer)
           (message "%s" (error-message-string err)))))))
  (put 'zen/smooth-scroll 'scroll-command t)

  (pixel-scroll-precision-mode 1)
  (keymap-set pixel-scroll-precision-mode-map
              "<remap> <pixel-scroll-precision>" #'zen/smooth-scroll))

(set-face-attribute 'fixed-pitch nil :family zen/font-family)
(set-face-attribute 'fixed-pitch-serif nil :family zen/font-family)
(set-face-attribute 'variable-pitch nil :family zen/prose-font :height 1.0)

(use-package diredfl
  :ensure t
  :hook (dired-mode . diredfl-mode))

(use-package nerd-icons-dired
  :ensure t
  :hook (dired-mode . nerd-icons-dired-mode))

(use-package hl-todo
  :ensure t
  :demand t
  :custom
  (hl-todo-keyword-faces
   '(("TODO" . warning)
     ("FIXME" . error)
     ("BUG" . error)
     ("HACK" . font-lock-constant-face)
     ("XXX" . font-lock-constant-face)
     ("NOTE" . success)))
  :config
  (global-hl-todo-mode 1))

(defun zen/search-todos ()
  "Search the project for the keywords highlighted by `hl-todo'."
  (interactive)
  (let ((case-fold-search nil))
    (consult-ripgrep nil "\\(TODO\\|FIXME\\|BUG\\|HACK\\|XXX\\|NOTE\\):")))

(defface zen/pulse-jump '((t :extend t)) "Glow after a jump.")
(defface zen/pulse-copy '((t :extend t)) "Glow over copied text.")
(defface zen/pulse-paste '((t :extend t)) "Glow over pasted text.")

(defvar zen/pulse-strength 0.35
  "How much of the accent color goes into a pulse, from 0 to 1.")

(defvar zen/pulse-quiet-time 0.5
  "Seconds without jumps needed before another jump may glow.")

(defun zen/pulse-set-colors (&rest _)
  "Mix the pulse colors from the current theme."
  (when-let* ((base (color-name-to-rgb (face-background 'default nil t))))
    (pcase-dolist (`(,face . ,source) '((zen/pulse-jump . warning)
                                        (zen/pulse-copy . font-lock-function-name-face)
                                        (zen/pulse-paste . font-lock-string-face)))
      (when-let* ((accent (color-name-to-rgb (face-foreground source nil t)))
                  (mix (cl-mapcar (lambda (x y)
                                    (+ (* zen/pulse-strength x)
                                       (* (- 1 zen/pulse-strength) y)))
                                  accent base)))
        (set-face-background face (apply #'color-rgb-to-hex (append mix '(2))))))))

(defvar zen/pulse-last-time 0
  "Time of the last jump, whether or not it glowed.")

(defvar zen/pulse-in-buffer t
  "Whether jumps may glow; set it to nil in buffers that redraw themselves.")

(defun zen/pulse-allow-p (_locus face)
  "Return nil when FACE marks a jump that follows another one too closely."
  (or (not (eq face 'zen/pulse-jump))
      (let ((elapsed (- (float-time) zen/pulse-last-time)))
        (setq zen/pulse-last-time (float-time))
        (and zen/pulse-in-buffer (> elapsed zen/pulse-quiet-time)))))

(defvar zen/pulse-jump-commands
  '(xref-find-definitions xref-find-references xref-go-back xref-go-forward
    next-error previous-error bookmark-jump
    diff-hl-next-hunk diff-hl-previous-hunk
    flymake-goto-next-error flymake-goto-prev-error)
  "Commands that glow wherever they land, even in another buffer.")

(defvar zen/pulse-quiet-commands
  '(scroll-up-command scroll-down-command recenter-top-bottom
    pixel-scroll-interpolate-up pixel-scroll-interpolate-down)
  "Commands that never glow, because the text moves along with the cursor.")

(defvar zen/pulse-before nil
  "Where the cursor was before the command, and what was on the screen.")

(defun zen/pulse-remember ()
  "Take note of the cursor and the screen before a command."
  ;; Keys typed in the minibuffer belong to the command that opened it.
  (unless (minibufferp)
    (setq zen/pulse-before
          (list :window (selected-window) :windows (window-list nil 'no-minibuffer)
                :buffer (current-buffer) :tick (buffer-chars-modified-tick)
                :point (point) :start (window-start) :end (window-end)))))

(defun zen/pulse-far-p (from to)
  "Return non-nil if FROM and TO are half a window or more apart."
  (save-excursion
    (goto-char (min from to))
    (and (zerop (forward-line (max 10 (/ (window-body-height) 2))))
         (<= (point) (max from to)))))

(defun zen/pulse-lost-p (before)
  "Return non-nil if the eye may have lost the cursor since BEFORE."
  (let ((from (plist-get before :point)))
    (cond
     ((or (memq this-command zen/pulse-quiet-commands)
          (mouse-event-p last-command-event))
      nil)
     ;; The dimming shows the window; the line only matters after a jump, and new
     ;; windows, such as popups, already draw attention by themselves.
     ((not (eq (selected-window) (plist-get before :window)))
      (and (memq this-command zen/pulse-jump-commands)
           (memq (selected-window) (plist-get before :windows))))
     ((memq this-command zen/pulse-jump-commands)
      (not (and (eq (current-buffer) (plist-get before :buffer)) (= (point) from))))
     (t
      (and (eq (current-buffer) (plist-get before :buffer))
           (= (buffer-chars-modified-tick) (plist-get before :tick))
           (not (region-active-p))
           (not (<= (plist-get before :start) (point) (plist-get before :end)))
           (zen/pulse-far-p from (point)))))))

(defun zen/pulse-search-result ()
  "Glow on the result chosen in Consult, but not on its previews."
  (unless (active-minibuffer-window) (pulsar-pulse-line)))

(defun zen/pulse-after-command ()
  "Glow on the current line if the last command may have hidden the cursor."
  (unless (minibufferp)
    (let ((before zen/pulse-before))
      (setq zen/pulse-before nil)
      (when (and before pulsar-mode (zen/pulse-lost-p before))
        (pulsar-pulse-line)))))

;; Meow drops the selection before Pulsar looks at it, so copying is handled
;; here, where the exact text is known.
(defun zen/pulse-copied (beg end &rest _)
  "Pulse the text between BEG and END after copying it."
  (when (and pulsar-mode beg end (/= beg end))
    (pulsar--create-pulse (cons (min beg end) (max beg end)) 'zen/pulse-copy)))

(use-package pulsar
  :ensure t
  :demand t
  :custom
  (pulsar-face 'zen/pulse-jump)
  (pulsar-region-face 'zen/pulse-copy)
  (pulsar-region-change-face 'zen/pulse-paste)
  (pulsar-pulse-region-functions '(yank yank-pop meow-yank meow-yank-pop
                                   consult-yank-pop))
  (pulsar-pulse-on-window-change nil) ; `zen/pulse-lost-p' decides about the jumps.
  (pulsar-pulse-functions nil)
  ;; Looking for aliases of the commands above reads every symbol, some 70 ms for
  ;; each file opened, and finds none.
  (pulsar-resolve-pulse-function-aliases nil)
  (pulsar-iterations 16)
  (pulsar-delay 0.025)
  :config
  (require 'color)
  (zen/pulse-set-colors)
  (add-hook 'enable-theme-functions #'zen/pulse-set-colors)
  (setq copy-region-blink-delay 0) ; The glow replaces the one second cursor blink.
  (advice-add 'kill-ring-save :after #'zen/pulse-copied)
  (advice-add 'pulsar--create-pulse :before-while #'zen/pulse-allow-p)
  (add-hook 'consult-after-jump-hook #'zen/pulse-search-result)
  (add-hook 'pre-command-hook #'zen/pulse-remember)
  (add-hook 'post-command-hook #'zen/pulse-after-command)
  (pulsar-global-mode 1))

(use-package indent-bars
  :ensure t
  :custom
  (indent-bars-pattern ".")
  (indent-bars-width-frac 0.1)
  (indent-bars-pad-frac 0.1)
  (indent-bars-color '(shadow :blend 0.25))
  (indent-bars-color-by-depth nil)
  (indent-bars-highlight-current-depth '(:blend 0.8))
  (indent-bars-treesit-support t)
  :commands indent-bars-mode)

(use-package rainbow-delimiters
  :ensure t
  :hook (prog-mode . rainbow-delimiters-mode))

(use-package colorful-mode
  :ensure t
  :custom
  (colorful-use-indicator t) ; A dot next to the color; the text stays readable.
  :hook ((prog-mode conf-mode) . colorful-mode))

(use-package breadcrumb
  :ensure t
  :demand t
  :config
  ;; Finding the current function costs some 30 ms in long files and happened on
  ;; every key.  Keep the last answer and look again after a short pause.
  (defvar-local zen/breadcrumb-cache nil "Last path shown at the top.")
  (defvar-local zen/breadcrumb-state nil "What the last path was computed from.")
  (defvar zen/breadcrumb-timer nil "Pending update of the path.")

  (defun zen/breadcrumb-state ()
    "Return everything the path depends on."
    (list (point) (buffer-chars-modified-tick) (window-width)
          buffer-file-name imenu--index-alist))

  (defun zen/breadcrumb-update (buffer compute)
    "Ask COMPUTE for the path of BUFFER again and show it."
    (setq zen/breadcrumb-timer nil)
    (when-let* (((buffer-live-p buffer))
                (window (get-buffer-window buffer)))
      (with-selected-window window
        (setq zen/breadcrumb-state (zen/breadcrumb-state)
              zen/breadcrumb-cache (funcall compute))
        (force-mode-line-update))))

  (defun zen/breadcrumb-lazily (compute)
    "Return the last path and have COMPUTE look for the new one when idle."
    (unless zen/breadcrumb-cache
      (setq zen/breadcrumb-state (zen/breadcrumb-state)
            zen/breadcrumb-cache (funcall compute)))
    ;; Every timer redraws this line, and one made while idle runs at once: asking
    ;; again with nothing new would never end.
    (when (and (mode-line-window-selected-p)
               (not (cl-every #'eql zen/breadcrumb-state (zen/breadcrumb-state))))
      (when (timerp zen/breadcrumb-timer) (cancel-timer zen/breadcrumb-timer))
      (setq zen/breadcrumb-timer
            (run-with-idle-timer 0.25 nil #'zen/breadcrumb-update
                                 (current-buffer) compute)))
    zen/breadcrumb-cache)

  ;; A second after each edit, Breadcrumb also lists every definition again: up to
  ;; 160 ms in long files, felt when typing resumes right then.
  (defun zen/breadcrumb-yield (make &rest args)
    "Call MAKE with ARGS, but let any key interrupt it in background updates."
    (if (not (and non-essential (not (minibufferp))))
        (apply make args)
      (let ((result (while-no-input (list (apply make args)))))
        (if (consp result)
            (car result)
          (setq breadcrumb--last-update-tick 0) ; Try again on the next pause.
          nil))))

  (advice-add 'imenu--make-index-alist :around #'zen/breadcrumb-yield)
  (advice-add 'breadcrumb--header-line :around #'zen/breadcrumb-lazily)
  (breadcrumb-mode 1))

(use-package ligature
  :ensure t
  :demand t
  :config
  (ligature-set-ligatures
   'prog-mode
   '("<---" "<--" "<<-" "<-" "->" "-->" "--->" "<->" "<-->" "<--->" "<---->"
     "<!--" "<==" "<===" "<=" "=>" "=>>" "==>" "===>" ">=" "<=>" "<==>"
     "<===>" "<====>" "<~~" "<~" "~>" "~~>" "::" ":::" "==" "!=" "===" "!=="
     ":=" ":-" ":+" "<*" "<*>" "*>" "<|" "<|>" "|>" "+:" "-:" "=:" "<******>"
     "++" "+++"))
  (global-ligature-mode 1))

(use-package olivetti
  :ensure t
  :hook (org-mode . olivetti-mode)
  :custom
  (olivetti-body-width 100)
  :config
  ;; It takes four keys of Org, such as the one that creates a table.
  (setcdr olivetti-mode-map nil))

(use-package dashboard
  :ensure t
  :demand t
  :preface
  (defconst zen/dashboard-columns (concat "%s" (propertize " " 'zen/gap t) "%s")
    "Format of an item; the gap is widened to align the second column.")

  (defun zen/dashboard-banner ()
    "Set Zenmacs in block letters with a darker inline shadow."
    (insert "\n")
    (let ((start (point))
          (file (locate-user-emacs-file "banner.txt")))
      (if (and (>= (window-body-width) 69) (file-readable-p file)
               (cl-every #'char-displayable-p '(?█ ?▄ ?▀ ?▓)))
          (progn
            (forward-char (cadr (insert-file-contents file)))
            (save-excursion
              (goto-char start)
              (dotimes (row 5)
                (while (re-search-forward "█+" (pos-eol) t)
                  ;; Fill the whole cell, including any gaps between font rows.
                  (put-text-property (match-beginning 0) (point) 'face
                                     (intern (format "zen/banner-%d" (1+ row)))))
                (forward-line 1))
              (goto-char start)
              (while (re-search-forward "▓+" nil t)
                (put-text-property (match-beginning 0) (point) 'face 'zen/banner-shade))
              ;; Reverse upper blocks for lower halves so the shadow reaches
              ;; the bottom edge without relying on underline placement.
              (when (display-graphic-p)
                (goto-char start)
                (while (re-search-forward "[▀▄]" nil t)
                  (let ((lower (eq (char-before) ?▄)))
                    (when lower (subst-char-in-region (1- (point)) (point) ?▄ ?▀))
                    (put-text-property (1- (point)) (point) 'face
                                       `(:overline t :inverse-video ,lower)))))))
        (insert (propertize "Z E N M A C S\n" 'face '(:inherit zen/banner-text :weight bold))))
      (dashboard-center-text start (point))
      (add-face-text-property start (point) '(zen/banner-shadow fixed-pitch) t)
      (add-text-properties start (point) '(cursor-intangible t inhibit-isearch t)))
    (insert "\n"))

  (defun zen/dashboard-prepare ()
    "Refresh the date and the buttons, and leave out an empty bookmark list."
    (require 'bookmark)
    ;; A tour left halfway keeps its folder; it is not a project of anyone.
    (let ((inhibit-message t))
      (dolist (root (project-known-project-roots))
        (when (zen/state-file-p root) (project-forget-project root))))
    (let ((recentf-list nil)) ; Reading the bookmarks is not a visit.
      (bookmark-maybe-load-default-file))
    (setq dashboard-items `((recents . 8) (projects . 5)
                            ,@(when bookmark-alist '((bookmarks . 5))))
          dashboard-banner-logo-title
          (let ((system-time-locale "C")) (format-time-string "%A, %-d %B"))
          dashboard-navigator-buttons
          (list (mapcar
                 (lambda (button)
                   (pcase-let ((`(,icon ,title ,help ,command) button))
                     (list (nerd-icons-octicon icon) title help
                           (lambda (&rest _) (call-interactively command))
                           'dashboard-navigator "" "   ")))
                 `(,@(unless (file-exists-p (locate-user-emacs-file "var/tutor-done"))
                       '(("nf-oct-mortar_board" "Tour" "Learn Zenmacs by using it" zen/tutor)))
                   ("nf-oct-file" "Open" "Find a file" find-file)
                   ("nf-oct-rocket" "Projects" "Choose a project" project-switch-project)
                   ,@(when (fboundp 'zen/agenda)
                       '(("nf-oct-calendar" "Agenda" "Open the agenda" zen/agenda)))
                   ("nf-oct-gear" "Config" "Edit the personal settings" zen/open-config))))))

  (defun zen/dashboard-folder (shorten path type)
    "Call SHORTEN with the folder that holds PATH, of section TYPE, in a quiet color."
    (propertize (funcall shorten
                         (or (file-name-directory (directory-file-name path)) path) type)
                'face 'shadow))

  (defun zen/dashboard-highlight-range ()
    "Highlight the item without its centering padding or newline."
    (save-excursion
      (beginning-of-line)
      (skip-chars-forward " \t" (line-end-position))
      (unless (eolp) (cons (point) (line-end-position)))))

  (defun zen/dashboard-width (start end)
    "Return the width in pixels of the text from START to END."
    (let ((text (buffer-substring start end)))
      (remove-text-properties 0 (length text) '(line-prefix nil indent-prefix nil) text)
      (string-pixel-width text (current-buffer))))

  (defun zen/dashboard-align ()
    "Center each line above the sections, and the sections as one block."
    (let ((sections (apply #'min (point-max)
                           (cl-loop for ov in (overlays-in (point-min) (point-max))
                                    ;; Erasing the buffer leaves empty ones behind.
                                    when (and (eq (overlay-get ov 'face) 'dashboard-heading)
                                              (< (overlay-start ov) (overlay-end ov)))
                                    collect (overlay-start ov))))
          (names 0) (folders 0) (gap 36) gaps)
      (cl-flet ((from-center (pixels) `(space :align-to (+ center (,pixels))))
                (indent (start end space)
                  (put-text-property start end 'line-prefix
                                     (propertize " " 'display space))))
        (save-excursion
          (goto-char sections)
          (setq sections (line-beginning-position))
          (goto-char (point-min))
          (while (< (point) sections)
            (let ((end (save-excursion (end-of-line)
                                       (skip-chars-backward " " (pos-bol)) (point))))
              ;; The banner centers itself.
              (unless (or (eolp) (get-text-property (point) 'cursor-intangible))
                (indent (point) end
                        (from-center (- (/ (zen/dashboard-width (point) end) 2))))))
            (forward-line 1))
          (while (not (eobp))
            (let* ((end (line-end-position))
                   (mark (text-property-any (point) end 'zen/gap t)))
              (setq names (max names (zen/dashboard-width (point) (or mark end))))
              (when mark
                (push mark gaps)
                (setq folders (max folders (zen/dashboard-width (1+ mark) end)))))
            (forward-line 1))
          (let ((left (- (/ (+ names gap folders) 2))))
            (indent sections (point-max) (from-center left))
            (dolist (mark gaps)
              (put-text-property mark (1+ mark) 'display
                                 (from-center (+ left names gap)))))))))

  (defun zen/dashboard-center-vertically (&optional window)
    "Share the free height of WINDOW above and below the dashboard."
    (when-let* ((window (or window (get-buffer-window)))
                ((eq (window-buffer window) (current-buffer))))
      (with-silent-modifications
        (let ((top (point-min)))
          (remove-text-properties top (1+ top) '(line-height nil display nil))
          (let ((free (/ (- (window-body-height window t)
                            (cdr (window-text-pixel-size window (point-min) (point-max))))
                         2)))
            (when (> free 0)
              (if (display-graphic-p (window-frame window))
                  (put-text-property top (1+ top) 'line-height
                                     (+ free (default-line-height)))
                (put-text-property top (1+ top) 'display
                                   (make-string (1+ free) ?\n)))))))))

  (defun zen/dashboard-setup ()
    "Set the type, align everything and wait on the latest file."
    (setq default-directory "~/")
    (setq-local hl-line-range-function #'zen/dashboard-highlight-range
                truncate-lines t
                overline-margin 0
                line-spacing nil) ; Keep the rows of the lettering together.
    (variable-pitch-mode 1)
    (let ((inhibit-read-only t))
      (when (display-graphic-p)
        (when-let* ((end (text-property-any (point-min) (point-max) 'cursor-intangible t)))
          (setq end (next-single-property-change end 'cursor-intangible nil (point-max)))
          (put-text-property end (point-max) 'line-spacing 0.2)))
      (zen/dashboard-align))
    (zen/dashboard-center-vertically)
    (add-hook 'window-size-change-functions #'zen/dashboard-center-vertically nil t)
    (when-let* ((item (text-property-any (point-min) (point-max) 'zen/gap t)))
      (goto-char item)
      (back-to-indentation)))

  :custom
  (dashboard-items '((recents . 8) (projects . 5) (bookmarks . 5)))
  (dashboard-item-names '(("Recent Files:" . "Recent files")
                          ("Projects:" . "Projects")
                          ("Bookmarks:" . "Bookmarks")))
  (dashboard-heading-shorcut-format (propertize "   %s" 'face 'shadow))
  (dashboard-projects-backend 'project-el)
  (dashboard-icon-type 'nerd-icons)
  (dashboard-display-icons-p t)
  (dashboard-set-heading-icons t)
  (dashboard-set-file-icons t)
  ;; Name first, then its folder in a second column.
  (dashboard-recentf-show-base t)
  (dashboard-projects-show-base t)
  (dashboard-bookmarks-show-base t)
  (dashboard-recentf-item-format zen/dashboard-columns)
  (dashboard-projects-item-format zen/dashboard-columns)
  (dashboard-bookmarks-item-format zen/dashboard-columns)
  (dashboard-path-style 'truncate-middle)
  (dashboard-path-max-length 48)
  (dashboard-startupify-list '(zen/dashboard-banner
                               dashboard-insert-banner-title
                               dashboard-insert-newline
                               dashboard-insert-navigator
                               dashboard-insert-items))
  (dashboard-center-content t)
  :hook ((dashboard-mode . zen/dashboard-setup)
         (dashboard-before-initialize . zen/dashboard-prepare))
  :config
  (advice-add 'dashboard-shorten-path :around #'zen/dashboard-folder)
  (when (length< command-line-args 2)
    (add-hook 'elpaca-after-init-hook #'dashboard-insert-startupify-lists)
    (add-hook 'elpaca-after-init-hook #'dashboard-initialize)
    (dashboard-setup-startup-hook)))
