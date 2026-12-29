;;; early-init.el -*- lexical-binding: t; -*-
;; Generated from core/startup.org -- do not edit.

(defvar zen/user-file
  (expand-file-name "zenmacs/user.el" (or (getenv "XDG_CONFIG_HOME") "~/.config"))
  "Personal settings, outside the configuration.")

(defvar zen/modules '(prog git org reading terminal media agent)
  "Modules to load, each a file in modules/.
Add `mail' to read mail, `security' to take notes of engagements and
`bitwarden' to use the passwords of your vault.")

;; Appearance.
(defvar zen/font "Iosevka:style=Medium"
  "Font of the code, as FAMILY or FAMILY:style=STYLE.
Without it the interface uses the monospaced font of the system.")
(defvar zen/font-size 18 "Size of `zen/font' in pixels.")
(defvar zen/prose-font "Iosevka Aile" "Family of the proportional font.")
(defvar zen/opacity 100 "Opacity of the background, from 0 to 100.")
(defvar zen/window-borders t
  "Whether the desktop draws the title and the borders of the window.")
(defvar zen/palette-file (locate-user-emacs-file "themes/zen.json")
  "JSON palette of the colors, or nil to use Modus Vivendi.
Zenmacs brings zen.json, ink and a few faded colors, and bark.json, with more color.
Point it to a file that another program writes, and Emacs follows its colors.")
(defvar zen/appearance 'auto
  "Whether to use `dark' or `light' colors, or `auto' to follow the desktop.
With a dark palette of your own, `auto' also needs `zen/light-palette-file'.")
(defvar zen/light-palette-file nil
  "Palette for the light colors, or nil for the one that goes with `zen/palette-file'.")

(defvar zen/notes-directory "~/Notes/"
  "Folder of the notes and the agenda, ending in a slash.")
(defvar zen/bibliography nil
  "Files with the references to cite in Org, such as \='(\"~/library.bib\").")
(defvar zen/engagements-directory "~/engagements/"
  "Folder of the module `security', ending in a slash.")
(defvar zen/trusted-folders nil
  "More folders whose code Emacs may run to check it, each ending in a slash.")
(defvar zen/spell-languages "en_US"
  "Dictionaries for the spelling, separated by spaces.")
(defvar zen/agent nil
  "Agent that SPC a starts, such as `claude-code', `codex' or `pi'.
With nil it asks, among the ones installed.")

(defvar zen/bitwarden-program "rbw"
  "Client of the module `bitwarden': rbw, or one with the same commands.")
(defvar zen/bitwarden-seconds 45 "Seconds that a copied password stays in the clipboard.")

;; The address comes from Git; set `zen/mail-address' to use another one.
(defvar zen/mail-service nil
  "Name of the mail account in the system keyring, or nil for no mail.")
(defvar zen/mail-host nil "Server that sends the mail.")
(defvar zen/mail-port 587 "Port of `zen/mail-host'.")
(defvar zen/mail-stream-type 'starttls
  "Encryption used to send: `starttls', `ssl' or `plain'.")
(defvar zen/mail-fetch-command "true" "Shell command that downloads new mail.")

(defun zen/load-personal (file)
  "Load the personal FILE if it exists.  An error in it is only a warning."
  (when (file-readable-p file)
    (condition-case err
        (load (expand-file-name file) nil 'nomessage 'nosuffix)
      (error
       (display-warning 'zenmacs (format "Error in %s: %s" file
                                         (error-message-string err)))))))
(zen/load-personal zen/user-file)

;; More memory during startup.
(setq read-process-output-max (* 1024 1024)
      gc-cons-threshold (* 128 1024 1024)
      gc-cons-percentage 1.0)
(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (* 128 1024 1024)
                           gc-cons-percentage 0.2)))

;; Interface settings before the first frame is drawn.
(setq frame-inhibit-implied-resize t
      frame-resize-pixelwise t
      window-resize-pixelwise t)

(setq package-enable-at-startup nil)

(defun zen/font-installed-p (family)
  "Return non-nil if Fontconfig knows the font FAMILY.
Without Fontconfig, guess that macOS lacks it and other systems have it."
  (if (not (executable-find "fc-match"))
      (not (eq system-type 'darwin))
    (with-temp-buffer
      (call-process "fc-match" nil '(t nil) nil "-f" "%{family}"
                    (string-replace "-" "\\-" family))
      (member family (split-string (buffer-string) ",")))))

;; No window opens with a font that does not exist.
(defvar zen/font-family
  (let ((family (car (split-string zen/font ":"))))
    (cond ((zen/font-installed-p family) family)
          ((eq system-type 'darwin) "Menlo")
          (t "Monospace")))
  "Family in use: the one of `zen/font', or the one of the system.")

(setq-default line-spacing 3) ; Fixed pixels avoid jumps while scrolling.
(dolist (param `((menu-bar-lines . 0) (tool-bar-lines . 0)
                 (vertical-scroll-bars . nil) (internal-border-width . 12)
                 (left-fringe . 8) (right-fringe . 8)
                 (alpha-background . ,zen/opacity)
                 (undecorated . ,(not zen/window-borders))
                 (font . ,(format "%s:size=%d:hinting=false"
                                  (if (string-prefix-p zen/font-family zen/font)
                                      zen/font
                                    zen/font-family)
                                  zen/font-size))))
  (add-to-list 'default-frame-alist param))
