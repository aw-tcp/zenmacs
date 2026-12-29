;;; base.el -*- lexical-binding: t; -*-
;; Generated from base.org -- do not edit.

(add-to-list 'custom-theme-load-path (locate-user-emacs-file "themes/"))
;; Read by the theme while it loads: code and tables stay monospaced inside
;; proportional text, and headings grow with their level.
(setq modus-themes-mixed-fonts t
      modus-themes-italic-constructs t ; Comments.
      modus-themes-bold-constructs t   ; Keywords.
      modus-themes-headings '((0 . (1.5)) (1 . (1.3)) (2 . (1.15)) (3 . (1.05))))
;; What the desktop prefers.  Emacs only knows it by itself in some systems.
(defvar zen/system-appearance nil "`dark' or `light', the last thing the desktop said, or nil.")
(defvar zen/theme-file nil "Palette in use, read by the Bark theme.")

(defun zen/portal-appearance (value)
  "Return the appearance in VALUE, as the desktop portal of Linux sends it."
  (pcase (car (flatten-list value)) (1 'dark) (2 'light)))

(defun zen/ask-appearance ()
  "Ask the desktop whether it is `dark' or `light', or return nil if it does not say."
  (or (bound-and-true-p toolkit-theme)
      (cond
       ((eq system-type 'darwin)
        ;; It fails when the setting is missing, which means light.
        (if (eq 0 (ignore-errors (call-process "defaults" nil nil nil "read" "-g"
                                               "AppleInterfaceStyle")))
            'dark 'light))
       ((and (getenv "DBUS_SESSION_BUS_ADDRESS") (require 'dbus nil t))
        (zen/portal-appearance
         (ignore-errors
           (dbus-call-method :session "org.freedesktop.portal.Desktop"
                             "/org/freedesktop/portal/desktop"
                             "org.freedesktop.portal.Settings" "Read" :timeout 300
                             "org.freedesktop.appearance" "color-scheme")))))))

(defun zen/light-version ()
  "Return the light palette that goes with `zen/palette-file', or nil.
One of the folder themes/ called NAME.json has it in NAME-light.json."
  (or zen/light-palette-file
      (when-let* ((file zen/palette-file)
                  ((file-equal-p (file-name-directory file) (locate-user-emacs-file "themes/")))
                  (light (concat (file-name-sans-extension file) "-light.json"))
                  ((file-exists-p light)))
        light)))

(defun zen/light-p ()
  "Return non-nil if the light colors are the ones to use now."
  (pcase zen/appearance
    ('light t)
    ('auto (and (eq zen/system-appearance 'light)
                ;; Another program may already change a palette that is not mine.
                (or (null zen/palette-file) (zen/light-version))))))

(defun zen/palette ()
  "Return the palette to use now, or nil for the Modus themes."
  (cond ((not (zen/light-p)) zen/palette-file)
        ((zen/light-version))
        (zen/palette-file (locate-user-emacs-file "themes/zen-light.json"))))

(defun zen/load-theme ()
  "Load the theme for the palette and the appearance of now."
  (let* ((plain (if (zen/light-p) 'modus-operandi 'modus-vivendi))
         (file (zen/palette))
         (theme (if (and file (file-readable-p file)) 'bark plain)))
    (setq zen/theme-file file)
    (condition-case err
        (load-theme theme t)
      (error
       (display-warning 'bark (format "Using the Modus themes: %s" (error-message-string err)))
       (load-theme (setq theme plain) t)))
    (dolist (other '(bark modus-operandi modus-vivendi))
      (when (and (not (eq other theme)) (custom-theme-enabled-p other))
        (disable-theme other)))))

(when (eq zen/appearance 'auto) (setq zen/system-appearance (zen/ask-appearance)))
(zen/load-theme)
(setq inhibit-startup-screen t
      initial-scratch-message nil
      use-short-answers t
      use-dialog-box nil
      use-file-dialog nil
      ring-bell-function #'ignore
      scroll-margin 0 ; Keep the margin from moving the window during pixel scrolling.
      scroll-conservatively 101
      mouse-wheel-progressive-speed nil)
(menu-bar-mode -1)
(blink-cursor-mode -1)
(global-hl-line-mode 1)
(context-menu-mode 1)

(setq-default cursor-in-non-selected-windows nil)

(setq inhibit-message-regexps
      '("\\`No event to add\\'" "\\`Added [0-9]+ events? for today\\'"
        "\\`Setting up indent for shell type " "\\`Indentation variables are now local"
        "\\`Indentation setup for shell type " "\\`Appointment reminders enabled"
        "\\`Preparing diary" "\\`Can.t guess python-indent-offset"
        "\\`Using vacuous schema\\'"))
(add-to-list 'set-message-functions #'inhibit-message)

(setq confirm-kill-processes nil
      confirm-nonexistent-file-or-buffer nil
      disabled-command-function nil       ; No command needs to be allowed first.
      async-shell-command-buffer 'new-buffer
      large-file-warning-threshold (* 100 1024 1024))
(remove-hook 'kill-buffer-query-functions #'process-kill-buffer-query-function)

(defun zen/save-silently (args)
  "Make the first of ARGS save every file without asking, for the commands that quit."
  (cons t (cdr args)))
(dolist (command '(save-buffers-kill-emacs save-buffers-kill-terminal))
  (advice-add command :filter-args #'zen/save-silently))

(defun zen/dired-quiet ()
  "Delete without asking in this folder, because the files go to the trash.
Those of another machine are gone for good, so there it still asks."
  (unless (file-remote-p default-directory)
    (setq-local dired-no-confirm '(delete compress uncompress)
                dired-recursive-deletes 'always)))
(add-hook 'dired-mode-hook #'zen/dired-quiet)

(keymap-global-set "<escape>" #'keyboard-escape-quit)
(keymap-global-set "C-+" #'text-scale-increase)
;; C-z hid the window, which C-x C-z does too.  Undo is what every other program has there.
(keymap-global-set "C-z" #'undo)
(keymap-global-set "C-S-z" #'undo-redo)

;; C-TAB cycles through windows; C-S-TAB cycles backwards.
(defun zen/other-window-reverse ()
  "Select the previous window."
  (interactive)
  (other-window -1))
(keymap-global-set "C-<tab>" #'other-window)
(keymap-global-set "C-S-<tab>" #'zen/other-window-reverse)
(keymap-global-set "C-S-<iso-lefttab>" #'zen/other-window-reverse)

(setq-default indent-tabs-mode nil tab-width 4 fill-column 80)
(setq delete-by-moving-to-trash t
      save-interprogram-paste-before-kill t
      isearch-lazy-count t
      sentence-end-double-space nil ; One space ends a sentence, as people write today.
      kill-do-not-save-duplicates t
      next-error-message-highlight t ; Shows which result of a list is open.
      ediff-keep-variants nil)      ; Ediff closes the files that it opened.
;; The references of xref read the same files as the other searches, and faster.
(when (executable-find "rg") (setq xref-search-program 'ripgrep))
(delete-selection-mode 1)

;; Copying with nothing selected was an error, or took the text up to a mark that nobody
;; sees.  The line is what one means, with y and with M-w.
(defun zen/copy-line ()
  "Copy the line at point, without its end."
  (when (= (pos-bol) (pos-eol)) (user-error "Nothing to copy: the line is empty"))
  (copy-region-as-kill (pos-bol) (pos-eol))
  (when (bound-and-true-p pulsar-mode) (zen/pulse-copied (pos-bol) (pos-eol))))
(define-advice kill-ring-save (:around (copy &optional beg &rest args) zen-line)
  "Copy the line without a selection."
  (interactive (lambda (spec) (if (use-region-p) (advice-eval-interactive-spec spec) (list nil nil))))
  (if beg (apply copy beg args) (zen/copy-line)))
(electric-pair-mode 1)
;; Show the line of the opening parenthesis when it is off the screen.
(setopt show-paren-context-when-offscreen 'overlay)
;; Files saved with a shebang become executable.
(add-hook 'after-save-hook #'executable-make-buffer-file-executable-if-script-p)
;; After a command from a repeat map, its last key repeats it: C-x o o o.  Only
;; the keys of the map itself start a repetition, so my own bindings are left
;; alone and Meow's single letters keep working.
(setq repeat-exit-key "<escape>"
      repeat-exit-timeout 5)
(repeat-mode 1)
(electric-indent-mode 1)
(global-so-long-mode 1)
(global-auto-revert-mode 1)
(add-hook 'text-mode-hook #'visual-line-mode)
;; The rest of a long line starts below its text, not below the dash of the list.
(defun zen/hang-long-lines ()
  "Indent the continuation of long lines, unless Org already does it."
  (unless (bound-and-true-p org-indent-mode) (visual-wrap-prefix-mode 1)))
(add-hook 'text-mode-hook #'zen/hang-long-lines)

(let ((backups (locate-user-emacs-file "var/backups/"))
      (autosaves (locate-user-emacs-file "var/auto-saves/")))
  (with-file-modes #o700
    (make-directory backups t)
    (make-directory autosaves t))
  (setq backup-directory-alist `(("." . ,backups))
        auto-save-list-file-prefix (expand-file-name ".saves-" autosaves)
        auto-save-file-name-transforms `((".*" ,autosaves sha256))))
(setq backup-by-copying t vc-make-backup-files t
      version-control t kept-new-versions 5 delete-old-versions t)
;; These would be written beside the configuration.
(setq org-id-locations-file (locate-user-emacs-file "var/org-id-locations")
      ielm-history-file-name (locate-user-emacs-file "var/ielm-history.eld")
      url-configuration-directory (locate-user-emacs-file "var/url/")
      nsm-settings-file (locate-user-emacs-file "var/network-security.eld"))

(defun zen/state-file-p (file)
  "Return non-nil if FILE is state of Emacs, such as the practice project of the tour.
It may come with ~ or through a link, so a regexp does not see it."
  (unless (file-remote-p file)
    (let ((file (file-truename file)))
      (seq-some (lambda (folder)
                  (string-prefix-p (file-truename (locate-user-emacs-file folder))
                                   (file-name-as-directory file)))
                '("var/" "elpaca/")))))

(defun zen/state-project-p (project)
  "Return non-nil if PROJECT is state of Emacs."
  (zen/state-file-p (project-root project)))
(setq project-list-exclude (list #'zen/state-project-p))

(use-package emacs
  :ensure nil
  :custom
  (savehist-file (locate-user-emacs-file "var/history"))
  (history-length 1000)
  (history-delete-duplicates t)
  (save-place-file (locate-user-emacs-file "var/places"))
  (project-list-file (locate-user-emacs-file "var/projects.eld"))
  (enable-recursive-minibuffers t)
  (read-extended-command-predicate #'command-completion-default-include-p)
  (minibuffer-prompt-properties '(read-only t cursor-intangible t face minibuffer-prompt))
  (display-line-numbers-type 'relative)
  (display-line-numbers-width-start t)
  (display-line-numbers-grow-only t)
  (whitespace-style '(face tabs tab-mark trailing))
  (sgml-basic-offset 4)
  (c-ts-indent-offset 4)
  (go-ts-indent-offset 4))
(savehist-mode 1)
(save-place-mode 1)
(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)
(with-eval-after-load 'cursor-sensor
  (define-advice cursor-sensor-move-to-tangible (:before (window) first-time)
    "Give WINDOW a last position the first time it is seen.
Emacs compares with it without checking, and the prompt shown in a child
frame is a new window: the error stopped the rest of the redisplay hooks."
    (unless (window-parameter window 'cursor-intangible--last-point)
      (set-window-parameter window 'cursor-intangible--last-point
                            (window-point window)))))
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'prog-mode-hook #'whitespace-mode)
(add-hook 'prog-mode-hook #'hs-minor-mode)

(use-package dired
  :ensure nil
  :custom
  (dired-listing-switches "-Alhpv --group-directories-first")
  (dired-kill-when-opening-new-dired-buffer t)
  (dired-mouse-drag-files t)
  (dired-auto-revert-buffer t)
  (dired-dwim-target t)
  (dired-free-space nil)
  (dired-hide-details-hide-symlink-targets nil)
  (dired-vc-rename-file t)
  (dired-create-destination-dirs 'always)
  (dired-recursive-copies 'always)
  (wdired-allow-to-change-permissions t)
  :hook (dired-mode . dired-hide-details-mode)
  :config
  ;; Repeat mode would take j for five seconds after C-x C-j and go up another
  ;; folder, instead of moving down.
  (put 'dired-jump 'repeat-map nil))

(setq tramp-persistency-file-name (locate-user-emacs-file "var/tramp")
      tramp-verbose 1                          ; Only errors.
      tramp-use-scp-direct-remote-copying t
      remote-file-name-inhibit-locks t)

(use-package recentf
  :ensure nil
  :demand t
  :custom
  (recentf-save-file (locate-user-emacs-file "var/recentf.eld"))
  (recentf-max-saved-items 200)
  (recentf-autosave-interval 300) ; Keep the list if Emacs crashes.
  (recentf-show-messages nil)
  (recentf-exclude (list #'zen/state-file-p "\\`/tmp/" "/\\.git/" "/\\.authinfo"))
  :config
  (recentf-mode 1))

(editorconfig-mode 1)

(use-package treesit
  :ensure nil
  :custom
  (treesit-auto-install-grammar 'always) ; At a fixed commit.
  (treesit-font-lock-level 4) ; Most detailed highlighting.
  (treesit-enabled-modes t)
  :config
  (dolist (source '((qmljs "https://github.com/yuja/tree-sitter-qmljs"
                           :commit "de96ed62abded51fcdfcbeaaa120e0dd0d20c697")
                    (rust "https://github.com/tree-sitter/tree-sitter-rust"
                          :commit "18b0515fca567f5a10aee9978c6d2640e878671a")
                    (lua "https://github.com/tree-sitter-grammars/tree-sitter-lua"
                         :commit "db16e76558122e834ee214c8dc755b4a3edc82a9")))
    (add-to-list 'treesit-language-source-alist source)))
(use-package markdown-ts-mode
  :ensure nil
  :mode "\\.\\(?:md\\|markdown\\)\\'"
  ;; The sizes and colors of the Org headings.
  :custom-face
  (markdown-ts-heading-1 ((t (:inherit outline-1))))
  (markdown-ts-heading-2 ((t (:inherit outline-2))))
  (markdown-ts-heading-3 ((t (:inherit outline-3))))
  (markdown-ts-heading-4 ((t (:inherit outline-4))))
  (markdown-ts-heading-5 ((t (:inherit outline-5))))
  (markdown-ts-heading-6 ((t (:inherit outline-6))))
  :hook (markdown-ts-mode . zen/markdown-setup)
  :init
  ;; The package markdown-mode arrives with others and claims these files after this
  ;; block, so the line above alone lost to it.
  (add-to-list 'major-mode-remap-alist '(markdown-mode . markdown-ts-mode))
  (defun zen/markdown-setup ()
    "Center Markdown files and use a proportional font, as in Org."
    ;; Documentation popups use this mode too, without a file.
    (when buffer-file-name
      (olivetti-mode 1)
      (variable-pitch-mode 1))))

(dolist (entry '(("/\\.\\(?:git\\|docker\\|npm\\|rg\\|fd\\)?ignore\\'" . conf-unix-mode)
                 ("/\\.gitattributes\\'" . conf-unix-mode)
                 ("/\\.env\\(?:\\.[^/]+\\)?\\'" . conf-unix-mode)
                 ;; Units of systemd.
                 ("\\.\\(?:service\\|socket\\|timer\\|mount\\|target\\)\\'" . conf-unix-mode)
                 ;; Packages of Gentoo and Arch Linux.
                 ("\\.\\(?:ebuild\\|eclass\\)\\'" . sh-mode)
                 ("/PKGBUILD\\'" . sh-mode)))
  ;; At the end: a package made for one of these files still wins.
  (add-to-list 'auto-mode-alist entry t))

(use-package which-key
  :ensure nil
  :hook (elpaca-after-init . which-key-mode)
  :custom
  (which-key-idle-delay 0.4)
  (which-key-idle-secondary-delay 0.05)
  (which-key-dont-use-unicode nil)
  (which-key-separator " → ")
  (which-key-sort-order 'which-key-key-order-alpha)
  (which-key-sort-uppercase-first nil)
  (which-key-max-description-length 36)
  (which-key-add-column-padding 2)
  (which-key-side-window-max-height 0.4)
  (which-key-show-remaining-keys t)
  (which-key-compute-remaps t) ; Show the command that will actually run.
  :config
  (setq meow-keypad-describe-delay 0.4)
  ;; C-x group names, stored in the keymap so Meow shows them too.
  (dolist (group '(("4" . "other window") ("5" . "other frame")
                   ("a" . "abbrev") ("n" . "narrow")
                   ("p" . "project") ("r" . "register/bookmark")
                   ("t" . "tab") ("v" . "version control")
                   ("w" . "window") ("x" . "buffer")
                   ("RET" . "coding system")))
    (when-let* ((map (keymap-lookup ctl-x-map (car group)))
                ((keymapp map)))
      (keymap-set ctl-x-map (car group) (cons (cdr group) map)))))
