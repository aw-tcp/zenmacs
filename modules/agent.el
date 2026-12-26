;;; agent.el -*- lexical-binding: t; -*-
;; Generated from agent.org -- do not edit.

(use-package agent-shell
  :ensure t
  :bind ("C-c a" . zen/start-agent)
  :custom
  (agent-shell-header-style 'text)
  ;; The conversation opens on the right and stays there when a link is followed.
  (agent-shell-display-action
   '((display-buffer-reuse-window display-buffer-in-direction)
     (direction . right) (window-width . 0.45)))
  (agent-shell-file-display-action
   '((display-buffer-reuse-window display-buffer-use-some-window)
     (inhibit-same-window . t)))
  :hook (agent-shell-mode . meow-insert-mode) ; start ready to type
  :init
  (defun zen/installed-agents ()
    "Return the agents whose program is installed."
    (seq-filter (lambda (maker)
                  (when-let* ((config (ignore-errors (funcall maker)))
                              (make-client (map-elt config :client-maker))
                              (client (ignore-errors
                                        (funcall make-client (current-buffer))))
                              (command (map-elt client :command)))
                    (executable-find command)))
                (agent-shell-default-agent-config-makers)))

  (defun zen/start-agent ()
    "Start a new conversation with `zen/agent', or with one chosen now."
    (interactive)
    (require 'agent-shell)
    (unless (or zen/agent (zen/installed-agents))
      (user-error "No agent found; see the manual of Agent Shell"))
    (agent-shell--dwim :new-shell t))

  (defun zen/agent-to-prompt ()
    "Go to the end of the prompt, unless point is already in it."
    (unless (comint-after-pmark-p)
      (meow--cancel-selection)
      (goto-char (point-max))))

  (defun zen/agent-insert ()
    "Type before the cursor, or at the prompt when reading the conversation."
    (interactive)
    (zen/agent-to-prompt)
    (meow-insert))

  (defun zen/agent-append ()
    "Type after the cursor, or at the prompt when reading the conversation."
    (interactive)
    (zen/agent-to-prompt)
    (meow-append))

  (defun zen/agent-scrolling-p ()
    "Whether the last command scrolled a window."
    ;; Emacs clears `this-command' before drawing the result of a command.
    (let ((command (or this-command last-command)))
      (and (symbolp command)
           (or (get command 'scroll-command)
               (memq command '(pixel-scroll-interpolate-up
                               pixel-scroll-interpolate-down))))))

  (defun zen/agent-rest (window)
    "Put the end of the conversation on the last line of WINDOW.
A conversation shorter than the window starts at its top."
    (with-selected-window window
      (save-excursion
        (set-window-vscroll nil 0 t)
        (goto-char (point-max))
        (recenter -1))))

  (defun zen/agent-follow (window)
    "Keep the conversation in WINDOW in place, right before it is drawn.
With the cursor in the prompt, or after scrolling down to the end, the window
follows the output.  Anywhere else it stays where the reader left it, but never
with a gap below the end."
    (when (and (window-live-p window)
               (derived-mode-p 'agent-shell-mode))
      (pcase-let*
          ((`(,buffer ,follow ,position . ,content)
            (window-parameter window 'zen/agent-follow))
           (known (eq buffer (current-buffer)))
           (process (get-buffer-process (current-buffer)))
           (place (lambda () (cons (window-start window) (window-vscroll window t))))
           (now (list (buffer-modified-tick) (window-body-height window t)
                      (window-body-width window t)))
           (moved (not (and known (equal position (funcall place)))))
           (changed (or moved (not (equal content now))))
           (scrolled (and known moved (zen/agent-scrolling-p)))
           (ends nil))
        (save-restriction
          (widen)
          (setq ends (and changed (pos-visible-in-window-p (point-max) window)))
          (setq follow
                (cond (scrolled ends)
                      ((and known (zen/agent-scrolling-p)) follow)
                      (t (>= (window-point window)
                             (if process (process-mark process) (point-max))))))
          (when (and follow scrolled process
                     (< (window-point window) (process-mark process)))
            (set-window-point window (point-max)))
          (when (and changed (or follow ends))
            (zen/agent-rest window)))
        (set-window-parameter window 'zen/agent-follow
                              `(,(current-buffer) ,follow ,(funcall place) . ,now)))))

  (defun zen/agent-follow-setup ()
    "Keep the conversation of this buffer in place."
    (add-hook 'pre-redisplay-functions #'zen/agent-follow nil t))
  (add-hook 'agent-shell-mode-hook #'zen/agent-follow-setup)
  :config
  (setq agent-shell-preferred-agent-config zen/agent
        agent-shell-agent-configs #'zen/installed-agents)

  (define-keymap :keymap agent-shell-mode-map
    ;; Comint takes these two from the leader.
    "C-c SPC" #'execute-extended-command
    "C-c ." #'embark-dwim
    "<remap> <meow-insert>" #'zen/agent-insert
    "<remap> <meow-append>" #'zen/agent-append)

  ;; Bound in normal state only, so the prompt still takes these characters.
  (pcase-dolist (`(,key . ,command)
                 '(("{" . comint-previous-prompt)
                   ("}" . comint-next-prompt)
                   ("(" . agent-shell-ui-backward-block)
                   (")" . agent-shell-ui-forward-block)
                   ("Z" . agent-shell-ui-toggle-all-fragments)
                   ("!" . agent-shell-jump-to-latest-permission-button-row)))
    (keymap-set meow-normal-state-keymap key
                `(menu-item "" ,command
                            :filter ,(lambda (command)
                                       (and (derived-mode-p 'agent-shell-mode)
                                            command))))))
