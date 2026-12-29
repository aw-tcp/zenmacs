;;; native-keys.el --- Zenmacs takes no key from Emacs -*- lexical-binding: t; -*-
;; Loaded by install.sh in the daemon.  `zen-native/replaced' asks an Emacs without
;; configuration what every key does, in several modes, and returns the ones that differ.
(require 'cl-lib)
(defvar zen/better-commands)
(defvar zen/better-keys)

(defconst zen-native/modes
  '(fundamental-mode text-mode emacs-lisp-mode python-mode org-mode dired-mode ibuffer-mode
    help-mode special-mode compilation-mode comint-mode outline-mode diff-mode)
  "Modes where the keys are compared.")

(defconst zen-native/maps
  '(isearch-mode-map minibuffer-local-map minibuffer-local-completion-map
    minibuffer-local-filename-completion-map)
  "Maps only active for a moment, compared by themselves.")

(defconst zen-native/allowed
  '(;; Modes of Emacs itself that are on.
    minibuffer-keyboard-quit beginning-of-visual-line end-of-visual-line kill-visual-line
    pixel-scroll-interpolate-up pixel-scroll-interpolate-down context-menu-open
    ;; The same action: smooth, or aware of the states of Meow.
    zen/smooth-scroll meow-describe-key meow-end-or-call-kmacro meow-end-kmacro
    ;; In a folder, which cannot be edited, Emacs only says so.  With a region the first
    ;; two still take its text.
    zen/dired-copy zen/dired-cut zen/dired-paste zen/dired-preview dired-do-redisplay
    ;; The same question as `dired-summary', with every key instead of a line of them.
    zen/dired-help
    ;; j and k move in every list, and what the mode had there is on M-j and M-k, which
    ;; edit text and so did nothing.
    meow-next meow-prev zen/original-key
    ;; The one of Emacs, but for buffers that are all PDF.
    pdf-occur-ibuffer-do-occur
    ;; The leader.
    meow-keypad)
  "Commands that may be on a key of Emacs, because nothing is lost.")

(defconst zen-native/moved
  '(("C-z" . suspend-frame) ("h" . describe-mode) ("l" . dired-do-redisplay)
    ("e" . dired-find-file))
  "Good keys that were wasted, as (KEY . COMMAND), which must still be on another one.")

(defun zen-native/walk (map prefix table)
  "Put the keys of MAP, after PREFIX, in TABLE."
  (map-keymap
   (lambda (event binding)
     (when (and (or (characterp event) (symbolp event))
                (not (memq event '(remap menu-bar tool-bar tab-bar tab-line mode-line header-line
                                         vertical-line t)))
                (< (length prefix) 4))
       (let ((key (vconcat prefix (vector event)))
             (binding (if (stringp (car-safe binding)) (cdr binding) binding)))
         (if (keymapp binding) (zen-native/walk binding key table) (puthash key t table)))))
   map))

(defun zen-native/dump ()
  "Return (WHERE (KEY . COMMAND)...) for each mode and map."
  ;; The spelling would compile its module, which needs the headers of Enchant.
  (cl-letf (((symbol-function 'jinx-mode) #'ignore)) (zen-native/dump-1)))

(defun zen-native/dump-1 ()
  "Do the work of `zen-native/dump'."
  (require 'ibuffer) (require 'dired) (require 'dired-x) (require 'org) (require 'comint)
  (append
   (mapcar
    (lambda (mode)
      (let ((buffer (if (eq mode 'dired-mode) (dired-noselect temporary-file-directory)
                      (generate-new-buffer "native"))))
        (unwind-protect
            (with-current-buffer buffer
              (unless (eq mode 'dired-mode) (funcall mode))
              ;; In Normal the letters are not text; compare while typing.
              (when (bound-and-true-p meow-normal-mode) (funcall 'meow-insert-mode 1))
              (let ((table (make-hash-table :test 'equal)) keys)
                (dolist (map (current-active-maps t)) (zen-native/walk map [] table))
                (maphash (lambda (key _)
                           (let ((command (key-binding key t)))
                             (when (and command (symbolp command))
                               (push (cons (key-description key) command) keys))))
                         table)
                (cons mode keys)))
          (kill-buffer buffer))))
    zen-native/modes)
   (mapcar
    (lambda (map)
      (let ((table (make-hash-table :test 'equal)) keys)
        (zen-native/walk (symbol-value map) [] table)
        (maphash (lambda (key _)
                   (let ((command (lookup-key (symbol-value map) key)))
                     (when (and command (symbolp command))
                       (push (cons (key-description key) command) keys))))
                 table)
        (cons map keys)))
    zen-native/maps)))

(defun zen-native/replaced ()
  "Return the keys of Emacs that do something else here, as (WHERE KEY NATIVE OURS)."
  (let ((file (or load-file-name (locate-user-emacs-file "tests/native-keys.el")))
        (ours (zen-native/dump)) native replaced)
    (with-temp-buffer
      (let ((process-environment (cons "TERM=dumb" process-environment)))
        (call-process (expand-file-name invocation-name invocation-directory) nil '(t nil) nil
                      "-Q" "--batch" "-l" file "--eval"
                      "(let ((print-length nil) (print-level nil)) (princ \"\\nKEYS\") (prin1 (zen-native/dump)))"))
      (goto-char (point-min))
      (search-forward "\nKEYS")
      (setq native (read (current-buffer))))
    (pcase-dolist (`(,where . ,keys) native)
      (let ((table (make-hash-table :test 'equal)))
        (pcase-dolist (`(,key . ,command) (alist-get where ours)) (puthash key command table))
        (pcase-dolist (`(,key . ,command) keys)
          (let ((here (gethash key table)))
            (unless (or (eq here command) (memq here zen-native/allowed)
                        (memq command '(ignore undefined))
                        (and (equal command (alist-get key zen-native/moved nil nil #'equal))
                             (seq-some (lambda (entry) (eq command (cdr entry)))
                                       (alist-get where ours)))
                        ;; The same action, with a list or a preview.
                        (and here (or (eq here (alist-get command zen/better-commands))
                                      (eq here (alist-get key zen/better-keys nil nil #'equal))))
                        ;; The menu of the right button.
                        (equal key "<mouse-3>"))
              (push (list where key command here) replaced))))))
    (nreverse replaced)))

(provide 'native-keys)
;;; native-keys.el ends here
