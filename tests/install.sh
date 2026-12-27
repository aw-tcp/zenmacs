#!/bin/sh
# Install every package from nothing, at the commits in elpaca.lock, and start.
# In the root: sh tests/install.sh
# It writes elpaca/ and var/ here, and reads no personal settings.
set -eu

# macOS has no `timeout'.
command -v timeout >/dev/null || timeout() { shift; "$@"; }

root=$(cd "$(dirname "$0")/.." && pwd)
name=zenmacs-install-$$
XDG_CONFIG_HOME=$(mktemp -d)
export XDG_CONFIG_HOME

ask() { timeout 30 emacsclient -s "$name" -e "$1"; }
finish() {
	ask '(let (kill-emacs-hook kill-emacs-query-functions) (kill-emacs))' >/dev/null 2>&1 || :
	rm -r "$XDG_CONFIG_HOME"
}
trap finish EXIT

emacs --init-directory="$root" --daemon="$name"

# At most ten minutes.
tries=0
until [ "$(ask '(and (bound-and-true-p elpaca-after-init-time) t)')" = t ]; do
	tries=$((tries + 1))
	[ "$tries" -lt 120 ] || { echo 'The packages took too long' >&2; exit 1; }
	sleep 5
done

failed=$(ask "(let (names) (dolist (queue elpaca--queues names) (dolist (entry (elpaca-q<-elpacas queue)) (when (eq (elpaca<-status (cdr entry)) 'failed) (push (car entry) names)))))")
[ "$failed" = nil ] || { echo "Failed: $failed" >&2; exit 1; }

keys=$(ask '(length (zen/key-catalog))')
echo "Installed, with $keys shortcuts"
[ "$keys" -gt 250 ]

# No key of Emacs does something else.
replaced=$(ask "(progn (load (locate-user-emacs-file \"tests/native-keys.el\") nil t) (zen-native/replaced))")
[ "$replaced" = nil ] || { echo "Keys of Emacs replaced: $replaced" >&2; exit 1; }
