;;; completion.el -*- lexical-binding: t; -*-
;; Generated from completion.org -- do not edit.

(use-package vertico
  :ensure t
  :custom
  (vertico-scroll-margin 0) ;; Different scroll margin
  (vertico-count 20) ;; Show more candidates
  (vertico-resize t) ;; Grow and shrink the Vertico minibuffer
  (vertico-cycle t) ;; Enable cycling for `vertico-next/previous'
  (vertico-count-format '("%-8s " . "[%s/%s]"))
  :config
  ;; Mark the current candidate with a prompt, as in the desktop launcher.
  (cl-defmethod vertico--format-candidate :around (cand prefix suffix index start)
    (cl-call-next-method
     cand
     (concat (if (= index vertico--index) (propertize "> " 'face 'minibuffer-prompt) "  ")
             prefix)
     suffix index start))
  (vertico-mode 1))

(use-package vertico-directory
  :ensure nil
  :after vertico
  :demand t
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

(use-package vertico-repeat
  :ensure nil
  :after vertico
  :demand t
  :hook (minibuffer-setup . vertico-repeat-save))

(use-package orderless
  :ensure t
  :demand t
  :custom
  (orderless-matching-styles '(orderless-literal orderless-regexp))
  (orderless-style-dispatchers '(orderless-kwd-dispatch orderless-affix-dispatch))
  (orderless-component-separator #'orderless-escapable-split)
  (orderless-smart-case t) ; An uppercase letter makes the term case-sensitive.
  (completion-ignore-case t)
  (read-buffer-completion-ignore-case t)
  (read-file-name-completion-ignore-case t)
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles partial-completion)))) ; /u/s/e → /usr/share/emacs
  (completion-pcm-leading-wildcard t)
  :config
  ;; In Corfu, a single short term only matches prefixes: less noise, more
  ;; speed.  With 4 letters or several terms it matches anywhere again.
  (defun zen/orderless-short-prefix (component index total)
    "Match COMPONENT as a prefix if short and alone (INDEX, TOTAL)."
    (and (= index 0) (= total 1) (length< component 4)
         (cons #'orderless-literal-prefix component)))
  (orderless-define-completion-style zen/orderless-corfu
    "Orderless for automatic completion."
    (orderless-style-dispatchers '(zen/orderless-short-prefix orderless-affix-dispatch))
    (orderless-matching-styles '(orderless-literal orderless-regexp)))
  (defun zen/corfu-completion-styles ()
    "Use the Orderless style tuned for Corfu, including with Eglot."
    (setq-local completion-styles '(zen/orderless-corfu basic)
                completion-category-defaults nil))
  (add-hook 'corfu-mode-hook #'zen/corfu-completion-styles))

(use-package marginalia
  :ensure t
  ;; Bind `marginalia-cycle' locally in the minibuffer.  To make the binding
  ;; available in the *Completions* buffer, add it to the
  ;; `completion-list-mode-map'.
  :bind (:map minibuffer-local-map
              ("M-A" . marginalia-cycle))

  ;; The :init section is always executed.
  :init

  ;; Marginalia must be activated in the :init section of use-package such that
  ;; the mode gets enabled right away. Note that this forces loading the
  ;; package.
  (marginalia-mode))

(use-package nerd-icons-completion
  :ensure t
  :after marginalia
  :config
  (nerd-icons-completion-mode)
  (add-hook 'marginalia-mode-hook #'nerd-icons-completion-marginalia-setup))

(use-package corfu
  :ensure t
  :demand t
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-cycle t)
  (corfu-preselect 'prompt) ; RET only accepts an explicitly selected item.
  (corfu-count 12)
  (corfu-popupinfo-delay '(0.6 . 0.2))
  (tab-always-indent 'complete)
  (text-mode-ispell-word-completion nil) ; Jinx handles spelling.
  :bind (:map corfu-map
              ("TAB" . corfu-next)
              ("<tab>" . corfu-next)
              ("S-TAB" . corfu-previous)
              ("<backtab>" . corfu-previous)
              ("M-SPC" . corfu-insert-separator))
  :config
  (global-corfu-mode 1)
  (corfu-popupinfo-mode 1) ; Documentation next to the item.
  (corfu-history-mode 1)
  (add-to-list 'savehist-additional-variables 'corfu-history)
  ;; Esc closes the popup and returns to Meow normal state.
  (add-hook 'meow-insert-exit-hook #'corfu-quit))

;; Icons by kind (function, variable, file...), including Cape sources.
(use-package nerd-icons-corfu
  :ensure t
  :after corfu
  :config
  (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

(use-package cape
  :ensure t
  :demand t
  :config
  ;; Last in the list: used only when the mode has nothing to offer.
  (add-hook 'completion-at-point-functions #'cape-file 80)
  (add-hook 'completion-at-point-functions #'cape-dabbrev 90))

(use-package tempel
  :ensure t
  :demand t
  :bind (("M-+" . tempel-complete)
         :map tempel-map
         ("TAB" . tempel-next)
         ("<tab>" . tempel-next)
         ("S-TAB" . tempel-previous)
         ("<backtab>" . tempel-previous))
  :custom
  (tempel-path (locate-user-emacs-file "templates.eld"))
  :config
  (defun zen/tempel-setup ()
    "Offer the snippet whose name was just typed before other candidates."
    (setq-local completion-at-point-functions
                (cons #'tempel-expand
                      (remq #'tempel-expand completion-at-point-functions))))
  (dolist (hook '(conf-mode-hook prog-mode-hook text-mode-hook
                  eglot-managed-mode-hook))
    (add-hook hook #'zen/tempel-setup)))

(use-package tempel-collection
  :ensure t
  :after tempel
  :demand t)

(defvar zen/jinx-excluded-modes
  '(yaml-ts-mode yaml-mode toml-ts-mode sgml-mode html-ts-mode nxml-mode)
  "Modes derived from `text-mode' that are not documents.")

(defun zen/jinx-maybe ()
  "Check spelling unless the buffer is code or data."
  (unless (derived-mode-p zen/jinx-excluded-modes)
    (jinx-mode 1)))

(use-package jinx
  :ensure t
  :custom
  (jinx-languages zen/spell-languages)
  :commands (jinx-correct jinx-next jinx-previous)
  :hook (text-mode . zen/jinx-maybe))
