;;; startup.el -*- lexical-binding: t; -*-
;; Generated from startup.org -- do not edit.

(setq vc-follow-symlinks t)
(setq custom-file (locate-user-emacs-file "custom-vars.el"))
(load custom-file 'noerror 'nomessage)
(add-hook 'emacs-startup-hook
          (lambda () (message "Emacs: %s, %d GCs" (emacs-init-time) gcs-done)))

(defvar zen/gc-last 0 "Bytes allocated until the last idle collection.")

(defun zen/gc-allocated ()
  "Return roughly how many bytes Emacs has allocated so far."
  (pcase-let ((`(,conses ,floats ,vectors ,_ ,chars . ,_) (memory-use-counts)))
    (+ (* 16 conses) (* 8 floats) (* 8 vectors) chars)))

(defun zen/gc-idle ()
  "Collect garbage if enough of it piled up."
  (when (> (- (zen/gc-allocated) zen/gc-last) (* 8 1024 1024))
    (garbage-collect)
    (setq zen/gc-last (zen/gc-allocated))))

(run-with-idle-timer 3 t #'zen/gc-idle)
(add-function :after after-focus-change-function
              (lambda () (unless (frame-focus-state) (zen/gc-idle))))

(setq pgtk-wait-for-event-timeout 0           ; Popups and frames without waiting.
      redisplay-skip-fontification-on-input t ; Typing comes before coloring.
      fast-but-imprecise-scrolling t
      auto-window-vscroll nil
      inhibit-compacting-font-caches t
      process-adaptive-read-buffering nil     ; Language servers and terminals.
      bidi-inhibit-bpa t
      ;; Packages compile in the background: log their warnings, pop up nothing.
      native-comp-async-report-warnings-errors 'silent
      vc-handled-backends '(Git))             ; Look for nothing else in each folder.
;; Only left-to-right languages here, so skip guessing the direction of each line.
(setq-default bidi-paragraph-direction 'left-to-right)
