#!/usr/bin/env bash
# O2 SessionStart hook: prints a short orientation that Claude Code adds to the context.
# Usage: session-context.sh [--guidelines]
#   --guidelines  also print O2's CLAUDE.md and rules (plugin mode, where CLAUDE.md is not loaded).
set -u
O2_ROOT="$(cd "${BASH_SOURCE[0]%/*}/../.." && pwd)"
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
cat >/dev/null  # consume the hook input on stdin

if [ "${1:-}" = "--guidelines" ] && [ -f "$O2_ROOT/CLAUDE.md" ]; then
  cat "$O2_ROOT/CLAUDE.md"
  for rule in "$O2_ROOT"/.claude/rules/*.md; do
    [ -f "$rule" ] && { echo; cat "$rule"; }
  done
  echo
fi

command -v jq >/dev/null 2>&1 || echo "- O2: jq is not installed; hooks use a slower fallback parser. Suggest installing jq to the user once."

cd "$PROJECT_DIR" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

mtime() { { stat -c '%y' "$1" 2>/dev/null || stat -f '%Sm' -t '%Y-%m-%d %H:%M' "$1" 2>/dev/null; } | cut -c1-16; }
branch="$(git branch --show-current 2>/dev/null)"
changed="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
echo "## Session context (O2)"
echo "- Branch: ${branch:-detached} · uncommitted files: ${changed}"
echo "- Last commit: $(git log -1 --format='%h %s (%cr)' 2>/dev/null || echo none)"
if [ -f HANDOFF.md ]; then
  echo "- HANDOFF.md exists (updated $(mtime HANDOFF.md)): if the user wants to continue, use the pickup skill."
fi
if [ -f .claude/memory/MEMORY.md ]; then
  echo "- Project memory index (.claude/memory/MEMORY.md):"
  head -n 25 .claude/memory/MEMORY.md | sed 's/^/  /'
fi
exit 0
