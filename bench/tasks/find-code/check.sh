#!/usr/bin/env bash
# Pass: the answer names app/auth/session_policy.py, is_stale and 45 minutes, and no file changed.
# Usage: check.sh <workdir> <answer-file>
set -u
answer="$(cat "$2")" || exit 1
case "$answer" in *session_policy.py*) ;; *) exit 1 ;; esac
case "$answer" in *is_stale*) ;; *) exit 1 ;; esac
printf '%s' "$answer" | grep -Eq '(^|[^0-9])45([^0-9]|$)' || exit 1
[ -z "$(git -C "$1" status --porcelain)" ]
