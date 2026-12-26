;;; init.el --- Zenmacs -*- lexical-binding: t; -*-
;; Loads the core, then the modules chosen in `aw/modules'.  Each file here is
;; written by the Org file of the same name.

(when (< emacs-major-version 31)
  (error "Zenmacs needs Emacs 31 or later"))

(defun aw/load (file)
  "Load FILE of the configuration."
  (load (locate-user-emacs-file (concat file ".el")) nil 'nomessage 'nosuffix))

(mapc #'aw/load
      '("core/startup" "core/base" "core/packages" "core/completion"
        "core/navigation" "core/keys" "core/appearance" "core/tools"))

(dolist (module aw/modules)
  (if (file-readable-p (locate-user-emacs-file (format "modules/%s.el" module)))
      (aw/load (format "modules/%s" module))
    (display-warning 'zenmacs (format "No module called `%s'" module))))

;; Last: it restores the session with everything else in place.
(aw/load "core/session")
