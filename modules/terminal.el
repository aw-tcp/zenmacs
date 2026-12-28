;;; terminal.el -*- lexical-binding: t; -*-
;; Generated from terminal.org -- do not edit.

(defconst zen/ghostel-version "0.69.0" "Version of the engine that `zen/ghostel-sums' describes.")
(defconst zen/ghostel-sums
  '(("ghostel-module-x86_64-linux.so"
     . "a920004f6e80ac2c3f9ab49f300b59f53048b59062e428b98f612f13770b95d3")
    ("ghostel-module-aarch64-linux.so"
     . "81e757c90f20d8d90f416331562808e9397909c89b35a17f6b99ebcc8121b15f")
    ("ghostel-module-x86_64-linux-musl.so"
     . "bfadc4511a3f4686f5091fc702a7cf67c6ed3bd5c33077f421db3015aa249c9f")
    ("ghostel-module-aarch64-linux-musl.so"
     . "5f245cd1d8a3e1840d7422400332af30ff552d648f8f672f387ecb1ddae3d080")
    ("ghostel-module-x86_64-macos.dylib"
     . "505bf094fdbc152d4dd67d753af34f0b0af89b54943288451f587cc304aed0cf")
    ("ghostel-module-aarch64-macos.dylib"
     . "1c6617cfb2a8bcae3c1a26a8045bbe4867b9639df78645e2009edc78ba83ed26")
    ("ghostel-module-x86_64-freebsd.so"
     . "97410d2fbb8e4ecc86e014972899a440ca17b2fcfdaf31ba0c45e2d132b2291b"))
  "SHA-256 of each file of the engine, as (NAME . SUM).")

(defun zen/ghostel-verified (download url file)
  "Call DOWNLOAD with URL and FILE, but keep only what `zen/ghostel-sums' knows."
  (let* ((new (concat file ".new"))
         (sum (alist-get (file-name-nondirectory url) zen/ghostel-sums nil nil #'equal))
         (from (and sum (funcall download url new))))
    (unwind-protect
        (cond ((null sum)
               (error "No known sum for %s; M-x ghostel-module-compile builds it here" url))
              ((null from) nil)
              ((equal sum (with-temp-buffer
                            (set-buffer-multibyte nil)
                            (insert-file-contents-literally new)
                            (secure-hash 'sha256 (current-buffer))))
               (rename-file new file t)
               from)
              (t (error "%s is not the file that Zenmacs knows; it was deleted" url)))
      (when (file-exists-p new) (delete-file new)))))
(with-eval-after-load 'ghostel-module-install
  (advice-add 'ghostel--download-file :around #'zen/ghostel-verified))

(use-package ghostel
  :ensure t
  :commands (ghostel ghostel-new ghostel-project ghostel-project-new
             ghostel-list-buffers)
  :custom
  ;; Outside the package folder, so updates never replace a loaded module.
  (ghostel-module-directory (locate-user-emacs-file "var/ghostel/"))
  (ghostel-module-auto-install 'download)
  :hook (ghostel-mode . zen/terminal-setup)
  :init
  (defun zen/terminal ()
    "Open the terminal of the current project, or a general one."
    (interactive)
    (if (project-current) (ghostel-project) (ghostel)))

  (defun zen/terminal-setup ()
    "Turn off what makes no sense in a terminal."
    (setq-local global-hl-line-mode nil
                corfu-auto nil
                zen/pulse-in-buffer nil))

  (defun zen/terminal-normal ()
    "Make the terminal read-only in Meow normal state."
    (when (and (derived-mode-p 'ghostel-mode) (fboundp 'ghostel-emacs-mode))
      (ghostel-emacs-mode)))

  (defun zen/terminal-insert ()
    "Send keys to the shell again in Meow insert state."
    (when (and (derived-mode-p 'ghostel-mode) (fboundp 'ghostel-semi-char-mode))
      (ghostel-semi-char-mode)))

  (defun zen/terminal-escape ()
    "Send ESC to full-screen programs, otherwise leave insert state."
    (interactive)
    (if (ghostel-alt-screen-p)
        (ghostel-send-key "escape")
      (meow-insert-exit)))

  (defvar zen/float-buffer nil "Terminal of the floating box.")
  (defvar zen/float-frame nil "Child frame that holds the floating terminal.")
  (defvar zen/float-padding 16 "Pixels between the floating terminal and its border.")

  (defun zen/float-visible-p ()
    "Return non-nil while the floating terminal is on the screen."
    (frame-live-p zen/float-frame))

  (defun zen/float-fit (parent)
    "Center the floating terminal over PARENT and size it to fit."
    (let* ((frame-resize-pixelwise t)
           (width (round (* 0.7 (frame-pixel-width parent))))
           (height (round (* 0.65 (frame-pixel-height parent))))
           (extra (if (display-graphic-p parent) (* 2 zen/float-padding) 0)))
      ;; Whole lines only, so the first one is never cut.
      (setq height (- height (mod (- height extra) (frame-char-height zen/float-frame))))
      (set-frame-size zen/float-frame width height t)
      (set-frame-position zen/float-frame
                          (/ (- (frame-pixel-width parent) width) 2)
                          (/ (- (frame-pixel-height parent) height) 2))))

  (defun zen/float-pad (window)
    "Leave room above and below the text of WINDOW; the fringes do the sides.
The border takes the place of the frame's own padding, so two blank lines in
the color of the terminal stand in for it."
    (let ((background (face-background 'default nil t))
          (blank `(:propertize " " display (space :height (,zen/float-padding)))))
      (set-face-background 'fringe background zen/float-frame)
      (dolist (face '(header-line header-line-active mode-line mode-line-active))
        (when (facep face)
          (set-face-attribute face zen/float-frame :background background :height 10
                              :box nil :underline nil :overline nil)))
      (set-window-parameter window 'header-line-format blank)
      (set-window-parameter window 'mode-line-format blank)))

  (defun zen/float-display (buffer _alist)
    "Show BUFFER in the floating box and return its window."
    (let ((parent (or (frame-parent) (selected-frame))))
      (unless (frame-live-p zen/float-frame)
        (let ((after-make-frame-functions nil))
          (setq zen/float-frame
                (make-frame
                 `((parent-frame . ,parent)
                   (minibuffer . ,(minibuffer-window parent))
                   ;; Without it, SPC q q in the box would quit the daemon.
                   (client . ,(frame-parameter parent 'client))
                   (visibility . nil) (fullscreen . nil)
                   (undecorated . ,(display-graphic-p parent))
                   (keep-ratio . t) (unsplittable . t) (no-other-frame . t)
                   (child-frame-border-width . 1) (internal-border-width . 1)
                   (left-fringe . ,zen/float-padding)
                   (right-fringe . ,zen/float-padding)
                   (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                   (menu-bar-lines . 0) (tool-bar-lines . 0) (tab-bar-lines . 0)
                   (desktop-dont-save . t) (easysession-dont-save . t))))))
      (let ((window (frame-root-window zen/float-frame)))
        (set-window-buffer window buffer)
        (set-window-dedicated-p window t) ; Closing the shell closes the box.
        (if (display-graphic-p zen/float-frame)
            (zen/float-pad window)
          (set-window-parameter window 'mode-line-format 'none))
        (with-current-buffer buffer
          (setq-local popper-popup-status 'raised)) ; Popper leaves it alone.
        (when (facep 'vertico-posframe-border)
          (set-face-background 'child-frame-border
                               (face-background 'vertico-posframe-border nil t)
                               zen/float-frame))
        (zen/float-fit parent)
        (make-frame-visible zen/float-frame)
        window)))

  (defun zen/float-hide ()
    "Hide the floating terminal and go back to the window below."
    (when (zen/float-visible-p)
      (let ((parent (frame-parent zen/float-frame))
            (focused (eq (selected-frame) zen/float-frame)))
        (zen/float-hide-box)
        (when (and focused (frame-live-p parent))
          (select-frame-set-input-focus parent)))))

  (defun zen/float-terminal ()
    "Show or hide the floating terminal."
    (interactive)
    (cond
     ((zen/float-visible-p) (zen/float-hide))
     ((buffer-live-p zen/float-buffer)
      (let ((window (zen/float-display zen/float-buffer nil)))
        (select-frame-set-input-focus (window-frame window))
        (select-window window)
        (unless (meow-insert-mode-p) (meow-insert)))) ; Always ready to type.
     (t
      (require 'ghostel)
      (let ((display-buffer-overriding-action '(zen/float-display)))
        (setq zen/float-buffer
              (ghostel-create "*float-terminal*" '(zen/float-display)
                              '((kind . float)))))
      (with-current-buffer zen/float-buffer
        (add-hook 'kill-buffer-hook #'zen/float-hide nil t)))))

  (defun zen/float-leave (buffer alist)
    "Show BUFFER with ALIST below the floating terminal.
The box holds only its terminal, and hides if the new buffer takes the focus."
    (let ((box (selected-frame)))
      (run-at-time 0 nil (lambda ()
                           (unless (eq (selected-frame) box) (zen/float-hide-box))))
      (with-selected-frame (frame-parent box)
        (display-buffer buffer (cons nil alist)))))

  (defun zen/float-hide-box ()
    "Close the floating box; its shell keeps running.
On Wayland, Emacs gives the keyboard back to the window below only when the
box is deleted.  Making it invisible left the keys and the cursor dead."
    (when (zen/float-visible-p) (delete-frame zen/float-frame t)))

  (defun zen/float-selected-p (&rest _)
    "Return non-nil when the floating terminal has the focus."
    (and (zen/float-visible-p) (eq (selected-frame) zen/float-frame)))
  (add-to-list 'display-buffer-alist '(zen/float-selected-p zen/float-leave))
  (keymap-global-set "C-`" #'zen/float-terminal)
  :config
  ;; The shell must not swallow the key that hides it.
  (setopt ghostel-keymap-exceptions (cons "C-`" ghostel-keymap-exceptions))
  (add-to-list 'meow-mode-state-list '(ghostel-mode . insert))
  (add-hook 'meow-insert-exit-hook #'zen/terminal-normal)
  (add-hook 'meow-insert-enter-hook #'zen/terminal-insert)
  (keymap-set ghostel-mode-map "C-c C-e" #'meow-insert-exit)
  ;; Meow's own ESC wins over the buffer, so choose there.
  (keymap-set meow-insert-state-keymap "<escape>"
              '(menu-item "" zen/terminal-escape
                          :filter (lambda (command)
                                    (if (derived-mode-p 'ghostel-mode)
                                        command
                                      #'meow-insert-exit)))))

(define-keymap :keymap zen/open-map
  "t" #'zen/terminal
  "s" #'zen/float-terminal
  "T" #'ghostel-new
  "l" #'ghostel-list-buffers)
(with-eval-after-load 'project
  (add-to-list 'project-switch-commands '(zen/terminal "Terminal" ?t) t))
