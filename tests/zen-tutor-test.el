;;; zen-tutor-test.el --- The guided tour -*- lexical-binding: t; -*-
(require 'ert)
(defvar zen/modules nil)
(require 'zen-tutor)

(defmacro zen-test/with-tour (&rest body)
  "Run BODY with the tour started, in a state folder of its own."
  `(let* ((user-emacs-directory (file-name-as-directory (make-temp-file "zen-tutor-" t)))
          (zen/tutor--done-file (expand-file-name "var/tutor-done" user-emacs-directory))
          (zen/tutor--place-file (expand-file-name "var/tutor-place" user-emacs-directory))
          (zen/modules '(git org terminal)) (find-file-hook nil))
     (unwind-protect
         (save-window-excursion (zen/tutor) ,@body)
       (when zen/tutor--steps (zen/tutor-quit))
       (delete-directory user-emacs-directory t))))

(ert-deftest zen-tutor-teaches-keys-that-exist ()
  (dolist (step zen/tutor-steps)
    (pcase-dolist (`(,keys ,command ,label) (plist-get step :do))
      (ert-info ((format "%s: %s" (plist-get step :title) keys))
        (should (stringp label))
        (should (or (commandp command) (and (require (pcase command ('magit-stage 'magit) ('org-cycle 'org) (_ 'zen-tools)))
                         (commandp command))))
        (when (string-prefix-p "SPC " keys)
          (should (eq command (zen-test/keypad-command (substring keys 4))))))))
  ;; The ones named in the text too.
  (let ((texts (cons zen/tutor-end (mapcar (lambda (step) (plist-get step :text)) zen/tutor-steps))))
    (dolist (text texts)
      (let ((start 0))
        (while (string-match "{SPC \\([^}]+\\)}" text start)
          (setq start (match-end 0))
          (let ((keys (match-string 1 text)))
            (ert-info (keys)
              ;; "o c t" is a template inside the capture.
              ;; {SPC u} and {SPC B} name a whole group.
              (let ((command (zen-test/keypad-command (if (equal keys "o c t") "o c" keys))))
                (should (or (commandp command) (assoc keys zen/leader-groups)))))))))))

(ert-deftest zen-tutor-is-the-documentation ()
  "Every module has a lesson, and every setting named in one exists."
  (dolist (module zen-test/modules)
    (ert-info ((symbol-name module))
      (should (seq-some (lambda (step) (eq module (plist-get step :module))) zen/tutor-steps))))
  (let ((settings (with-temp-buffer
                    (insert-file-contents (expand-file-name "early-init.el" zen-test/root))
                    (buffer-string))))
    (dolist (step zen/tutor-steps)
      (let ((start 0) (text (plist-get step :text)))
        (while (string-match "{\\(zen/[^}]+\\)}" text start)
          (setq start (match-end 0))
          (should (string-search (concat "(defvar " (match-string 1 text)) settings)))))))

(ert-deftest zen-tutor-goes-on-where-it-was-left ()
  (zen-test/with-tour
   (zen/tutor--go (zen/tutor--find "Git"))
   (zen/tutor-quit)
   (cl-letf (((symbol-function 'y-or-n-p) (lambda (_) t))) (zen/tutor))
   (should (= zen/tutor--index (zen/tutor--find "Git")))
   ;; A lesson chosen by its name.
   (cl-letf (((symbol-function 'completing-read) (lambda (&rest _) "Folders")))
     (zen/tutor--go (zen/tutor--choose)))
   (should (= zen/tutor--index (zen/tutor--find "Folders")))
   ;; Finished, the next one starts at the beginning.
   (zen/tutor--go 99)
   (zen/tutor)
   (zen/tutor)
   (should (= 0 zen/tutor--index))))

(ert-deftest zen-tutor-goes-on-after-the-real-command ()
  (zen-test/with-tour
   (should (string-match-p "README.org" (buffer-name)))
   (should (get-buffer-window zen/tutor--buffer))
   (cl-letf (((symbol-function 'run-with-idle-timer) (lambda (_ _ f &rest args) (apply f args)))
             ((symbol-function 'run-with-timer) (lambda (_ _ f &rest args) (apply f args))))
     (zen/tutor--go (zen/tutor--find "Windows"))
     ;; Called by other code: not counted.
     (let ((this-command 'other) (real-this-command 'other))
       (split-window-right) (delete-window))
     (should-not zen/tutor--done)
     (dolist (command '(zen/split-right zen/alternate-window delete-window))
       (should (= (zen/tutor--find "Windows") zen/tutor--index))
       (let ((this-command command)) (call-interactively command)))
     (should (= (1+ (zen/tutor--find "Windows")) zen/tutor--index))
     (should-not (advice-member-p 'zen/tutor 'delete-window)))
   (should-not (zen/tutor-finished-p))
   (zen/tutor--go 99)
   ;; One key for each line, and no key cut in two.
   (with-current-buffer zen/tutor--buffer
     (goto-char (point-min))
     (should (search-forward "SPC k g  search a key\nSPC k f  ask what something does\n" nil t)))
   (should (zen/tutor-finished-p))
   (let ((folder zen/tutor--folder))
     (zen/tutor)                          ; On the last page it closes.
     (should-not zen/tutor--steps)
     (should-not (get-buffer zen/tutor--buffer))
     (should-not (file-exists-p folder)))))

(ert-deftest zen-tutor-skips-the-modules-that-are-off ()
  (let ((zen/modules nil))
    (dolist (step (zen/tutor--active-steps)) (should-not (plist-get step :module)))
    (should (> (length (zen/tutor--active-steps)) 5))))
