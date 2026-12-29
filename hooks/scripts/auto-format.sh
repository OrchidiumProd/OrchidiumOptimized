#!/usr/bin/env bash
# O2 PostToolUse hook (Edit|Write|MultiEdit): formats the edited file, but only with a
# formatter the project itself is configured for. Silent and harmless otherwise.
# Runs synchronously (short timeout) so the file never changes under Claude's next edit.
set -u
. "${BASH_SOURCE[0]%/*}/lib.sh"
input="$(cat)"
json_field "$input" file_path; file="$FIELD"
{ [ -z "$file" ] || [ ! -f "$file" ]; } && exit 0
root="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$root" 2>/dev/null || exit 0
has() { command -v "$1" >/dev/null 2>&1; }
cfg() { local f; for f in "$@"; do [ -e "$f" ] && return 0; done; return 1; }

case "$file" in
  *.js|*.jsx|*.ts|*.tsx|*.mjs|*.cjs|*.json|*.css|*.scss|*.html|*.vue|*.svelte|*.md|*.yaml|*.yml)
    # the project's own prettier only, never a downloaded one
    if [ -x node_modules/.bin/prettier ] && { cfg .prettierrc .prettierrc.json .prettierrc.yaml .prettierrc.yml .prettierrc.js .prettierrc.cjs .prettierrc.mjs prettier.config.js prettier.config.cjs prettier.config.mjs || grep -q '"prettier"' package.json 2>/dev/null; }; then
      node_modules/.bin/prettier --write "$file" >/dev/null 2>&1
    fi ;;
  *.py)
    if has ruff && { cfg ruff.toml .ruff.toml || grep -q '^\[tool\.ruff' pyproject.toml 2>/dev/null; }; then
      ruff format -q "$file" >/dev/null 2>&1
    elif has black && grep -q '^\[tool\.black' pyproject.toml 2>/dev/null; then
      black -q "$file" >/dev/null 2>&1
    fi ;;
  *.go) has gofmt && cfg go.mod && gofmt -w "$file" >/dev/null 2>&1 ;;
  *.rs) has rustfmt && cfg Cargo.toml && rustfmt --edition "$(sed -nE 's/^edition *= *"([0-9]+)".*/\1/p' Cargo.toml | head -1 | grep . || echo 2021)" "$file" >/dev/null 2>&1 ;;
  *.sh) has shfmt && cfg .editorconfig && shfmt -w "$file" >/dev/null 2>&1 ;;
esac
exit 0
