;;; early-init.el -*- lexical-binding: t; -*-
;; Generated from core/startup.org -- do not edit.

;; More memory during startup.
(setq read-process-output-max (* 1024 1024)
      gc-cons-threshold (* 128 1024 1024)
      gc-cons-percentage 1.0)
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (* 128 1024 1024)
                           gc-cons-percentage 0.2)))

;; Interface settings before the first frame is drawn.
(setq frame-inhibit-implied-resize t
      frame-resize-pixelwise t
      window-resize-pixelwise t)

(setq package-enable-at-startup nil)

(setq-default line-spacing 3) ; Fixed pixels avoid jumps while scrolling.
(dolist (param '((menu-bar-lines . 0) (tool-bar-lines . 0)
                 (vertical-scroll-bars . nil) (internal-border-width . 12)
                 (left-fringe . 8) (right-fringe . 8)
                 (alpha-background . 93) (undecorated . t)
                 (font . "Iosevka:style=Medium:size=18:hinting=false")))
  (add-to-list 'default-frame-alist param))
