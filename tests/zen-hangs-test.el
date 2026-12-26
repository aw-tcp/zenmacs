;;; zen-hangs-test.el --- Endless loops that once froze Emacs -*- lexical-binding: t; -*-
;; Loaded by check.el.
(require 'cl-lib)
(require 'ert)
(require 'imenu)
(require 'popper)
(defvar zen/breadcrumb-cache)
(defvar zen/breadcrumb-state)
(defvar zen/breadcrumb-timer)
(defvar breadcrumb--last-update-tick)

(ert-deftest zen-warnings-popup-keeps-the-current-buffer ()
  ;; The native compiler reads warnings from the current buffer, so selecting
  ;; *Warnings* made it read its own output forever.
  (save-window-excursion
    (delete-other-windows)
    (let ((popper-window-height 5)
          (window (selected-window))
          (warnings (get-buffer-create "*Warnings*"))
          (help (get-buffer-create "*zen-test-popup*")))
      (unwind-protect
          (with-temp-buffer
            (let ((buffer (current-buffer)))
              (zen/popper-display warnings)
              (should (get-buffer-window warnings))
              (should (eq window (selected-window)))
              (should (eq buffer (current-buffer))))
            (zen/popper-display help)
            (should (eq help (window-buffer (selected-window)))))
        (kill-buffer warnings)
        (kill-buffer help)))))

(ert-deftest zen-breadcrumb-stops-when-nothing-changed ()
  ;; Drawing the path asked for an update, which drew the path again.
  (save-window-excursion
    (with-temp-buffer
      (insert "one\ntwo\n")
      (switch-to-buffer (current-buffer))
      (setq-local zen/breadcrumb-cache nil zen/breadcrumb-state nil)
      (let* ((zen/breadcrumb-timer nil) (calls 0)
             ;; New properties every time, as the click actions of the package.
             (compute (lambda () (cl-incf calls)
                        (propertize "path" 'keymap (make-sparse-keymap)))))
        (cl-letf (((symbol-function 'mode-line-window-selected-p) #'always))
          (should (equal "path" (zen/breadcrumb-lazily compute)))
          (should-not zen/breadcrumb-timer)
          (goto-char (point-min))
          (zen/breadcrumb-lazily compute)
          (should (timerp zen/breadcrumb-timer))
          (cancel-timer zen/breadcrumb-timer)
          (zen/breadcrumb-update (current-buffer) compute)
          (should (= calls 2))
          (zen/breadcrumb-lazily compute)
          (should-not zen/breadcrumb-timer))))))

(ert-deftest zen-breadcrumb-yields-to-the-keyboard ()
  (with-temp-buffer
    (setq-local breadcrumb--last-update-tick 7)
    (let ((slow (lambda (&rest _) (throw-on-input-for-test) 'index)))
      (cl-letf (((symbol-function 'throw-on-input-for-test) #'ignore))
        (let ((non-essential t))
          (should (eq 'index (zen/breadcrumb-yield slow t)))
          (should (= 7 breadcrumb--last-update-tick))))
      ;; What Emacs does when a key arrives.
      (cl-letf (((symbol-function 'throw-on-input-for-test)
                 (lambda () (when throw-on-input (throw throw-on-input t)))))
        (let ((non-essential t))
          (should-not (zen/breadcrumb-yield slow t))
          (should (= 0 breadcrumb--last-update-tick)))
        ;; Asked for by the user: never given up.
        (let ((non-essential nil))
          (should (eq 'index (zen/breadcrumb-yield slow t))))))))

(ert-deftest zen-eglot-starts-one-server-per-project ()
  (let* ((project (cons 'transient (file-name-as-directory
                                    (expand-file-name "demo" temporary-file-directory))))
         (process (make-process :name "EGLOT (demo/(js-mode))" :command '("sleep" "30")
                                :noquery t))
         (pipe (make-pipe-process :name "EGLOT (demo/(js-mode)) stderr" :noquery t)))
    (unwind-protect
        (progn
          (should (zen/eglot-running-p "sleep" project))
          (should-not (zen/eglot-running-p "clangd" project))
          (should-not (zen/eglot-running-p "sleep" (cons 'transient "/other/")))
          (delete-process process)
          (should-not (zen/eglot-running-p "sleep" project)))
      (when (process-live-p process) (delete-process process))
      (delete-process pipe))))

(provide 'zen-hangs-test)
;;; zen-hangs-test.el ends here
