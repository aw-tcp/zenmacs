;;; zen-tutor.el --- A guided tour of Zenmacs -*- lexical-binding: t; -*-

;; A panel on the side says what to try.  The keys are the real ones, used on a
;; practice project, and each step ends by itself once its commands ran.

(require 'cl-lib)
(require 'subr-x)

(defvar zen/modules)
(defvar zen/user-file)
(declare-function project-forget-project "project" (project-root))
(declare-function meow-tutor "meow-tutor")

(defvar zen/tutor-steps
  '((:title "One key for everything"
     :text "Zenmacs has two states. In Insert you type; {ESC} takes you to Normal, where the letters are commands. The mode line shows I or N.

In Normal, {SPC} starts every command: the first letter picks an object, the second an action. Stop halfway and a menu shows the rest.

Here k is help, and d the doctor, which lists what is missing in your system. {q} closes its window."
     :do (("SPC k d" zen/doctor "Open the doctor")))
    (:title "Forgot a key?"
     :text "You do not have to remember them. Search by what you want to do: type split, for example. It only shows the key, it runs nothing."
     :do (("SPC k g" zen/key-guide "Search the keys")))
    (:title "Open files"
     :text "This is a small practice project; nothing here matters. Find one of its files by name: type garden and press {RET}.

In every list, type any part of the names, in any order, and move with the arrows or {C-n} and {C-p}."
     :do (("SPC f p" consult-fd "Find garden.py")))
    (:title "Search"
     :text "Search the text of the whole project, or only of this file. Try the word water. The file follows while you move through the results; {RET} stays there and {ESC} goes back."
     :do (("SPC s s" consult-ripgrep "Search the project")
          ("SPC s l" consult-line "Search this file")
          ("SPC s i" consult-imenu "Jump to a function")))
    (:title "Buffers"
     :text "Every open file is a buffer, and it stays open when you leave it. Switch by name, or go back to the last one."
     :do (("SPC b b" consult-buffer "Switch buffer")
          ("SPC b a" mode-line-other-buffer "Return to the last one")))
    (:title "Windows"
     :text "Split the screen, go to the other half and close it. The buffer stays open.

{SPC w .} keeps the window keys active, to move and resize several at once."
     :do (("SPC w v" zen/split-right "Split to the right")
          ("SPC w a" zen/alternate-window "Go to the other window")
          ("SPC w 0" delete-window "Close this window")))
    (:title "Terminal" :module terminal
     :text "Each project has its own terminal. It opens as a popup at the bottom, like help and compilations, and one key hides or shows it.

You start typing in it; {ESC} goes back to Normal."
     :do (("SPC o t" zen/terminal "Open the terminal")
          ("SPC '" popper-toggle "Hide or show the popup")))
    (:title "Git" :module git
     :text "The practice project has a change that is not committed. Open its status, put the cursor on garden.py under Unstaged and press {TAB} to see the change.

{s} stages it, {c c} would commit it, {?} lists everything and {q} leaves."
     :do (("SPC v v" magit-status "Open the Git status")
          ("s" magit-stage "Stage garden.py")))
    (:title "Tasks and notes" :module org
     :text "The agenda shows your day. It is empty until you write something: {SPC o c t} writes a task from anywhere, with a link back to where you were.

{q} closes the agenda."
     :do (("SPC o a" zen/agenda "Open the agenda")))
    (:title "Make it yours"
     :text "Two files are yours, and updates never touch them. This one has the settings: fonts, modules, folders. {SPC f C} opens the other, for your own packages and keys.

Look at it and come back with {SPC b a}. Changes work after {SPC q r}, which restarts Emacs."
     :do (("SPC f c" zen/open-config "Open your settings"))))
  "Steps of the tour.
Each :do is a list of (KEYS COMMAND LABEL).  A step with a :module is left out
when the module is.")

(defconst zen/tutor--same '((magit-stage-files . magit-stage))
  "Commands that count as another one, as (COMMAND . STEP-COMMAND).
Magit runs one or the other depending on what is under the cursor.")

(defconst zen/tutor-end
  "That is the way everything works here: {SPC}, an object, an action.

From here on:

{SPC k g}  search a key
{SPC k ?}  quick start
{SPC a}    start a coding agent
{SPC q u}  update Zenmacs
{SPC k t}  this tour again

To edit faster, do the tutor of Meow, which teaches how to select and change text.

{SPC k t} closes this panel."
  "Text of the last page.")

(defvar zen/tutor--steps nil "Steps of the running tour, or nil.")
(defvar zen/tutor--index 0 "Number of the current step.")
(defvar zen/tutor--done nil "Commands of the current step already used.")
(defvar zen/tutor--watched nil "Commands being watched.")
(defvar zen/tutor--folder nil "Folder of the practice project.")
(defvar zen/tutor--sides nil "Value of `window-sides-vertical' before the tour.")

(defconst zen/tutor--buffer "*Zenmacs tutor*")
(defconst zen/tutor--done-file (locate-user-emacs-file "var/tutor-done")
  "Exists once the tour was finished.")

(defun zen/tutor-finished-p ()
  "Return non-nil if the tour was ever finished."
  (file-exists-p zen/tutor--done-file))

(defun zen/tutor--active-steps ()
  "Return the steps whose module is on."
  (seq-filter (lambda (step)
                (or (not (plist-get step :module))
                    (memq (plist-get step :module) zen/modules)))
              zen/tutor-steps))

;;; Practice project

(defconst zen/tutor--files
  '(("README.org" . "#+title: Garden

A practice project for the tour of Zenmacs.  Change anything you want.

* Plan
- Tomatoes like the sun
- Ferns like the shade
")
    ("garden.py" . "\"\"\"Say how much water a garden needs.\"\"\"

BEDS = {\"tomatoes\": 4, \"basil\": 2, \"ferns\": 1}


def water_for(plant, area=1):
    \"\"\"Litres of water a day for PLANT in an AREA.\"\"\"
    return BEDS[plant] * area


def total_water():
    return sum(water_for(plant) for plant in BEDS)


if __name__ == \"__main__\":
    print(total_water(), \"litres of water\")
"))
  "Files of the practice project.
Only garden.py says water: the results of a search come in any order, and the next
step happens in the file where it ends.")

(defun zen/tutor--make-project ()
  "Create the practice project from nothing and return its folder."
  ;; No file name repeats the one of the folder: searches look at the whole path.
  (let ((folder (file-name-as-directory (locate-user-emacs-file "var/tutor/practice"))))
    (zen/tutor--close-files folder)
    (when (file-directory-p folder) (delete-directory folder t))
    (make-directory folder t)
    (pcase-dolist (`(,name . ,text) zen/tutor--files)
      (write-region text nil (expand-file-name name folder) nil 'quiet))
    (if (not (executable-find "git"))
        (write-region "" nil (expand-file-name ".project" folder) nil 'quiet)
      (let ((default-directory folder))
        (call-process "git" nil nil nil "init" "--quiet")
        (call-process "git" nil nil nil "add" ".")
        ;; Works without a name in the settings of Git, and changes none.
        (call-process "git" nil nil nil "-c" "user.name=Zenmacs"
                      "-c" "user.email=tutor@localhost" "-c" "commit.gpgsign=false"
                      "commit" "--quiet" "--no-verify" "-m" "Plan the garden"))
      (with-temp-buffer
        (insert (string-replace "\"basil\": 2" "\"basil\": 3"
                                (alist-get "garden.py" zen/tutor--files nil nil #'equal)))
        (write-region nil nil (expand-file-name "garden.py" folder) nil 'quiet)))
    folder))

(defun zen/tutor--close-files (folder)
  "Close the buffers of the practice project in FOLDER without asking."
  (let ((folder (file-truename folder)))
    (dolist (buffer (buffer-list))
      (when-let* ((file (buffer-file-name buffer))
                  ((string-prefix-p folder (file-truename file))))
        (with-current-buffer buffer (set-buffer-modified-p nil))
        (kill-buffer buffer)))))

;;; Panel

(defun zen/tutor--insert (text)
  "Insert TEXT, drawing what is inside braces as a key.
Paragraphs are filled, but not lists of keys, and no line ends inside a key."
  (let ((start (point))
        (fill-nobreak-predicate
         (list (lambda () (and (eq (get-text-property (point) 'face) 'help-key-binding)
                               (eq (get-text-property (1- (point)) 'face)
                                   'help-key-binding))))))
    (insert text)
    (save-excursion
      (goto-char start)
      (while (re-search-forward "{\\([^}\n]+\\)}" nil t)
        (replace-match (propertize (match-string 1) 'face 'help-key-binding) t t)))
    (let ((end (copy-marker (point) t)))
      (goto-char start)
      (while (< (point) end)
        (let ((stop (copy-marker (or (save-excursion (search-forward "\n\n" end t)) end))))
          (unless (save-excursion (re-search-forward "[^ .]  +[^ ]" stop t))
            (fill-region (point) stop))
          (goto-char stop)))
      (goto-char end))))

(defun zen/tutor--draw ()
  "Draw the current step on the panel."
  (with-current-buffer (get-buffer-create zen/tutor--buffer)
    (unless (derived-mode-p 'special-mode)
      (special-mode)
      (setq-local mode-line-format nil
                  cursor-type nil
                  fill-column 42))
    (let ((inhibit-read-only t)
          (step (nth zen/tutor--index zen/tutor--steps))
          (title (lambda (text) (insert (propertize text 'face '(:inherit outline-1 :height 1.2))
                                        "\n\n"))))
      (erase-buffer)
      (insert (propertize (if step
                              (format "Zenmacs tour · %d of %d\n\n" (1+ zen/tutor--index)
                                      (length zen/tutor--steps))
                            "Zenmacs tour\n\n")
                          'face 'shadow))
      (if (not step)
          (progn (funcall title "Done") (zen/tutor--insert zen/tutor-end) (insert "\n"))
        (funcall title (plist-get step :title))
        (zen/tutor--insert (plist-get step :text))
        (insert "\n\n" (propertize "Try it" 'face 'bold) "\n\n")
        (pcase-dolist (`(,keys ,command ,label) (plist-get step :do))
          (let ((done (memq command zen/tutor--done)))
            (insert (propertize (if done "✓ " "· ") 'face (if done 'success 'shadow))
                    (propertize keys 'face 'help-key-binding) "  "
                    (propertize label 'face (if done 'shadow 'default)) "\n"))))
      (insert "\n")
      (when step
        (zen/tutor--insert "{SPC k t} skips, goes back or leaves.\n\n"))
      (insert-text-button "Tutor of Meow" 'action (lambda (_) (zen/tutor-meow))
                          'follow-link t)
      (goto-char (point-min))))
  (let ((window (display-buffer-in-side-window
                 (get-buffer zen/tutor--buffer)
                 '((side . right) (slot . 0) (window-width . 46) (dedicated . t)
                   ;; It stays when the other windows are closed.
                   (window-parameters (no-other-window . t)
                                      (no-delete-other-windows . t))))))
    (set-window-start window (with-current-buffer zen/tutor--buffer (point-min)))))

(defun zen/tutor-meow ()
  "Open the tutor of Meow in the main window."
  (interactive)
  (select-window (or (window-main-window) (selected-window)))
  (meow-tutor))

;;; Steps

(defun zen/tutor--used (command)
  "Note that COMMAND of the current step was used."
  (unless (memq command zen/tutor--done)
    (push command zen/tutor--done)
    ;; After the command: it may be opening windows or asking something.
    (run-with-idle-timer 0.3 nil #'zen/tutor--check zen/tutor--index)))

(defun zen/tutor--check (index)
  "Draw the panel, and go on if step INDEX is complete."
  (when (and zen/tutor--steps (= index zen/tutor--index))
    (if (active-minibuffer-window)
        ;; Wait for the end of the question.
        (run-with-timer 0.5 nil #'zen/tutor--check index)
      (zen/tutor--draw)
      (when (cl-every (lambda (entry) (memq (nth 1 entry) zen/tutor--done))
                      (plist-get (nth index zen/tutor--steps) :do))
        ;; Long enough to see the last mark.
        (run-with-timer 1 nil (lambda ()
                                (when (and zen/tutor--steps (= index zen/tutor--index))
                                  (zen/tutor--go (1+ index)))))))))

(defun zen/tutor--unwatch ()
  "Stop watching commands."
  (dolist (command zen/tutor--watched)
    (advice-remove command 'zen/tutor))
  (setq zen/tutor--watched nil))

(defun zen/tutor--go (index)
  "Show step INDEX."
  (zen/tutor--unwatch)
  (setq zen/tutor--index (max 0 (min index (length zen/tutor--steps)))
        zen/tutor--done nil)
  (pcase-dolist (`(,_ ,command ,_) (plist-get (nth zen/tutor--index zen/tutor--steps) :do))
    (dolist (watched (cons command (mapcar #'car (seq-filter
                                                  (lambda (same) (eq (cdr same) command))
                                                  zen/tutor--same))))
      (advice-add watched :before
                  (lambda (&rest _)
                    ;; Not when other code calls it, as with `delete-window'.
                    (when (memq watched (list this-command real-this-command))
                      (zen/tutor--used command)))
                  '((name . zen/tutor)))
      (push watched zen/tutor--watched)))
  (when (= zen/tutor--index (length zen/tutor--steps))
    (make-directory (file-name-directory zen/tutor--done-file) t)
    (write-region "" nil zen/tutor--done-file nil 'quiet))
  (zen/tutor--draw))

(defun zen/tutor-quit ()
  "Leave the tour and delete its practice project."
  (interactive)
  (zen/tutor--unwatch)
  (setq zen/tutor--steps nil
        window-sides-vertical zen/tutor--sides)
  (when-let* ((buffer (get-buffer zen/tutor--buffer)))
    (when-let* ((window (get-buffer-window buffer t))) (delete-window window))
    (kill-buffer buffer))
  (when zen/tutor--folder
    (zen/tutor--close-files zen/tutor--folder)
    (dolist (buffer (buffer-list))
      ;; The terminal, Git and the like.
      (when-let* (((not (buffer-file-name buffer)))
                  (folder (buffer-local-value 'default-directory buffer))
                  ((not (file-remote-p folder)))
                  ((file-in-directory-p folder zen/tutor--folder)))
        (let ((kill-buffer-query-functions nil)) (kill-buffer buffer))))
    (when (fboundp 'project-forget-project)
      (let ((inhibit-message t))
        (project-forget-project (abbreviate-file-name zen/tutor--folder))))
    (when (file-directory-p zen/tutor--folder)
      (delete-directory zen/tutor--folder t))
    (setq zen/tutor--folder nil)))

;;;###autoload
(defun zen/tutor ()
  "Start a guided tour of Zenmacs, or choose what to do with the one running."
  (interactive)
  (cond
   ((not zen/tutor--steps)
    (setq zen/tutor--steps (zen/tutor--active-steps)
          zen/tutor--folder (zen/tutor--make-project)
          ;; The popups at the bottom leave the panel whole.
          zen/tutor--sides window-sides-vertical
          window-sides-vertical t)
    (when (window-parameter (selected-window) 'window-side)
      (select-window (window-main-window)))
    (find-file (expand-file-name "README.org" zen/tutor--folder))
    (let ((ignore-window-parameters t)) (delete-other-windows))
    (zen/tutor--go 0))
   ((= zen/tutor--index (length zen/tutor--steps)) (zen/tutor-quit))
   (t
    (pcase (car (read-multiple-choice
                 "Tour"
                 '((?n "next") (?b "back") (?m "Meow tutor") (?q "quit the tour"))))
      (?n (zen/tutor--go (1+ zen/tutor--index)))
      (?b (zen/tutor--go (1- zen/tutor--index)))
      (?m (zen/tutor-meow))
      (?q (zen/tutor-quit))))))

(provide 'zen-tutor)
;;; zen-tutor.el ends here
