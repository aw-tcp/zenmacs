;;; startup.el -*- lexical-binding: t; -*-
;; Generated from startup.org -- do not edit.

(setq vc-follow-symlinks t)
(setq custom-file (locate-user-emacs-file "custom-vars.el"))
(load custom-file 'noerror 'nomessage)
(add-hook 'emacs-startup-hook
          (lambda () (message "Emacs: %s, %d GCs" (emacs-init-time) gcs-done)))

(defvar zen/user-file
  (expand-file-name "zenmacs/user.el" (or (getenv "XDG_CONFIG_HOME") "~/.config"))
  "Personal settings, outside the configuration.")

(defvar zen/modules '(prog git org reading terminal media agent)
  "Modules to load, each a file in modules/.  Add `mail' to read mail.")
(defvar zen/palette-file (locate-user-emacs-file "themes/bark.json")
  "JSON palette for the Bark theme, or nil to use Modus Vivendi.
Point it to a file that another program writes, and Emacs follows its colors.")
(defvar zen/notes-directory "~/Notes/"
  "Folder of the notes and the agenda, ending in a slash.")
(defvar zen/trusted-folders nil
  "More folders whose code Emacs may run to check it, each ending in a slash.")
(defvar zen/spell-languages "en_US"
  "Dictionaries for the spelling, separated by spaces.")

;; The address comes from Git; set `zen/mail-address' to use another one.
(defvar zen/mail-service nil
  "Name of the mail account in the system keyring, or nil for no mail.")
(defvar zen/mail-host nil "Server that sends the mail.")
(defvar zen/mail-port 587 "Port of `zen/mail-host'.")
(defvar zen/mail-stream-type 'starttls
  "Encryption used to send: `starttls', `ssl' or `plain'.")
(defvar zen/mail-fetch-command "true" "Shell command that downloads new mail.")

(when (file-readable-p zen/user-file)
  (condition-case err
      (load (expand-file-name zen/user-file) nil 'nomessage 'nosuffix)
    (error
     (display-warning 'zenmacs (format "Error in %s: %s" zen/user-file
                                       (error-message-string err))))))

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
