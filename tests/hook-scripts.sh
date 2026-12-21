#!/usr/bin/env bash
# Tests for the O2 hooks that are not guards: session-context, auto-format, compact-guide, notify.
# (The guards are tested by tests/hooks.sh.) Fake tools on PATH stand in for real formatters
# and notifiers, so nothing outside a temp folder is touched.
# Usage: tests/hook-scripts.sh   (exit 0 = all pass)
# shellcheck disable=SC2034 # variables are read inside eval'd checks
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$ROOT/hooks/scripts"
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

# fake <dir> <name>: a tool that records its arguments and rewrites any file argument to "FORMATTED"
fake() {
  mkdir -p "$1"
  cat > "$1/$2" <<SH
#!/usr/bin/env bash
echo "$2 \$*" >> "$tmp/calls"
for a in "\$@"; do [ -f "\$a" ] && echo FORMATTED > "\$a"; done
exit 0
SH
  chmod +x "$1/$2"
}
# a PATH with the basic tools the hooks need, plus the fakes in $tmp/bin
mkdir -p "$tmp/base"
for b in bash cat grep sed tr head cut wc jq git stat dirname mktemp; do
  p="$(command -v "$b")" && ln -sf "$p" "$tmp/base/$b"
done
P="$tmp/bin:$tmp/base"

# --- session-context.sh
proj="$tmp/proj"; mkdir -p "$proj/.claude/memory"
git -C "$proj" init -q -b feat && git -C "$proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "first commit"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$proj" "$S/session-context.sh" --guidelines)"; rc=$?
ok "session-context --guidelines exits 0" '[ $rc -eq 0 ]'
ok "--guidelines prints all of CLAUDE.md" 'printf "%s\n" "$out" | grep -qxF "$(head -1 "$ROOT/CLAUDE.md")" && printf "%s\n" "$out" | grep -qxF "$(tail -1 "$ROOT/CLAUDE.md")"'
for rule in "$ROOT"/.claude/rules/*.md; do
  ok "--guidelines prints rule ${rule##*/}" 'printf "%s\n" "$out" | grep -qxF "$(head -1 "$rule")" && printf "%s\n" "$out" | grep -qxF "$(tail -1 "$rule")"'
done
ok "--guidelines prints the guidelines before the session context" '[ "$(printf "%s\n" "$out" | head -1)" = "$(head -1 "$ROOT/CLAUDE.md")" ]'
ok "session context shows the branch" 'printf "%s" "$out" | grep -q "Branch: feat"'
ok "session context shows the last commit" 'printf "%s" "$out" | grep -q "first commit"'
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$proj" "$S/session-context.sh")"
ok "without --guidelines, no CLAUDE.md" '! printf "%s" "$out" | grep -qF "$(head -1 "$ROOT/CLAUDE.md")"'
ok "no HANDOFF.md, no mention" '! printf "%s" "$out" | grep -q HANDOFF'
printf '# State\n' > "$proj/HANDOFF.md"; printf -- '- [pnpm](pnpm.md): use pnpm\n' > "$proj/.claude/memory/MEMORY.md"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$proj" "$S/session-context.sh")"
ok "HANDOFF.md is signalled with pickup" 'printf "%s" "$out" | grep -q "HANDOFF.md exists.*pickup"'
ok "memory index is printed" 'printf "%s" "$out" | grep -q "use pnpm"'
ok "uncommitted files are counted" 'printf "%s" "$out" | grep -q "uncommitted files: 2"'
mkdir "$tmp/norepo"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$tmp/norepo" "$S/session-context.sh" 2>&1)"; rc=$?
ok "outside a git repo: exits 0 and prints nothing" '[ $rc -eq 0 ] && [ -z "$out" ]'
parent="$tmp/parent"; mkdir -p "$parent/notes"
for r in app lib; do
  git -C "$parent" init -q -b "main-$r" "$r" && git -C "$parent/$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "init $r"
done
printf '# State\n' > "$parent/lib/HANDOFF.md"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$parent" "$S/session-context.sh" 2>&1)"; rc=$?
ok "parent of repos (Projects thread): exits 0" '[ $rc -eq 0 ]'
ok "parent of repos: one section per repo" 'printf "%s" "$out" | grep -q "Repo app" && printf "%s" "$out" | grep -q "Repo lib" && ! printf "%s" "$out" | grep -q "Repo notes"'
ok "parent of repos: each repo's branch" 'printf "%s" "$out" | grep -q "Branch: main-app" && printf "%s" "$out" | grep -q "Branch: main-lib"'
ok "parent of repos: HANDOFF.md signalled with its repo" 'printf "%s\n" "$out" | grep -A3 "Repo lib" | grep -q "HANDOFF.md exists" && ! printf "%s\n" "$out" | grep -A3 "Repo app" | grep -q HANDOFF'
mkdir -p "$tmp/base-nojq"; for b in "$tmp"/base/*; do [ "${b##*/}" = jq ] || ln -sf "$(readlink "$b")" "$tmp/base-nojq/${b##*/}"; done
out="$(echo '{}' | PATH="$tmp/base-nojq" CLAUDE_PROJECT_DIR="$tmp/norepo" "$S/session-context.sh" 2>&1)"
ok "without jq: suggests installing it" 'printf "%s" "$out" | grep -q "jq is not installed"'

# --- auto-format.sh
af() { # dir, file -> runs the hook as Claude Code would after an Edit of file in dir
  jq -nc --arg p "$2" '{tool_name:"Edit",tool_input:{file_path:$p}}' \
    | (cd "$1" && PATH="$P" CLAUDE_PROJECT_DIR="$1" "$S/auto-format.sh"); echo "rc=$?"
}
fake "$tmp/bin" gofmt; fake "$tmp/bin" ruff; fake "$tmp/bin" shfmt
fake "$tmp/bin" rustfmt
p="$tmp/af"; mkdir -p "$p"
for f in main.go app.py run.sh lib.rs web.ts; do echo original > "$p/$f"; done
rm -f "$tmp/calls"
for f in main.go app.py run.sh lib.rs web.ts; do
  ok "no project config: $f untouched" '[ "$(af "$p" "$p/$f")" = "rc=0" ] && [ "$(cat "$p/$f")" = original ]'
done
ok "no project config: no formatter called" '[ ! -s "$tmp/calls" ]'
touch "$p/go.mod" "$p/ruff.toml" "$p/.editorconfig"; printf '[package]\nedition = "2018"\n' > "$p/Cargo.toml"
for f in main.go app.py run.sh lib.rs; do
  ok "with project config: $f formatted" '[ "$(af "$p" "$p/$f")" = "rc=0" ] && [ "$(cat "$p/$f")" = FORMATTED ]'
done
ok "rustfmt gets the Cargo.toml edition" 'grep -q "rustfmt --edition 2018" "$tmp/calls"'
ok "ts without the project's prettier: untouched" '[ "$(cat "$p/web.ts")" = original ]'
mkdir -p "$p/node_modules/.bin"; fake "$p/node_modules/.bin" prettier; echo '{}' > "$p/.prettierrc"
af "$p" "$p/web.ts" >/dev/null
ok "ts with the project's prettier and config: formatted" '[ "$(cat "$p/web.ts")" = FORMATTED ]'
echo original > "$p/notes.md"; rm "$p/.prettierrc"; af "$p" "$p/notes.md" >/dev/null
ok "prettier installed but not configured: untouched" '[ "$(cat "$p/notes.md")" = original ]'
ok "missing file: exits 0 silently" '[ "$(af "$p" "$p/nope.go")" = "rc=0" ]'
ok "no file_path: exits 0 silently" '[ "$(echo "{\"tool_input\":{}}" | PATH="$P" "$S/auto-format.sh"; echo "rc=$?")" = "rc=0" ]'
echo original > "$p/x.go"
out="$(printf '{"tool_input":{"file_path":"%s"}}' "$p/x.go" | (cd "$p" && PATH="$tmp/bin:$tmp/base-nojq" CLAUDE_PROJECT_DIR="$p" "$S/auto-format.sh"))"
ok "without jq: still formats" '[ "$(cat "$p/x.go")" = FORMATTED ] && [ -z "$out" ]'

# --- compact-guide.sh
out="$(echo '{"trigger":"auto"}' | "$S/compact-guide.sh")"; rc=$?
ok "compact-guide exits 0" '[ $rc -eq 0 ]'
ok "compact-guide keeps goal, files, commands and HANDOFF.md" 'printf "%s" "$out" | grep -q "current goal" && printf "%s" "$out" | grep -q "Files created or modified" && printf "%s" "$out" | grep -q "commands used" && printf "%s" "$out" | grep -q HANDOFF.md'
ok "compact-guide does not echo its input" '! printf "%s" "$out" | grep -q trigger'

# --- notify.sh
n="$tmp/notify-bin"; fake "$n" notify-send; rm -f "$tmp/calls"
echo "{}" | env -u CLAUDE_CODE_REMOTE PATH="$n:$tmp/base" "$S/notify.sh" "Claude Code finished"; rc=$?
ok "notify exits 0" '[ $rc -eq 0 ]'
ok "notify sends the message" 'grep -qx "notify-send Claude Code Claude Code finished" "$tmp/calls"'
rm -f "$tmp/calls"
echo '{}' | PATH="$n:$tmp/base" CLAUDE_CODE_REMOTE=true "$S/notify.sh" "x"
ok "notify does nothing in the cloud" '[ ! -e "$tmp/calls" ]'
echo "{}" | env -u CLAUDE_CODE_REMOTE PATH="$tmp/base" "$S/notify.sh"; rc=$?
ok "notify without any notifier exits 0" '[ $rc -eq 0 ]'

echo "hook-scripts: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
