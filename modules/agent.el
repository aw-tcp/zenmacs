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

(declare-function agent-shell-insert "agent-shell")
(declare-function agent-shell-prompt-queue "agent-shell-prompt-queue" (prompt))
(declare-function flymake-diagnostics "flymake" (&optional beg end))
(declare-function flymake-diagnostic-beg "flymake" (diag))
(declare-function flymake-diagnostic-text "flymake" (diag &optional parts))

(defun zen/agent-place (start end)
  "Say which lines go from START to END, and quote them."
  (let* ((name (if buffer-file-name
                   (if-let* ((project (project-current)))
                       (file-relative-name buffer-file-name (project-root project))
                     (abbreviate-file-name buffer-file-name))
                 (buffer-name)))
         (text (string-trim-right (buffer-substring-no-properties start end)))
         ;; Longer than any fence inside the text.
         (fence (make-string (apply #'max 3 (mapcar (lambda (run) (1+ (length run)))
                                                    (let (runs (from 0))
                                                      (while (string-match "`\\{3,\\}" text from)
                                                        (push (match-string 0 text) runs)
                                                        (setq from (match-end 0)))
                                                      runs)))
                             ?`)))
    (format "%s, lines %d to %d:\n\n%s\n%s\n%s" name
            (line-number-at-pos start t) (line-number-at-pos (max start (1- end)) t)
            fence text fence)))

(defun zen/agent-bounds ()
  "Return the selection, or the function here, or else the paragraph."
  (cond ((use-region-p) (cons (region-beginning) (region-end)))
        ((and (derived-mode-p 'prog-mode)
              (when-let* ((bounds (bounds-of-thing-at-point 'defun))
                          ((<= (car bounds) (point) (cdr bounds))))
                bounds)))
        ((bounds-of-thing-at-point 'paragraph))
        (t (user-error "Nothing here to ask about"))))

(defun zen/agent-send (text)
  "Send TEXT to the agent of this project, or to a new one."
  ;; Before anything leaves this buffer: the folder may be private.
  (when (fboundp 'zen/refuse-agent) (zen/refuse-agent))
  (require 'agent-shell)
  (unless (or zen/agent (zen/installed-agents))
    (user-error "No agent found; see the manual of Agent Shell"))
  (let* ((shell (agent-shell--shell-buffer))
         (state (buffer-local-value 'agent-shell--state shell))
         (ready (map-nested-elt state '(:session :id))))
    (with-current-buffer shell
      (if (and ready (shell-maker-busy))
          (progn (agent-shell-prompt-queue text)
                 (message "The agent is busy: it answers next"))
        (let* ((start (and ready (agent-shell--prompt-input-start)))
               (draft (and start (not (string-blank-p
                                       (buffer-substring-no-properties start (point-max)))))))
          (agent-shell-insert :text (if draft (concat "\n\n" text) text)
                              :submit (not draft) :shell-buffer shell))))))

(defun zen/agent-problems ()
  "Return the errors and warnings selected or on this line, the first one first."
  (let ((start (if (use-region-p) (region-beginning) (pos-bol)))
        (end (if (use-region-p) (region-end) (min (point-max) (1+ (pos-eol))))))
    (sort (and (bound-and-true-p flymake-mode) (flymake-diagnostics start end))
          :key #'flymake-diagnostic-beg)))

(defun zen/agent-fix ()
  "Ask the agent to fix the errors and warnings selected or on this line."
  (interactive)
  (let* ((problems (or (zen/agent-problems) (user-error "No problem on this line")))
         (bounds (save-mark-and-excursion
                   (goto-char (flymake-diagnostic-beg (car problems)))
                   (zen/agent-bounds)))
         (list (mapconcat (lambda (problem)
                            (format "- line %d: %s"
                                    (line-number-at-pos (flymake-diagnostic-beg problem) t)
                                    (flymake-diagnostic-text problem)))
                          problems "\n"))
         (place (zen/agent-place (car bounds) (cdr bounds))))
    ;; The agent reads the file from the disk.
    (when (and buffer-file-name (buffer-modified-p)) (save-buffer))
    (zen/agent-send (format "Fix this, and look for the cause instead of hiding it:\n\n%s\n\nIt is in %s"
                            list place))))

(defun zen/agent-explain ()
  "Ask the agent to explain the selection, or the function here."
  (interactive)
  (let ((bounds (zen/agent-bounds)))
    (zen/agent-send (concat "Explain this: what it does, why it is like this and what could go wrong. "
                            "Do not change any file.\n\n"
                            (zen/agent-place (car bounds) (cdr bounds))))))

(defun zen/agent-ask (question)
  "Ask the agent a QUESTION about the selection, or the function here."
  (interactive (list (read-string "Ask about this: ")))
  (when (string-blank-p question) (user-error "Nothing to ask"))
  (let ((bounds (zen/agent-bounds)))
    (zen/agent-send (concat question "\n\nIt is about "
                            (zen/agent-place (car bounds) (cdr bounds))))))

(defun zen/agent-review ()
  "Ask the agent to review the commit at point in Magit, or the changes not committed."
  (interactive)
  (let ((root (or (locate-dominating-file default-directory ".git")
                  (user-error "Not in a Git repository")))
        (commit (and (derived-mode-p 'magit-mode) (fboundp 'magit-commit-at-point)
                     (magit-commit-at-point))))
    (unless commit
      (save-some-buffers nil (lambda () (and buffer-file-name (file-in-directory-p buffer-file-name root))))
      (when (let ((default-directory root))
              (string-empty-p (shell-command-to-string "git status --porcelain")))
        (user-error "No changes to review")))
    ;; It reads the changes by itself, so a big one does not fill the conversation.
    (zen/agent-send
     (concat "Review "
             (if commit (format "the commit %s" commit)
               "the changes not committed in this repository, also the new files")
             ". Say first what is wrong, with the file and the line, the worst first; then what "
             "could be simpler. If it is good, say so. Do not change any file."))))

(defvar-keymap zen/agent-map
  :doc "Questions to the agent about this place."
  "a" #'zen/agent-ask
  "e" #'zen/agent-explain
  "f" #'zen/agent-fix
  "r" #'zen/agent-review)
(zen/leader-group "A" "agent" zen/agent-map)
