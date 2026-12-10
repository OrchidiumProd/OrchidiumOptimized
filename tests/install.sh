#!/usr/bin/env bash
# O2 installer tests, in a throwaway HOME whose path contains a space.
# shellcheck disable=SC2034 # variables are read inside eval'd checks
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }

base="$(mktemp -d)"; H="$base/my home"; C="$H/.claude"
mkdir -p "$C/skills/clarify"
printf '# My rules\n' > "$C/CLAUDE.md"
cat > "$C/settings.json" <<'JSON'
{"permissions":{"deny":["Bash(curl *)"]},
 "hooks":{"Stop":[{"hooks":[{"type":"command","command":"/opt/foo/o2/x.sh"}]}]},
 "model":"opus"}
JSON
orig_settings="$(jq -S . "$C/settings.json")"

HOME="$H" "$ROOT/install.sh" >/dev/null 2>&1; ok "first install exits 0" '[ $? -eq 0 ]'
HOME="$H" "$ROOT/install.sh" >/dev/null 2>&1; ok "second install exits 0" '[ $? -eq 0 ]'

ok "user CLAUDE.md content kept" 'grep -q "^# My rules$" "$C/CLAUDE.md"'
ok "one O2 block" '[ "$(grep -c "O2:start" "$C/CLAUDE.md")" -eq 1 ]'
ok "imports use ~ path" 'grep -q "^@~/.claude/o2/CLAUDE.md$" "$C/CLAUDE.md"'
ok "no blank-line growth" '[ "$(wc -l < "$C/CLAUDE.md")" -eq 8 ]'
ok "user Stop hook kept" '[ "$(jq "[.hooks.Stop[].hooks[] | select(.command == \"/opt/foo/o2/x.sh\")] | length" "$C/settings.json")" -eq 1 ]'
ok "O2 hooks not duplicated" '[ "$(jq "[.hooks.PreToolUse[]] | length" "$C/settings.json")" -eq 2 ]'
ok "existing skill with same name kept" '[ ! -f "$C/skills/clarify/.o2" ]'
ok "O2 skills installed" '[ -f "$C/skills/handoff/SKILL.md" ]'
ok "agents installed" '[ -f "$C/agents/reviewer.md" ]'

# the installed hook command must run despite the space in HOME
cmd="$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$C/settings.json")"
out="$(printf '{"tool_input":{"command":"rm -rf /"}}' | HOME="$H" bash -c "$cmd")"
ok "installed guard runs with space in path" 'case "$out" in *deny*) true;; *) false;; esac'
sl="$(jq -r '.statusLine.command' "$C/settings.json")"
out="$(printf '{"model":{"display_name":"X"},"cost":{"total_cost_usd":1.234}}' | LC_ALL=C bash -c "$sl")"
ok "statusline runs" 'case "$out" in *X*1.23*) true;; *) false;; esac'

HOME="$H" "$ROOT/install.sh" --uninstall >/dev/null 2>&1; ok "uninstall exits 0" '[ $? -eq 0 ]'
ok "CLAUDE.md restored" '[ "$(cat "$C/CLAUDE.md")" = "# My rules" ]'
ok "settings restored (deny rules aside)" '[ "$(jq -S "del(.permissions)" "$C/settings.json")" = "$(printf "%s" "$orig_settings" | jq -S "del(.permissions)")" ]'
ok "O2 skills removed, user skill kept" '[ ! -e "$C/skills/handoff" ] && [ -d "$C/skills/clarify" ]'
ok "O2 dir removed" '[ ! -e "$C/o2" ]'

# stale O2 skill from an older version is removed on reinstall; user items untouched
mkdir -p "$C/skills/old-o2-skill" && touch "$C/skills/old-o2-skill/.o2"
printf -- '---\nname: gone\ndescription: x\n---\n<!-- o2-managed -->\n' > "$C/agents/gone.md"
HOME="$H" "$ROOT/install.sh" >/dev/null 2>&1
ok "stale O2 skill removed" '[ ! -e "$C/skills/old-o2-skill" ]'
ok "stale O2 agent removed" '[ ! -e "$C/agents/gone.md" ]'
ok "user skill still kept" '[ -d "$C/skills/clarify" ]'
HOME="$H" "$ROOT/install.sh" --uninstall >/dev/null 2>&1

# invalid settings.json: abort before writing anything
H2="$base/h2"; mkdir -p "$H2/.claude"; printf '{ not json' > "$H2/.claude/settings.json"
HOME="$H2" "$ROOT/install.sh" >/dev/null 2>&1; rc=$?
ok "invalid settings.json aborts" '[ $rc -ne 0 ]'
ok "nothing written on abort" '[ ! -e "$H2/.claude/CLAUDE.md" ] && [ ! -e "$H2/.claude/o2" ] && [ ! -e "$H2/.claude/skills" ]'
# empty settings.json is treated as {}
H3="$base/h3"; mkdir -p "$H3/.claude"; : > "$H3/.claude/settings.json"
HOME="$H3" "$ROOT/install.sh" >/dev/null 2>&1; rc=$?
ok "empty settings.json installs" '[ $rc -eq 0 ] && jq -e ".hooks.PreToolUse" "$H3/.claude/settings.json" >/dev/null'

rm -rf "$base"
echo "install: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
