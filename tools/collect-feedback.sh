#!/usr/bin/env bash
# Collects O2 friction reports. Read-only. Prints one "source<TAB>line" per open item.
# Sources, with no argument:
#   1. open issues of the O2 repo labelled o2-feedback (or titled "O2 feedback..."), opened
#      through prove-done since v1.5; source is "issue #N";
#   2. legacy .claude/memory/o2-feedback.md files (before v1.5) under $HOME, then on GitHub.
# With arguments, only the given legacy files or folders. Lines marked [done] are skipped.
# Usage: tools/collect-feedback.sh [dir-or-file ...]
set -u
O2_REPO="${O2_REPO:-OrchidiumProd/OrchidiumOptimized}"
emit() { # source, file
  grep -v '^[[:space:]]*$' "$2" | grep -v '\[done\]' | grep -v '^#' | while IFS= read -r line; do
    printf '%s\t%s\n' "$1" "$line"
  done
}
legacy() { # dir
  find "$1" -path '*/.claude/memory/o2-feedback.md' -not -path '*/node_modules/*' 2>/dev/null \
    | while IFS= read -r f; do emit "$f" "$f"; done
}
if [ $# -gt 0 ]; then
  for p in "$@"; do
    if [ -f "$p" ]; then emit "$p" "$p"; else legacy "$p"; fi
  done
  exit 0
fi

has_gh=""; command -v gh >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 && has_gh=1
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
if [ -n "$has_gh" ]; then
  page=1
  while :; do
    json="$(gh api "repos/$O2_REPO/issues?state=open&per_page=100&page=$page" 2>/dev/null)" || {
      echo "note: could not list the issues of $O2_REPO with this gh login." >&2; break; }
    [ "$(printf '%s' "$json" | jq 'length')" -gt 0 ] || break
    printf '%s' "$json" | jq -r '.[] | select(.pull_request == null)
      | select(any(.labels[]; .name == "o2-feedback") or (.title | test("^O2 feedback"; "i")))
      | @base64' | while IFS= read -r item; do
        n="$(printf '%s' "$item" | base64 -d | jq -r .number)"
        printf '%s' "$item" | base64 -d | jq -r '.body // ""' | tr -d '\r' > "$tmp"
        emit "issue #$n" "$tmp"
      done
    page=$((page+1))
  done
else
  echo "note: gh (with jq) is needed to read the o2-feedback issues of $O2_REPO." >&2
fi

legacy "$HOME"
if [ -n "$has_gh" ]; then
  gh api -X GET search/code -f q='filename:o2-feedback.md path:.claude/memory' 2>/dev/null \
    | jq -r '.items[]? | "\(.repository.full_name) \(.path)"' \
    | while read -r repo path; do
        gh api "repos/$repo/contents/$path" 2>/dev/null | jq -r .content | base64 -d > "$tmp" 2>/dev/null \
          && emit "github:$repo" "$tmp"
      done
  echo "note: GitHub code search only sees default branches and repos this gh login can read." >&2
fi
