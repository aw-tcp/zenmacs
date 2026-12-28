;;; zen-surround.el --- Add, change and remove pairs -*- lexical-binding: t; -*-

(require 'subr-x)

(defconst zen/surround--pairs
  '((?\( . ?\)) (?\[ . ?\]) (?{ . ?}) (?< . ?>))
  "Characters that close with another one.")

(defun zen/surround--pair (char)
  "Return the pair that CHAR, either of its ends, belongs to, as (OPEN . CLOSE)."
  (or (assq char zen/surround--pairs) (rassq char zen/surround--pairs) (cons char char)))

(defun zen/surround--string (start)
  "Return the ends of the string at START as (OPEN . CLOSE), or nil.
Only of one character: the three quotes of Python are left alone."
  (when-let* ((end (ignore-errors (scan-sexps start 1)))
              ((eq (char-after start) (char-before end)))
              ;; Python marks the third one as the start.
              ((not (eq (char-before start) (char-after start))))
              ((not (and (> (- end start) 5)
                         (eq (char-after start) (char-after (1+ start)))))))
    (cons start (1- end))))

(defun zen/surround--around ()
  "Return the closest pair around point, as the positions of (OPEN . CLOSE)."
  (let* ((state (syntax-ppss))
         (open (nth 1 state)))
    (or (and (nth 3 state) (zen/surround--string (nth 8 state)))
        (when-let* ((open) (end (ignore-errors (scan-lists open 1 0)))) (cons open (1- end)))
        (user-error "No brackets or quotes around the cursor"))))

(defun zen/surround (char)
  "Put the selection between CHAR and its pair.
Without a selection, change the brackets or quotes around the cursor to CHAR, or
remove them with DEL."
  (interactive (list (read-char (if (use-region-p) "Surround with: "
                                  "Change the pair to, or DEL to remove it: "))))
  (barf-if-buffer-read-only)
  (let ((pair (zen/surround--pair char))
        (remove (memq char '(?\d ?\b))))
    (when (memq char '(?\e ?\r)) (user-error "Nothing changed"))
    (cond
     ((and (use-region-p) remove) (user-error "Let the selection go to remove a pair"))
     ((use-region-p)
      (let ((start (region-beginning)) (end (copy-marker (region-end))))
        ;; A selected line ends after its newline; the pair belongs before it.
        (save-excursion
          (goto-char end)
          (when (and (bolp) (> end start)) (forward-char -1))
          (insert (cdr pair))
          (goto-char start)
          (insert (car pair)))
        (set-marker end nil)
        (deactivate-mark)))
     (t
      (pcase-let ((`(,open . ,close) (zen/surround--around)))
        ;; The end first, so the start does not move.
        (save-excursion
          (dolist (side (list (cons close (cdr pair)) (cons open (car pair))))
            (goto-char (car side))
            (delete-char 1)
            (unless remove (insert (cdr side))))))))))

(provide 'zen-surround)
;;; zen-surround.el ends here
