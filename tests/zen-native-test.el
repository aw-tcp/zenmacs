;;; zen-native-test.el --- The keys of Emacs, with better commands -*- lexical-binding: t; -*-
(require 'ert)
(require 'dired)
(require 'zen-native)

(ert-deftest zen-native-commands-exist-and-are-on-their-keys ()
  (with-temp-buffer
    (pcase-dolist (`(,native . ,better) zen/better-commands)
      (ert-info ((symbol-name native))
        (should (commandp better))
        (should (eq better (command-remapping native)))))
    (pcase-dolist (`(,key . ,command) zen/better-keys)
      (ert-info (key)
        (should (commandp command))
        (should (eq command (key-binding (kbd key))))))))

(ert-deftest zen-native-search-follows-the-buffer ()
  (with-temp-buffer
    (should (eq #'consult-line (key-binding (kbd "C-s"))))
    ;; A macro would stop at the list.
    (let ((executing-kbd-macro [?a])) (should (eq #'isearch-forward (key-binding (kbd "C-s")))))
    (let ((defining-kbd-macro t)) (should (eq #'isearch-forward (key-binding (kbd "C-s")))))
    ;; Consult reads all the lines first, and would freeze on a huge log.
    (insert "text")
    (let ((zen/isearch-limit 1)) (should (eq #'isearch-forward (key-binding (kbd "C-s")))))
    ;; The buffer of a PDF is not its text.
    (let ((major-mode 'pdf-view-mode))
      (should (eq #'isearch-forward (key-binding (kbd "C-s")))))
    (let ((major-mode 'Info-mode)) (should (eq #'consult-info (key-binding (kbd "C-s"))))))
  ;; Consult refuses the minibuffer.
  (with-current-buffer (window-buffer (minibuffer-window))
    (should (eq #'isearch-forward (key-binding (kbd "C-s"))))))

(ert-deftest zen-native-keeps-the-searches-of-dired ()
  (with-temp-buffer
    (use-local-map dired-mode-map)
    (should (eq #'consult-line (key-binding (kbd "C-s"))))
    (should (eq #'dired-isearch-filenames (key-binding (kbd "M-s f C-s"))))
    (should (eq #'dired-do-isearch (key-binding (kbd "M-s a C-s"))))))

(provide 'zen-native-test)
;;; zen-native-test.el ends here
