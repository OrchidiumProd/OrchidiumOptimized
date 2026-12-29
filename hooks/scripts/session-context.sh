#!/usr/bin/env bash
# O2 SessionStart hook: prints what Claude Code does not already give at startup.
# Usage: session-context.sh [--guidelines]
#   --guidelines  also print O2's CLAUDE.md (plugin mode, where it is not loaded).
# In a git repo, Claude Code already shows the branch, status and last commits, so only HANDOFF.md
# and the memory index are signalled, and nothing is printed without them.
set -u
O2_ROOT="${BASH_SOURCE[0]%/*}/../.."
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
cat >/dev/null  # consume the hook input on stdin

if [ "${1:-}" = "--guidelines" ] && [ -f "$O2_ROOT/CLAUDE.md" ]; then
  cat "$O2_ROOT/CLAUDE.md"
  echo
fi

command -v jq >/dev/null 2>&1 || echo "- O2: jq is not installed; hooks use a slower fallback parser. Suggest installing jq to the user once."

cd "$PROJECT_DIR" 2>/dev/null || exit 0

mtime() { { stat -c '%y' "$1" 2>/dev/null || stat -f '%Sm' -t '%Y-%m-%d %H:%M' "$1" 2>/dev/null; } | cut -c1-16; }
notes() { # notes <prefix>: HANDOFF.md and memory index of the current directory
  if [ -f HANDOFF.md ]; then
    echo "$1- HANDOFF.md exists (updated $(mtime HANDOFF.md)): if the user wants to continue, use the pickup skill."
  fi
  if [ -f .claude/memory/MEMORY.md ]; then
    echo "$1- Project memory index (.claude/memory/MEMORY.md):"
    head -n 25 .claude/memory/MEMORY.md | sed "s/^/$1  /"
  fi
}

# in a repo, or in one of its folders?
dir="$PWD"
while [ -n "$dir" ] && [ ! -e "$dir/.git" ]; do
  case "$dir" in */*) dir="${dir%/*}" ;; *) dir="" ;; esac
done
if [ -n "$dir" ]; then
  if [ -f HANDOFF.md ] || [ -f .claude/memory/MEMORY.md ]; then
    echo "## Session context (O2)"
    notes ""
  fi
  exit 0
fi
# Not a repo: a folder that holds several repos, whose git state Claude Code does not show.
header=""
for d in */; do
  [ -e "$d.git" ] || continue
  [ -z "$header" ] && { echo "## Session context (O2)"; header=1; }
  echo "- Repo ${d%/}:"
  (
    cd "$d" || exit
    branch="$(git branch --show-current 2>/dev/null)"
    changed="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    echo "  - Branch: ${branch:-detached} · uncommitted files: ${changed}"
    echo "  - Last commit: $(git log -1 --format='%h %s (%cr)' 2>/dev/null || echo none)"
    notes "  "
  )
done
exit 0
