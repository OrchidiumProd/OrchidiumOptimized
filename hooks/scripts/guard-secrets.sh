#!/usr/bin/env bash
# O2 PreToolUse hook (Read|Edit|Write|MultiEdit|NotebookEdit): blocks access to secret files.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
path="$(json_field "$input" file_path notebook_path path)"
[ -z "$path" ] && exit 0
if is_secret_path "$path"; then
  decide deny "O2 guard: ${path##*/} looks like a secret file and is blocked. Ask the user for the specific non-secret value you need, or use an example/template file."
fi
exit 0
