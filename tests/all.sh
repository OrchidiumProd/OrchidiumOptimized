#!/usr/bin/env bash
# Runs every O2 check, locally and in CI: shell syntax, shellcheck, JSON, frontmatter, tests.
# Without shellcheck installed it is skipped with a warning, except in CI (CI set), where it fails.
# Usage: tests/all.sh   (exit 0 = everything passed)
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
failed=()
step() { # label, command...
  local label="$1"; shift
  echo "== $label"
  "$@" || failed+=("$label")
}

shells=(install.sh hooks/scripts/*.sh settings/statusline.sh tests/*.sh tools/*.sh bench/*.sh bench/tasks/*/check.sh)
syntax() { local f rc=0; for f in "${shells[@]}"; do bash -n "$f" || rc=1; done; return $rc; }
lint() {
  if command -v shellcheck >/dev/null 2>&1; then shellcheck -S warning "${shells[@]}"; return; fi
  if [ -n "${CI:-}" ]; then echo "shellcheck is not installed"; return 1; fi
  echo "WARNING: shellcheck is not installed, lint skipped (the CI runs it)." >&2
}
json() { jq empty hooks/hooks.json settings/settings.user.json .claude/settings.json .claude-plugin/*.json; }
frontmatter() {
  local f rc=0
  for f in .claude/skills/*/SKILL.md .claude/agents/*.md; do
    head -1 "$f" | grep -qx -- '---' || { echo "missing frontmatter: $f"; rc=1; continue; }
    sed -n '2,/^---$/p' "$f" | grep -q '^description:' || { echo "missing description: $f"; rc=1; }
  done
  return $rc
}

step "Shell syntax" syntax
step "Shellcheck" lint
step "JSON files are valid" json
step "Skill and agent frontmatter" frontmatter
step "Guard hook tests" tests/hooks.sh
step "Other hook tests" tests/hook-scripts.sh
step "Installer tests" tests/install.sh
step "Tool tests" tests/tools.sh
step "Benchmark harness tests" tests/bench.sh
step "Consistency tests" tests/consistency.sh

echo
if [ ${#failed[@]} -eq 0 ]; then echo "all: every check passed"; exit 0; fi
printf 'all: FAILED: %s\n' "${failed[@]}"
exit 1
