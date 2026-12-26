fundamental-mode

(today (format-time-string "%Y-%m-%d"))
(now (format-time-string "%Y-%m-%d %H:%M"))

prog-mode

(todo (if (derived-mode-p 'lisp-data-mode) ";; " comment-start)
      (if (string-suffix-p " " comment-start) "" " ") "TODO: " q)

org-mode

(src "#+begin_src " p n r n "#+end_src" :post (org-edit-src-code))
(el "#+begin_src emacs-lisp" n q n "#+end_src")
(quote "#+begin_quote" n q n "#+end_quote")
