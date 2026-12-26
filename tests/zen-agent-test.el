;;; zen-agent-test.el --- Moving around Agent Shell with Meow -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'cl-lib)
(require 'ert)
(require 'meow)
(require 'agent-shell)

;; Only the keys: the rest of the block picks an agent.
(with-temp-buffer
  (zen-test/insert-source)
  (emacs-lisp-mode)
  (search-forward "(use-package agent-shell\n")
  (search-forward "(define-keymap :keymap agent-shell-mode-map")
  (goto-char (match-beginning 0))
  (eval (read (current-buffer)) t)
  (eval (read (current-buffer)) t))

(defmacro zen-test/with-agent (&rest body)
  "Run BODY in a conversation without an agent, in Meow normal state."
  `(with-temp-buffer
     (let ((process (start-process "zen-agent" (current-buffer) "cat")))
       (set-process-query-on-exit-flag process nil)
       (unwind-protect
           (progn
             (setq major-mode 'agent-shell-mode)
             (use-local-map agent-shell-mode-map)
             (insert "Pi> question\nanswer\nPi> ")
             (set-marker (process-mark process) (point))
             (insert "draft")
             (let ((emulation-mode-map-alists
                    (list (list (cons t meow-normal-state-keymap)))))
               ,@body))
         (delete-process process)))))

(ert-deftest zen-agent-keys-only-in-the-conversation ()
  (let ((keys '(("{" . comint-previous-prompt) ("}" . comint-next-prompt)
                ("(" . agent-shell-ui-backward-block)
                (")" . agent-shell-ui-forward-block)
                ("Z" . agent-shell-ui-toggle-all-fragments)
                ("!" . agent-shell-jump-to-latest-permission-button-row))))
    (zen-test/with-agent
     (pcase-dolist (`(,key . ,command) keys)
       (should (commandp command))
       (should (eq (key-binding (kbd key)) command)))
     ;; i and a.
     (should (eq (command-remapping 'meow-insert) 'zen/agent-insert))
     (should (eq (command-remapping 'meow-append) 'zen/agent-append))
     ;; Insert state: the characters are typed.
     (let ((emulation-mode-map-alists nil))
       (dolist (key '("{" "}" "(" ")" "Z" "!"))
         (should (eq (key-binding (kbd key)) 'self-insert-command)))))
    (with-temp-buffer
      (let ((emulation-mode-map-alists
             (list (list (cons t meow-normal-state-keymap)))))
        (pcase-dolist (`(,key . ,command) keys)
          (should-not (eq (key-binding (kbd key)) command)))))))

(ert-deftest zen-agent-insert-returns-to-the-prompt ()
  (cl-letf (((symbol-function 'meow-insert) #'ignore))
    (zen-test/with-agent
     (goto-char 5)
     (zen/agent-insert)
     (should (= (point) (point-max)))
     ;; Inside the prompt the cursor stays.
     (backward-char 3)
     (let ((here (point)))
       (zen/agent-insert)
       (should (= (point) here))))))

(ert-deftest zen-agent-follows-the-end-only-from-the-prompt ()
  (save-window-excursion
    (delete-other-windows)
    (zen-test/with-agent
     (switch-to-buffer (current-buffer))
     (let* ((window (selected-window)) (this-command nil)
            (last-command 'self-insert-command) (rests 0)
            (output (lambda () (save-excursion (goto-char (point-min)) (insert "more\n"))))
            (draw (lambda () (setq rests 0) (zen/agent-follow window) rests)))
       (cl-letf (((symbol-function 'zen/agent-rest) (lambda (_) (cl-incf rests)))
                 ((symbol-function 'pos-visible-in-window-p) #'ignore))
         (goto-char (point-max))
         (should (= (funcall draw) 1))
         (should (= (funcall draw) 0)) ; Nothing changed.
         (funcall output)
         (should (= (funcall draw) 1))
         ;; Reading above.
         (goto-char (point-min))
         (funcall output)
         (should (= (funcall draw) 0))
         ;; Scrolling down to the end resumes.
         (setq last-command 'scroll-up-command)
         (set-window-start window (1+ (point-min)))
         (cl-letf (((symbol-function 'pos-visible-in-window-p) (lambda (&rest _) t)))
           (should (= (funcall draw) 1)))
         (should (= (window-point window) (point-max)))
         ;; Scrolling up stops.
         (set-window-start window (point-min))
         (cl-letf (((symbol-function 'pos-visible-in-window-p) #'ignore))
           (should (= (funcall draw) 0)))
         (funcall output)
         (should (= (funcall draw) 0)))))))
