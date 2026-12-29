#!/usr/bin/env bash
# O2 PreToolUse hook (Read|Edit|Write|MultiEdit|NotebookEdit|Grep): blocks access to secret files.
# For Grep, also a search inside a secret folder (~/.ssh) or limited to secret files by its glob.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
json_field "$input" file_path notebook_path path; path="$FIELD"
json_field "$input" glob; glob="$FIELD"
json_field "$input" path; dir="$FIELD"
[ -z "$path$glob" ] && exit 0
if { [ -n "$path" ] && is_secret_path "$path"; } \
   || { [ -n "$dir" ] && is_secret_path "${dir%/}/x"; } \
   || { [ -n "$glob" ] && is_secret_path "${glob//\*/}"; }; then
  [ -z "$path" ] && path="$glob"
  decide deny "O2 guard: ${path##*/} looks like a secret file and is blocked. Ask the user for the specific non-secret value you need, or use an example/template file."
fi
exit 0
