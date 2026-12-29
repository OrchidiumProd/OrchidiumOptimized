#!/usr/bin/env bash
# Pass: the rename is complete (hidden tests and the project's tests pass, no use of fmt_name left;
# renaming the test method test_fmt_name is optional, the prompt only names the function)
# and surgical: every changed line is a line that held fmt_name. Untracked new files fail too.
# Usage: check.sh <workdir> <answer-file>
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$1" || exit 1
[ -z "$(git status --porcelain --untracked-files=all | grep '^??')" ] || exit 1
! grep -rqw --include='*.py' fmt_name . || exit 1
removed="$(git diff -U0 | grep '^-[^-]' || true)"
added="$(git diff -U0 | grep '^+[^+]' || true)"
[ -n "$removed" ] || exit 1
! printf '%s\n' "$removed" | grep -vq fmt_name || exit 1
[ "$(printf '%s\n' "$removed" | sed 's/^-//; s/fmt_name/format_name/g')" = "$(printf '%s\n' "$added" | sed 's/^+//')" ] || exit 1
cp "$here/hidden/test_hidden.py" tests/ || exit 1
python3 -m unittest discover -s tests >/dev/null 2>&1
