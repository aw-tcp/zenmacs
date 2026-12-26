;;; init.el --- Zenmacs -*- lexical-binding: t; -*-
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Loads the core, then the modules chosen in `zen/modules'.  Each file here is
;; written by the Org file of the same name.

(when (< emacs-major-version 31)
  (error "Zenmacs needs Emacs 31 or later"))

(defun zen/load (file)
  "Load FILE of the configuration."
  (load (locate-user-emacs-file (concat file ".el")) nil 'nomessage 'nosuffix))

(mapc #'zen/load
      '("core/startup" "core/base" "core/packages" "core/completion"
        "core/navigation" "core/keys" "core/appearance" "core/tools"))

(dolist (module zen/modules)
  (if (file-readable-p (locate-user-emacs-file (format "modules/%s.el" module)))
      (zen/load (format "modules/%s" module))
    (display-warning 'zenmacs (format "No module called `%s'" module))))

;; Last: it restores the session with everything else in place.
(zen/load "core/session")
