;;; terminal.el -*- lexical-binding: t; -*-
;; Generated from terminal.org -- do not edit.

(use-package ghostel
  :ensure t
  :commands (ghostel ghostel-new ghostel-project ghostel-project-new
             ghostel-list-buffers)
  :custom
  ;; Outside the package folder, so updates never replace a loaded module.
  (ghostel-module-directory (locate-user-emacs-file "var/ghostel/"))
  (ghostel-module-auto-install 'download)
  :hook (ghostel-mode . aw/terminal-setup)
  :init
  (defun aw/terminal ()
    "Open the terminal of the current project, or a general one."
    (interactive)
    (if (project-current) (ghostel-project) (ghostel)))

  (defun aw/terminal-setup ()
    "Turn off what makes no sense in a terminal."
    (setq-local global-hl-line-mode nil
                corfu-auto nil
                aw/pulse-in-buffer nil))

  (defun aw/terminal-normal ()
    "Make the terminal read-only in Meow normal state."
    (when (and (derived-mode-p 'ghostel-mode) (fboundp 'ghostel-emacs-mode))
      (ghostel-emacs-mode)))

  (defun aw/terminal-insert ()
    "Send keys to the shell again in Meow insert state."
    (when (and (derived-mode-p 'ghostel-mode) (fboundp 'ghostel-semi-char-mode))
      (ghostel-semi-char-mode)))

  (defun aw/terminal-escape ()
    "Send ESC to full-screen programs, otherwise leave insert state."
    (interactive)
    (if (ghostel-alt-screen-p)
        (ghostel-send-key "escape")
      (meow-insert-exit)))

  (defvar aw/float-buffer nil "Terminal of the floating box.")
  (defvar aw/float-frame nil "Child frame that holds the floating terminal.")
  (defvar aw/float-padding 16 "Pixels between the floating terminal and its border.")

  (defun aw/float-visible-p ()
    "Return non-nil while the floating terminal is on the screen."
    (frame-live-p aw/float-frame))

  (defun aw/float-fit (parent)
    "Center the floating terminal over PARENT and size it to fit."
    (let* ((frame-resize-pixelwise t)
           (width (round (* 0.7 (frame-pixel-width parent))))
           (height (round (* 0.65 (frame-pixel-height parent))))
           (extra (if (display-graphic-p parent) (* 2 aw/float-padding) 0)))
      ;; Whole lines only, so the first one is never cut.
      (setq height (- height (mod (- height extra) (frame-char-height aw/float-frame))))
      (set-frame-size aw/float-frame width height t)
      (set-frame-position aw/float-frame
                          (/ (- (frame-pixel-width parent) width) 2)
                          (/ (- (frame-pixel-height parent) height) 2))))

  (defun aw/float-pad (window)
    "Leave room above and below the text of WINDOW; the fringes do the sides.
The border takes the place of the frame's own padding, so two blank lines in
the color of the terminal stand in for it."
    (let ((background (face-background 'default nil t))
          (blank `(:propertize " " display (space :height (,aw/float-padding)))))
      (set-face-background 'fringe background aw/float-frame)
      (dolist (face '(header-line header-line-active mode-line mode-line-active))
        (when (facep face)
          (set-face-attribute face aw/float-frame :background background :height 10
                              :box nil :underline nil :overline nil)))
      (set-window-parameter window 'header-line-format blank)
      (set-window-parameter window 'mode-line-format blank)))

  (defun aw/float-display (buffer _alist)
    "Show BUFFER in the floating box and return its window."
    (let ((parent (or (frame-parent) (selected-frame))))
      (unless (frame-live-p aw/float-frame)
        (let ((after-make-frame-functions nil))
          (setq aw/float-frame
                (make-frame
                 `((parent-frame . ,parent)
                   (minibuffer . ,(minibuffer-window parent))
                   ;; Without it, SPC q q in the box would quit the daemon.
                   (client . ,(frame-parameter parent 'client))
                   (visibility . nil) (fullscreen . nil)
                   (undecorated . ,(display-graphic-p parent))
                   (keep-ratio . t) (unsplittable . t) (no-other-frame . t)
                   (child-frame-border-width . 1) (internal-border-width . 1)
                   (left-fringe . ,aw/float-padding)
                   (right-fringe . ,aw/float-padding)
                   (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                   (menu-bar-lines . 0) (tool-bar-lines . 0) (tab-bar-lines . 0)
                   (desktop-dont-save . t) (easysession-dont-save . t))))))
      (let ((window (frame-root-window aw/float-frame)))
        (set-window-buffer window buffer)
        (set-window-dedicated-p window t) ; Closing the shell closes the box.
        (if (display-graphic-p aw/float-frame)
            (aw/float-pad window)
          (set-window-parameter window 'mode-line-format 'none))
        (with-current-buffer buffer
          (setq-local popper-popup-status 'raised)) ; Popper leaves it alone.
        (when (facep 'vertico-posframe-border)
          (set-face-background 'child-frame-border
                               (face-background 'vertico-posframe-border nil t)
                               aw/float-frame))
        (aw/float-fit parent)
        (make-frame-visible aw/float-frame)
        window)))

  (defun aw/float-hide ()
    "Hide the floating terminal and go back to the window below."
    (when (aw/float-visible-p)
      (let ((parent (frame-parent aw/float-frame))
            (focused (eq (selected-frame) aw/float-frame)))
        (aw/float-hide-box)
        (when (and focused (frame-live-p parent))
          (select-frame-set-input-focus parent)))))

  (defun aw/float-terminal ()
    "Show or hide the floating terminal."
    (interactive)
    (cond
     ((aw/float-visible-p) (aw/float-hide))
     ((buffer-live-p aw/float-buffer)
      (let ((window (aw/float-display aw/float-buffer nil)))
        (select-frame-set-input-focus (window-frame window))
        (select-window window)
        (unless (meow-insert-mode-p) (meow-insert)))) ; Always ready to type.
     (t
      (require 'ghostel)
      (let ((display-buffer-overriding-action '(aw/float-display)))
        (setq aw/float-buffer
              (ghostel-create "*float-terminal*" '(aw/float-display)
                              '((kind . float)))))
      (with-current-buffer aw/float-buffer
        (add-hook 'kill-buffer-hook #'aw/float-hide nil t)))))

  (defun aw/float-leave (buffer alist)
    "Show BUFFER with ALIST below the floating terminal.
The box holds only its terminal, and hides if the new buffer takes the focus."
    (let ((box (selected-frame)))
      (run-at-time 0 nil (lambda ()
                           (unless (eq (selected-frame) box) (aw/float-hide-box))))
      (with-selected-frame (frame-parent box)
        (display-buffer buffer (cons nil alist)))))

  (defun aw/float-hide-box ()
    "Close the floating box; its shell keeps running.
On Wayland, Emacs gives the keyboard back to the window below only when the
box is deleted.  Making it invisible left the keys and the cursor dead."
    (when (aw/float-visible-p) (delete-frame aw/float-frame t)))

  (defun aw/float-selected-p (&rest _)
    "Return non-nil when the floating terminal has the focus."
    (and (aw/float-visible-p) (eq (selected-frame) aw/float-frame)))
  (add-to-list 'display-buffer-alist '(aw/float-selected-p aw/float-leave))
  (keymap-global-set "C-`" #'aw/float-terminal)
  :config
  ;; The shell must not swallow the key that hides it.
  (setopt ghostel-keymap-exceptions (cons "C-`" ghostel-keymap-exceptions))
  (add-to-list 'meow-mode-state-list '(ghostel-mode . insert))
  (add-hook 'meow-insert-exit-hook #'aw/terminal-normal)
  (add-hook 'meow-insert-enter-hook #'aw/terminal-insert)
  (keymap-set ghostel-mode-map "C-c C-e" #'meow-insert-exit)
  ;; Meow's own ESC wins over the buffer, so choose there.
  (keymap-set meow-insert-state-keymap "<escape>"
              '(menu-item "" aw/terminal-escape
                          :filter (lambda (command)
                                    (if (derived-mode-p 'ghostel-mode)
                                        command
                                      #'meow-insert-exit)))))

(define-keymap :keymap aw/open-map
  "t" #'aw/terminal
  "s" #'aw/float-terminal
  "T" #'ghostel-new
  "l" #'ghostel-list-buffers)
(with-eval-after-load 'project
  (add-to-list 'project-switch-commands '(aw/terminal "Terminal" ?t) t))
