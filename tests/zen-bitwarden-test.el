;;; zen-bitwarden-test.el --- Passwords, with a false rbw -*- lexical-binding: t; -*-
(require 'ert)
(require 'cl-lib)
(require 'auth-source)
(require 'url-parse)
(defvar zen/bitwarden-program "rbw")
(defvar zen/bitwarden-seconds 45)
;; The module only adds functions and keys, so load all of it.
(let ((auth-sources nil)) (load (expand-file-name "modules/bitwarden.el" zen-test/root) nil t))

(defmacro zen-test/with-vault (&rest body)
  "Run BODY with a false rbw, open while the file `open' exists in `vault'."
  `(let* ((vault (file-name-as-directory (make-temp-file "zen-vault-" t)))
          (zen/bitwarden-program (expand-file-name "rbw" vault))
          (auth-sources '(zen/bitwarden))
          (open (expand-file-name "open" vault)))
     (unwind-protect
         (progn
           (write-region
            (format "#!/bin/sh
cd %s || exit 1
echo \"$*\" >>calls
case $1 in
unlocked) [ -e open ] ;;
unlock) : >open ;;
lock) rm -f open ;;
list) cat <<'END'
[{\"id\":\"1\",\"name\":\"GitHub\",\"user\":\"me\",\"folder\":null,\"uris\":[\"https://github.com/login\"],\"type\":\"Login\"},
 {\"id\":\"2\",\"name\":\"api.github.com\",\"user\":\"me^forge\",\"folder\":null,\"uris\":[],\"type\":\"Login\"},
 {\"id\":\"3\",\"name\":\"api.github.com\",\"user\":\"other\",\"folder\":null,\"uris\":[],\"type\":\"Login\"},
 {\"id\":\"4\",\"name\":\"Card\",\"user\":null,\"folder\":null,\"uris\":[],\"type\":\"Card\"}]
END
;;
get) [ \"$2\" = 3 ] && { echo 'rbw get: broken' >&2; exit 1; }; echo \"sécret-$2 \" ;;
code) echo 123456 ;;
esac
" (shell-quote-argument vault)) nil zen/bitwarden-program nil 'quiet)
           (set-file-modes zen/bitwarden-program #o700)
           (write-region "" nil open nil 'quiet)
           (auth-source-forget-all-cached)
           ,@body)
       (auth-source-forget-all-cached)
       (delete-directory vault t))))

(defun zen-test/vault-calls (vault)
  "Return what was asked from the false rbw in VAULT."
  (with-temp-buffer (insert-file-contents (expand-file-name "calls" vault)) (buffer-string)))

(ert-deftest zen-bitwarden-gives-only-the-exact-host ()
  (zen-test/with-vault
   (let ((found (auth-source-search :host "api.github.com" :user "me^forge" :max 5)))
     (should (= 1 (length found)))
     ;; The password is read when it is used, not before.
     (should-not (string-match-p "^get" (zen-test/vault-calls vault)))
     (should (equal "sécret-2 " (auth-info-password (car found)))))
   (should (equal "me" (plist-get (car (auth-source-search :host "github.com")) :user)))
   (should (= 2 (length (auth-source-search :host "api.github.com" :max 5))))
   ;; Parts of a name, other users and no host at all.
   (should-not (auth-source-search :host "hub.com"))
   (should-not (auth-source-search :host "git"))
   (should-not (auth-source-search :host "github.com" :user "you"))
   (should-not (auth-source-search :host t :max 5))
   (should-not (auth-source-search :user "me" :max 5))))

(ert-deftest zen-bitwarden-locked-never-asks ()
  (zen-test/with-vault
   (delete-file open)
   (should-not (auth-source-search :host "github.com"))
   (should-not (string-match-p "^unlock$\\|^list" (zen-test/vault-calls vault)))
   ;; Opening it forgets that nothing was found.
   (zen/bitwarden-open)
   (should (auth-source-search :host "github.com"))
   (zen/bitwarden-lock)
   (should-not (auth-source-search :host "github.com"))))

(ert-deftest zen-bitwarden-copies-for-a-while ()
  (zen-test/with-vault
   (let* ((copied (expand-file-name "copied" vault))
          (zen/bitwarden-seconds 1)
          (kill-ring nil)
          (interprogram-paste-function interprogram-paste-function))
     (cl-letf (((symbol-function 'completing-read)
                (lambda (_prompt table &rest args)
                  (should (eq t (nth 3 args))) ; No history.
                  (let ((names (all-completions "" table)))
                    (should (= 3 (length names)))
                    (seq-find (lambda (name) (string-prefix-p "GitHub" name)) names))))
               ((symbol-function 'zen/bitwarden--copy-command)
                (lambda () (list "sh" "-c" (format "cat >%s; exec sleep 30"
                                                   (shell-quote-argument copied))))))
       (zen/bitwarden-password)
       (should-not (zen/bitwarden--clipboard-free-p))
       (with-timeout (5 (ert-fail "Still in the clipboard"))
         (while (not (zen/bitwarden--clipboard-free-p)) (accept-process-output nil 0.1)))
       (should (equal "sécret-1 " (with-temp-buffer (insert-file-contents copied) (buffer-string))))
       (should-not kill-ring)
       (with-current-buffer (messages-buffer)
         (should-not (save-excursion (goto-char (point-min)) (search-forward "sécret" nil t))))))))

(ert-deftest zen-bitwarden-says-the-error ()
  (zen-test/with-vault
   (should (equal '(user-error "rbw get: broken")
                  (should-error (zen/bitwarden--call "get" "3"))))
   (let ((zen/bitwarden-program "zen-no-such-program"))
     (should-not (auth-source-search :host "github.com"))
     (should-error (zen/bitwarden-open) :type 'user-error))))
