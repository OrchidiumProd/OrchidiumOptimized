#!/usr/bin/env bash
# Collects O2 friction lines (.claude/memory/o2-feedback.md) from local clones and GitHub.
# Read-only. Prints one "source<TAB>line" per open item (lines marked [done] are skipped).
# Usage: tools/collect-feedback.sh [dir-or-file ...]   (default: search $HOME, then GitHub)
set -u
emit() { # source, file
  grep -v '^[[:space:]]*$' "$2" | grep -v '\[done\]' | grep -v '^#' | while IFS= read -r line; do
    printf '%s\t%s\n' "$1" "$line"
  done
}
if [ $# -gt 0 ]; then
  for p in "$@"; do
    if [ -f "$p" ]; then emit "$p" "$p"; continue; fi
    find "$p" -path '*/.claude/memory/o2-feedback.md' -not -path '*/node_modules/*' 2>/dev/null \
      | while IFS= read -r f; do emit "$f" "$f"; done
  done
  exit 0
fi
find "$HOME" -path '*/.claude/memory/o2-feedback.md' -not -path '*/node_modules/*' 2>/dev/null \
  | while IFS= read -r f; do emit "$f" "$f"; done
if command -v gh >/dev/null 2>&1; then
  tmp="$(mktemp)"
  gh api -X GET search/code -f q='filename:o2-feedback.md path:.claude/memory' \
    --jq '.items[] | "\(.repository.full_name) \(.path)"' 2>/dev/null \
    | while read -r repo path; do
        gh api "repos/$repo/contents/$path" --jq .content 2>/dev/null | base64 -d > "$tmp" 2>/dev/null \
          && emit "github:$repo" "$tmp"
      done
  rm -f "$tmp"
  echo "note: GitHub code search only sees default branches and repos this gh login can read." >&2
fi
