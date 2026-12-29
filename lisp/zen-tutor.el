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
     :text "Zenmacs has two states. In Insert you type; {ESC} takes you to Normal, where the letters are commands. The bottom of the window shows I or N, each in its color.

In Normal, {SPC} starts every command: the first letter picks an object, the second an action. Stop halfway and a menu shows the rest.

In lists such as folders, Git or the agenda, the letters are the ones Emacs has there, and {j} and {k} go down and up.

Here k is help, and d the doctor, which lists what is missing in your system. {q} closes its window."
     :do (("SPC k d" zen/doctor "Open the doctor")))
    (:title "Forgot a key?"
     :text "You do not have to remember them. Search by what you want to do: type split, for example. It only shows the key, it runs nothing.

{SPC SPC} runs any command by its name, and {C-g} gets you out of anything."
     :do (("SPC k g" zen/key-guide "Search the keys")))
    (:title "Open files"
     :text "This is a small practice project; nothing here matters. Find one of its files by name: type garden and press {RET}. The first file of a language may ask to install its grammar, for the colors: {y} does it.

In every list, type any part of the names, in any order, and move with the arrows or {C-n} and {C-p}.

{SPC f f} opens a file anywhere and {SPC f r} a recent one. There, {DEL} after a slash goes up a folder."
     :do (("SPC f p" consult-fd "Find garden.py")))
    (:title "Move and select" :file "garden.py"
     :text "Press {ESC} if the bottom does not show N. {h j k l} are the arrows.

First you select, then you act. {w} takes the word, {x} the line, and {x} again the next one. {g} lets go."
     :do (("w" meow-mark-word "Select a word")
          ("x" meow-line "Select a line")
          ("g" meow-cancel-selection "Let go")))
    (:title "Copy, paste, undo" :file "garden.py"
     :text "With something selected, a letter acts on it: {y} copies, or the line with nothing selected, {s} cuts, {c} changes it and {p} pastes.

{S} and a bracket or a quote puts the selection inside it. Without a selection it changes the pair around the cursor, and {DEL} removes it.

Select a line with {x}, copy it, paste it and undo that."
     :do (("y" meow-save "Copy the line")
          ("p" meow-yank "Paste it")
          ("u" meow-undo "Undo")))
    (:title "Write" :file "garden.py"
     :text "{A} opens a line below to write in it. Add a comment there: # and what you want, so that the code still works. {ESC} goes back to Normal, and then you save. Until then the name at the bottom is in italics.

{i} types before the cursor and {a} after it. While you type, a list offers how to go on: {TAB} accepts."
     :do (("A" meow-open-below "Write a comment")
          ("SPC f s" save-buffer "Save the file")))
    (:title "Nothing is lost" :file "garden.py"
     :text "Undo goes back as far as you want, even after closing the file. The tree shows every version: {b} and {f} walk through them, {RET} stays there and {q} leaves.

{SPC y} lists all you copied, to paste any of it."
     :do (("SPC o u" vundo "Open the undo tree")))
    (:title "Repeat an edit" :file "garden.py"
     :text "Record what you do once and repeat it as often as you want. Start, change a line, move to the next one and stop.

{<f4>} again repeats it. {SPC o k} lists the ones you recorded."
     :do (("<f3>" kmacro-start-macro-or-insert-counter "Start to record")
          ("<f4>" meow-end-or-call-kmacro "Stop")))
    (:title "Search"
     :text "Search the text of the whole project, or only of this file. Try the word water. The file follows while you move through the results; {RET} stays there and {ESC} goes back.

{SPC s .} opens the last list again where you left it, and {SPC s w} searches for the word at the cursor. {SPC j j} jumps to any text on the screen, and {SPC s r} replaces and shows the changes while you write them; {TAB} goes from the old text to the new one."
     :do (("SPC s s" consult-ripgrep "Search the project")
          ("SPC s l" consult-line "Search this file")
          ("SPC s i" consult-imenu "Jump to a function")))
    (:title "Buffers"
     :text "Every open file is a buffer, and it stays open when you leave it. Switch by name, or go back to the last one. {SPC b k} closes it."
     :do (("SPC b b" consult-buffer "Switch buffer")
          ("SPC b a" mode-line-other-buffer "Return to the last one")))
    (:title "Folders"
     :text "Dired shows a folder. {j} and {k} move, {l} opens and {h} goes up. {TAB} previews a text or an image, and again closes it. {/} or {C-s} searches, {,} hides the hidden files, {(} shows sizes and dates and {q} leaves.

{SPC o ?} shows every key by what it is for: come back to it whenever you want. Most are the keys of Emacs itself. What a list had on {j} and {k} is on {M-j} and {M-k}."
     :do (("SPC f d" dired-jump "Open this folder")
          ("SPC o ?" zen/menu "See the keys")))
    (:title "Files: mark, then act" :file "."
     :text "The capitals act on a file: {C} copies, {R} renames or moves and {D} throws it away. With files marked, they act on all of them: {m} marks, {u} unmarks and {t} takes the others.

With two folders side by side, {C} and {R} already propose the other one.

{d} only flags a file, and {x} throws away all the flagged at once. {SPC o x} runs a shell command on the marked ones."
     :do (("m" dired-mark "Mark a file")
          ("U" dired-unmark-all-marks "Unmark them all")
          ("d" dired-flag-file-deletion "Flag one")
          ("u" dired-unmark "On that line: change your mind")))
    (:title "Carry files" :file "."
     :text "Three keys do the same in all of Emacs, with text and with files: {M-w} copies, {C-w} cuts and {C-y} pastes. Go to any folder between them.

Paste a file beside itself and it gets a new name.

{e} turns the names into text: edit them as you like, and {C-c C-c} renames the files.

{SPC f y} copies the path of a file, {SPC f Y} its place in the project with the line, and {SPC f x} throws away the one you are editing."
     :do (("M-w" zen/dired-copy "Copy a file")
          ("C-y" zen/dired-paste "Paste it here")))
    (:title "Windows"
     :text "Split the screen, go to the other half and close it. The buffer stays open.

{SPC w .} keeps the window keys active, to move and resize several at once. {SPC w u} undoes a change of windows."
     :do (("SPC w v" zen/split-right "Split to the right")
          ("SPC w a" zen/alternate-window "Go to the other window")
          ("SPC w 0" delete-window "Close this window")))
    (:title "Tabs and projects"
     :text "A tab keeps its own windows, and takes the name of its project.

{SPC p p} goes to another project, {SPC p f} finds a file of this one and {SPC p W} opens a project in a tab, with the windows you saved there with {SPC p S}."
     :do (("SPC t n" tab-new "Open a tab")
          ("SPC t 0" tab-close "Close it")))
    (:title "Code" :module prog :file "garden.py"
     :text "Send this file to Python: the REPL opens below and knows your functions. {SPC R s} sends only the function at the cursor, {SPC R x} runs the whole program and {SPC R t} the test at the cursor.

{?} shows what can be done at the cursor, with the key of each thing. {SPC R c} builds the project.

If the server of the language is installed, {SPC j d} goes to a definition, {SPC l a} fixes the code and {SPC l r} renames. {SPC d ?} shows the debugger. The code is put in order when you save."
     :do (("SPC R b" zen/repl-send-buffer "Send the file to Python")
          ("SPC u h" hs-toggle-hiding "Fold it, with the cursor on a def")))
    (:title "Terminal" :module terminal
     :text "Each project has its own terminal. It opens as a popup at the bottom, like help and compilations, and one key hides or shows it.

You start typing in it; {ESC} goes back to Normal. {SPC o s} opens a floating one."
     :do (("SPC o t" zen/terminal "Open the terminal")
          ("SPC '" popper-toggle "Hide or show the popup")))
    (:title "Git" :module git
     :text "The practice project has a change that is not committed. Open its status, put the cursor on garden.py under Unstaged and press {TAB} to see the change.

{s} stages it, {c c} would commit it, {?} lists everything and {q} leaves. In a file, {SPC v ]} goes to the next change and {SPC v y} copies a link to the line. {SPC v t} walks through the past of a file: {p} goes back, {n} returns and {q} leaves."
     :do (("SPC v v" magit-status "Open the Git status")
          ("s" magit-stage "Stage garden.py")))
    (:title "Notes in Org" :module org :file "README.org"
     :text "An Org file is a text with headings, and {TAB} folds the one at the cursor.

{SPC i i} inserts a template: src is a block of code, which {C-c C-c} runs. {C-c C-t} turns a heading into a task and {C-c C-e} exports the file.

{SPC i y} pastes the picture you copied, such as a screenshot. {SPC i c} cites a reference, once {zen/bibliography} names your files.

{SPC o N} opens or creates a note of yours, {SPC o L} links to another and {SPC o n} searches them all."
     :do (("TAB" org-cycle "Fold a heading")
          ("SPC i i" tempel-insert "Insert a template")))
    (:title "Tasks and agenda" :module org
     :text "{SPC o c t} writes a task from anywhere, with a link back to where you were. {C-c C-c} saves it and {C-c C-k} drops it. {C-c C-s} gives it a day, and with a time it also reminds you.

The agenda shows the day, what is next and what waits. There {t} changes a task and {q} leaves."
     :do (("SPC o a" zen/agenda "Open the agenda")))
    (:title "Read" :module reading
     :text "PDF and EPUB files open like any other. {SPC o d} looks up a manual without a connection, after {M-x devdocs-install}.

{SPC o r} opens your notes beside a document, and {SPC o h} highlights the selection in any text.

{SPC o e} opens your feeds; add one with {M-x elfeed-add-feed}, and {G} brings the news. {q} leaves."
     :do (("SPC o e" elfeed "Open the feeds")))
    (:title "Music and video" :module media
     :text "Open an audio or a video as any file, and it plays. {SPC o p} shows or hides the player, where {?} lists the keys. {C-c m SPC} plays or stops from anywhere.")
    (:title "Coding agents" :module agent
     :text "{SPC a} starts an agent such as Claude Code, Codex or Pi in this project, in a buffer like any other. The setting {zen/agent} picks one; without it, Zenmacs asks.

In a file, {SPC A f} asks it to fix the error on the line, {SPC A e} to explain the function, {SPC A r} to review your changes and {SPC A a} whatever you write.

It needs the program of the agent and your account, so there is nothing to try here.")
    (:title "Mail" :module mail
     :text "{SPC o m} opens your mail and {SPC o w} writes a message. The account goes in your settings, in the variables that start with {zen/mail}.")
    (:title "Security work" :module security
     :text "For authorized tests. {SPC S n} creates an engagement, {SPC S f} adds a finding and {SPC S r} writes the report, the worst first.

Its files leave no backups or history elsewhere, and no agent starts there. That is not encryption: keep them on an encrypted disk.")
    (:title "Passwords" :module bitwarden
     :text "{SPC B} is your Bitwarden vault, through the program rbw. It copies a password, a user or a code, and the clipboard is cleaned after a while.")
    (:title "A calm page"
     :text "Zen mode centers the text and hides the rest. The same key brings it back.

{SPC u} has the other switches: line numbers, line wrapping, spelling, and {SPC u t} for dark or light colors, which follow your desktop by default. With {SPC z z} you correct a word."
     :do (("SPC u z" zen/zen-mode "Switch Zen mode")))
    (:title "Ask Emacs"
     :text "Emacs explains itself. Search a function by name to see what it does, its keys and its code. {SPC k v} does it for a variable, {SPC k k} for a key and {SPC k m} for where you are.

Or do not search: {?} says what can be done where you are, and {SPC o ?} does it in any buffer."
     :do (("SPC k f" helpful-callable "Describe a function")))
    (:title "Make it yours"
     :text "Two files are yours, and updates never touch them. This one has the settings: {zen/modules} picks the parts, {zen/font} and {zen/font-size} the text, {zen/notes-directory} the folder of your notes. {SPC k v} explains each one.

{SPC f C} opens the other, for your own packages and keys. Changes work after {SPC q r}, which restarts Emacs.

{SPC q u} updates Zenmacs and {SPC q U} undoes it. Come back with {SPC b a}."
     :do (("SPC f c" zen/open-config "Open your settings"))))
  "Steps of the tour, which is the documentation of Zenmacs.
Each :do is a list of (KEYS COMMAND LABEL); a step without it is only read.  A
step with a :module is left out when the module is, and one with a :file opens it.")

(defconst zen/tutor--same '((magit-stage-files . magit-stage))
  "Commands that count as another one, as (COMMAND . STEP-COMMAND).
Magit runs one or the other depending on what is under the cursor.")

(defconst zen/tutor-end
  "That is the way everything works here: {SPC}, an object, an action.

From here on:

{SPC k g}  search a key
{SPC k f}  ask what something does
{SPC q u}  update Zenmacs
{SPC k t}  this tour again, or one lesson

To edit faster, do the tutor of Meow.

{SPC k t} closes this panel."
  "Text of the last page.")

(defvar zen/tutor--steps nil "Steps of the running tour, or nil.")
(defvar zen/tutor--index 0 "Number of the current step.")
(defvar zen/tutor--done nil "Commands of the current step already used.")
(defvar zen/tutor--watched nil "Commands being watched.")
(defvar zen/tutor--folder nil "Folder of the practice project.")
(defvar zen/tutor--sides nil "Value of `window-sides-vertical' before the tour.")

(defconst zen/tutor--buffer "*Zenmacs tutor*" "Name of the panel of the tour.")
(defconst zen/tutor--done-file (locate-user-emacs-file "var/tutor-done")
  "Exists once the tour was finished.")

(defconst zen/tutor--place-file (locate-user-emacs-file "var/tutor-place")
  "Holds the title of the step where the tour was left.")

(defun zen/tutor--save-place ()
  "Remember the current step, or forget it on the first and the last page."
  (let ((step (nth zen/tutor--index zen/tutor--steps)))
    (if (and step (> zen/tutor--index 0))
        (progn (make-directory (file-name-directory zen/tutor--place-file) t)
               (write-region (plist-get step :title) nil zen/tutor--place-file nil 'quiet))
      (when (file-exists-p zen/tutor--place-file) (delete-file zen/tutor--place-file)))))

(defun zen/tutor--place ()
  "Return the number of the step where the tour was left, or nil."
  (when (file-readable-p zen/tutor--place-file)
    (zen/tutor--find (with-temp-buffer (insert-file-contents zen/tutor--place-file)
                                       (buffer-string)))))

(defun zen/tutor--find (title)
  "Return the number of the step called TITLE in the running tour, or nil."
  (seq-position zen/tutor--steps title
                (lambda (step title) (equal (plist-get step :title) title))))

(defun zen/tutor--choose ()
  "Ask for a lesson and return its number."
  (let ((titles (mapcar (lambda (step) (plist-get step :title)) zen/tutor--steps)))
    (zen/tutor--find
     (completing-read "Lesson: "
                      (lambda (string predicate action)
                        (if (eq action 'metadata)
                            '(metadata (display-sort-function . identity)) ; In order.
                          (complete-with-action action titles string predicate)))
                      nil t))))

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
        (insert "\n\n")
        (when (plist-get step :do)
          (insert (propertize "Try it" 'face 'bold) "\n\n"))
        (pcase-dolist (`(,keys ,command ,label) (plist-get step :do))
          (let ((done (memq command zen/tutor--done)))
            (insert (propertize (if done "✓ " "· ") 'face (if done 'success 'shadow))
                    (propertize keys 'face 'help-key-binding) "  "
                    (propertize label 'face (if done 'shadow 'default)) "\n"))))
      (insert "\n")
      (when step
        (zen/tutor--insert (if (plist-get step :do)
                               "{SPC k t} skips, goes back, chooses a lesson or leaves.\n\n"
                             "{SPC k t} and {n} go on.\n\n")))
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

(defun zen/tutor--show-file (name)
  "Show the file NAME of the practice project, where its step happens."
  (when zen/tutor--folder
    (let ((file (expand-file-name name zen/tutor--folder)))
      (select-window (frame-first-window (window-main-window)))
      (unless (equal (file-truename file)
                     (when-let* ((here (if (derived-mode-p 'dired-mode) default-directory
                                         buffer-file-name)))
                       (directory-file-name (file-truename here))))
        (find-file file)))))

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
  (when-let* ((file (plist-get (nth zen/tutor--index zen/tutor--steps) :file)))
    (zen/tutor--show-file file))
  (zen/tutor--draw))

(defun zen/tutor-quit ()
  "Leave the tour and delete its practice project."
  (interactive)
  (zen/tutor--unwatch)
  (zen/tutor--save-place)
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
    (let ((place (zen/tutor--place)))
      (zen/tutor--go
       (if (and place
                (y-or-n-p (format "Go on at \"%s\"? "
                                  (plist-get (nth place zen/tutor--steps) :title))))
           place
         0))))
   ((= zen/tutor--index (length zen/tutor--steps)) (zen/tutor-quit))
   (t
    (pcase (car (read-multiple-choice
                 "Tour"
                 '((?n "next") (?b "back") (?l "lessons") (?m "Meow tutor") (?q "quit the tour"))))
      (?n (zen/tutor--go (1+ zen/tutor--index)))
      (?b (zen/tutor--go (1- zen/tutor--index)))
      (?l (zen/tutor--go (zen/tutor--choose)))
      (?m (zen/tutor-meow))
      (?q (zen/tutor-quit))))))

(provide 'zen-tutor)
;;; zen-tutor.el ends here
