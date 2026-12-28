#!/bin/sh
# Measure how long Zenmacs takes to be ready, with every package loaded.
# In the root, with the packages installed: sh tests/bench.sh [TIMES]
# It writes var/ here, so do not run it in the folder of a running Emacs.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
times=${1:-10}
XDG_CONFIG_HOME=$(mktemp -d)
export XDG_CONFIG_HOME
trap 'rm -r "$XDG_CONFIG_HOME"' EXIT

middle() { sort -n | awk '{ value[NR] = $1 } END { print value[int((NR + 1) / 2)] }'; }

measure() {
	name=zenmacs-bench-$$
	i=0
	while [ "$i" -lt "$times" ]; do
		i=$((i + 1))
		emacs "$@" --daemon="$name" >/dev/null 2>&1
		emacsclient -s "$name" -e '(princ (format "%d" (* 1000 (float-time (time-subtract (or (bound-and-true-p elpaca-after-init-time) after-init-time) before-init-time)))))' | head -n 1 | tr -d '"'
		emacsclient -s "$name" -e '(let (kill-emacs-hook kill-emacs-query-functions) (kill-emacs))' >/dev/null 2>&1 || :
		sleep 0.3
	done | middle
}

echo "Ready in $(measure --init-directory="$root") ms, the middle one of $times starts"
