;;; zen-languages.el --- One table for every language -*- lexical-binding: t; -*-

;; The language server, the REPL, how to run a file and how to test it, all in one place.
;; Eglot, SPC R, the menu of `?' and the doctor read it.

(require 'seq)

(defvar zen/languages
  ;; Bash without line editing, where a tab in the code would ask for completions,
  ;; and without ~/.bashrc, whose prompt may be drawn for a real terminal.
  '((python :modes (python-base-mode) :server "ty"
            :repl python :run (zen/run--python file) :test zen/test--python)
    (c :modes (c-ts-base-mode c-mode c++-mode) :server "clangd"
       :run zen/run--c :test zen/test--c)
    (rust :modes (rust-ts-mode) :server "rust-analyzer"
          :run ("cargo" "run") :test zen/test--rust)
    (go :modes (go-ts-mode) :server "gopls"
        :run ("go" "run" ".") :test zen/test--go)
    ;; TypeScript 7 ships its own native server.  Node drops the types by itself.
    (typescript :modes (typescript-ts-base-mode) :server "tsc"
                :run ("node" file) :test zen/test--js)
    (javascript :modes (js-base-mode) :server "tsc"
                :repl ("node" "--interactive") :run ("node" file) :test zen/test--js)
    (java :modes (java-ts-mode java-mode) :server "jdtls"
          :repl ("jshell" "-") :run ("java" file) :test zen/test--java)
    (ruby :modes (ruby-base-mode) :server ("ruby-lsp")
          :repl ("irb" "--inf-ruby-mode") :run ("ruby" file) :test zen/test--ruby)
    (php :modes (php-ts-mode php-mode) :server ("intelephense" "--stdio")
         :run ("php" file) :test zen/test--php)
    (elixir :modes (elixir-ts-mode elixir-mode) :server ("elixir-ls")
            :run ("elixir" file) :test zen/test--elixir)
    (lua :modes (lua-ts-mode lua-mode) :server "lua-language-server"
         :repl ("lua" "-i") :run ("lua" file))
    (shell :modes (sh-base-mode) :server "bash-language-server"
           :repl ("bash" "--noediting" "--norc") :run ("bash" file))
    (emacs-lisp :modes (emacs-lisp-mode) :repl emacs-lisp :test zen/test--elisp)
    ;; Eglot has no entry for this one.  Some systems leave the server out of Qt; without
    ;; it nothing starts and qmllint checks the file instead.
    (qml :modes (qml-ts-mode) :server ("qmlls"))
    (html :modes (html-mode) :server "vscode-html-language-server")
    (css :modes (css-base-mode) :server "vscode-css-language-server")
    (json :modes (json-ts-mode) :server "vscode-json-language-server")
    (yaml :modes (yaml-ts-mode) :server "yaml-language-server")
    (docker :modes (dockerfile-ts-mode) :server "docker-langserver"))
  "What Zenmacs does in each language, as (NAME PROPERTY VALUE...).
The properties are all optional but the first:

:modes   The major modes; the ones derived from them count.
:server  Program that must be installed to start Eglot, which knows its arguments.
         A list (PROGRAM ARGUMENT...) tells Eglot the whole command.
:repl    Interactive program, as (PROGRAM ARGUMENT...).
:run     How to run a file, as (PROGRAM ARGUMENT...).  The symbol `file' is its path; any
         other one is a function that returns the text.  A function instead of the list
         returns the whole shell command.
:test    Function that finds the tests.  It receives `point', `file' or `all' and returns
         (FOLDER PROGRAM ARGUMENT...), or a function that runs them itself.

Add to it with `zen/language', from config.el.")

(defun zen/language (name &rest properties)
  "Add the language NAME to `zen/languages', or change its PROPERTIES.
For example, after installing a mode for Zig:

  (zen/language \\='zig :modes \\='(zig-ts-mode) :server \"zls\"
                :run \\='(\"zig\" \"run\" file))"
  (let ((old (copy-sequence (alist-get name zen/languages))))
    (while properties
      (setq old (plist-put old (pop properties) (pop properties))))
    (unless (plist-get old :modes) (error "The language %s needs its :modes" name))
    ;; First, so that it wins over the ones that share a mode.
    (setq zen/languages (cons (cons name old) (assq-delete-all name zen/languages)))
    (zen/language--teach-eglot)
    name))

(defun zen/language-get (property)
  "Return the PROPERTY of the language of this buffer, or nil."
  (plist-get (cdr (seq-find (lambda (entry) (derived-mode-p (plist-get (cdr entry) :modes)))
                            zen/languages))
             property))

(defun zen/language--program (server)
  "Return the program of SERVER, a value of :server."
  (if (consp server) (car server) server))

(defun zen/language-server ()
  "Return the program of the language server for this buffer, or nil."
  (zen/language--program (zen/language-get :server)))

(defvar eglot-server-programs)
(defun zen/language--teach-eglot ()
  "Give Eglot the servers of `zen/languages' written as whole commands."
  (with-eval-after-load 'eglot
    (dolist (entry zen/languages)
      (let ((server (plist-get (cdr entry) :server)))
        (when (consp server)
          (add-to-list 'eglot-server-programs (cons (plist-get (cdr entry) :modes) server)))))))

(provide 'zen-languages)
;;; zen-languages.el ends here
