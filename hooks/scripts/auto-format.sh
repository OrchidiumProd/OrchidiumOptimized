#!/usr/bin/env bash
# O2 PostToolUse hook (Edit|Write|MultiEdit): formats the edited file with the project's own
# formatter when one is installed. Silent and harmless when none is found.
set -u
input="$(cat)"
file="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[ -z "$file" ] || [ ! -f "$file" ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-$PWD}" 2>/dev/null || exit 0
has() { command -v "$1" >/dev/null 2>&1; }

case "$file" in
  *.js|*.jsx|*.ts|*.tsx|*.mjs|*.cjs|*.json|*.css|*.scss|*.html|*.vue|*.svelte|*.md|*.yaml|*.yml)
    # only the project's local prettier: never download one
    [ -x node_modules/.bin/prettier ] && node_modules/.bin/prettier --write --log-level=silent "$file" >/dev/null 2>&1 ;;
  *.py)
    if has ruff; then ruff format -q "$file" >/dev/null 2>&1
    elif has black; then black -q "$file" >/dev/null 2>&1; fi ;;
  *.go) has gofmt && gofmt -w "$file" >/dev/null 2>&1 ;;
  *.rs) has rustfmt && rustfmt --edition 2021 "$file" >/dev/null 2>&1 ;;
  *.sh) has shfmt && shfmt -w "$file" >/dev/null 2>&1 ;;
esac
exit 0
