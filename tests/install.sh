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
ok "settings restored exactly" '[ "$(jq -S . "$C/settings.json")" = "$orig_settings" ]'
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

# settings.json with a valid JSON but wrong shape: abort before writing anything
H4="$base/h4"; mkdir -p "$H4/.claude"; printf '{"permissions":{"deny":"x"}}' > "$H4/.claude/settings.json"
HOME="$H4" "$ROOT/install.sh" >/dev/null 2>&1; rc=$?
ok "wrong-shape settings.json aborts" '[ $rc -ne 0 ]'
ok "nothing written on wrong shape" '[ ! -e "$H4/.claude/CLAUDE.md" ] && [ ! -e "$H4/.claude/o2" ] && [ ! -e "$H4/.claude/skills" ]'

# a statusline the user sets after installing survives uninstall; O2's own keys go
H5="$base/h5"; mkdir -p "$H5/.claude"
HOME="$H5" "$ROOT/install.sh" >/dev/null 2>&1
jq '.statusLine = {"type":"command","command":"my-line"}' "$H5/.claude/settings.json" > "$H5/t" && mv "$H5/t" "$H5/.claude/settings.json"
HOME="$H5" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "user statusline kept on uninstall" '[ "$(jq -r .statusLine.command "$H5/.claude/settings.json")" = "my-line" ]'
ok "O2 keys removed on uninstall" '! jq -e "has(\"autoMemoryEnabled\") or has(\"\$schema\")" "$H5/.claude/settings.json" >/dev/null'
# a value the user changed after installing is kept
H6="$base/h6"; mkdir -p "$H6/.claude"
HOME="$H6" "$ROOT/install.sh" >/dev/null 2>&1
jq '.autoMemoryEnabled = false' "$H6/.claude/settings.json" > "$H6/t" && mv "$H6/t" "$H6/.claude/settings.json"
HOME="$H6" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "user-changed key kept on uninstall" '[ "$(jq .autoMemoryEnabled "$H6/.claude/settings.json")" = "false" ]'

# upgrade from v1.0 (no record of added keys): O2's values are recorded and removed on uninstall
H7="$base/h7"; mkdir -p "$H7/.claude"
HOME="$H7" "$ROOT/install.sh" >/dev/null 2>&1; rm -f "$H7/.claude/.o2-added-keys"
HOME="$H7" "$ROOT/install.sh" >/dev/null 2>&1
HOME="$H7" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "v1.0 upgrade: O2 keys removed on uninstall" '[ "$(jq -c "del(.permissions)" "$H7/.claude/settings.json")" = "{}" ]'
# v1.1 record format (bare list of keys) is still understood
H8="$base/h8"; mkdir -p "$H8/.claude"
HOME="$H8" "$ROOT/install.sh" >/dev/null 2>&1; echo '["autoMemoryEnabled","$schema"]' > "$H8/.claude/.o2-added-keys"
HOME="$H8" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "v1.1 key list honored" '[ "$(jq -c "del(.permissions)" "$H8/.claude/settings.json")" = "{}" ]'

# v1.1 record upgraded by a reinstall: a key the user had before O2 is not adopted
H9="$base/h9"; mkdir -p "$H9/.claude"; echo '{"autoMemoryEnabled":true}' > "$H9/.claude/settings.json"
HOME="$H9" "$ROOT/install.sh" >/dev/null 2>&1; echo '["statusLine","$schema"]' > "$H9/.claude/.o2-added-keys"
HOME="$H9" "$ROOT/install.sh" >/dev/null 2>&1
HOME="$H9" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "user key kept after v1.1 record upgrade" '[ "$(jq .autoMemoryEnabled "$H9/.claude/settings.json")" = "true" ]'
# corrupt record: uninstall still cleans settings.json
H10="$base/h10"; mkdir -p "$H10/.claude"
HOME="$H10" "$ROOT/install.sh" >/dev/null 2>&1; : > "$H10/.claude/.o2-added-keys"
HOME="$H10" "$ROOT/install.sh" --uninstall >/dev/null 2>&1; rc=$?
ok "corrupt record: uninstall succeeds" '[ $rc -eq 0 ] && ! jq -e ".hooks" "$H10/.claude/settings.json" >/dev/null'
# settings.json broken after install: uninstall fails loudly and keeps O2 in place
H11="$base/h11"; mkdir -p "$H11/.claude"
HOME="$H11" "$ROOT/install.sh" >/dev/null 2>&1; printf '{ broken' > "$H11/.claude/settings.json"
HOME="$H11" "$ROOT/install.sh" --uninstall >/dev/null 2>&1; rc=$?
ok "broken settings: uninstall fails and keeps O2" '[ $rc -ne 0 ] && [ -d "$H11/.claude/o2" ]'

# upgrade from v1.1 with a value the user changed: the v1.1 record must not adopt it
H12="$base/h12"; mkdir -p "$H12/.claude"
HOME="$H12" "$ROOT/install.sh" >/dev/null 2>&1; echo '["statusLine","autoMemoryEnabled","$schema"]' > "$H12/.claude/.o2-added-keys"
jq '.autoMemoryEnabled = false' "$H12/.claude/settings.json" > "$H12/t" && mv "$H12/t" "$H12/.claude/settings.json"
HOME="$H12" "$ROOT/install.sh" >/dev/null 2>&1
HOME="$H12" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "v1.1 upgrade: user-changed key kept" '[ "$(jq .autoMemoryEnabled "$H12/.claude/settings.json")" = "false" ]'
# fresh HOME: uninstall leaves no empty CLAUDE.md and no O2 deny rules
H13="$base/h13"; mkdir -p "$H13/.claude"
HOME="$H13" "$ROOT/install.sh" >/dev/null 2>&1; HOME="$H13" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "no empty CLAUDE.md left" '[ ! -e "$H13/.claude/CLAUDE.md" ]'
ok "no O2 settings left" '[ "$(jq -c . "$H13/.claude/settings.json")" = "{}" ]'
# upgrade drops the .env.* rules older versions added
H14="$base/h14"; mkdir -p "$H14/.claude"
HOME="$H14" "$ROOT/install.sh" >/dev/null 2>&1
jq '.permissions.deny += ["Read(**/.env.*)","Edit(**/.env.*)"]' "$H14/.claude/settings.json" > "$H14/t" && mv "$H14/t" "$H14/.claude/settings.json"
HOME="$H14" "$ROOT/install.sh" >/dev/null 2>&1
ok "legacy .env.* deny rules removed on upgrade" '! grep -q "env\.\*" "$H14/.claude/settings.json"'

# deny rules the user had before installing survive an upgrade and an uninstall
H15="$base/h15"; mkdir -p "$H15/.claude"
jq '{permissions: {deny: .permissions.deny}}' "$ROOT/settings/settings.user.json" > "$H15/.claude/settings.json"
HOME="$H15" "$ROOT/install.sh" >/dev/null 2>&1; HOME="$H15" "$ROOT/install.sh" >/dev/null 2>&1
HOME="$H15" "$ROOT/install.sh" --uninstall >/dev/null 2>&1
ok "user deny rules kept" '[ "$(jq ".permissions.deny | length" "$H15/.claude/settings.json")" -eq "$(jq ".permissions.deny | length" "$ROOT/settings/settings.user.json")" ]'

# autoMemoryEnabled: no longer set; taken back on upgrade only where O2 had set it
H16="$base/h16"; mkdir -p "$H16/.claude"
HOME="$H16" "$ROOT/install.sh" >/dev/null 2>&1
ok "fresh install leaves autoMemoryEnabled alone" '! jq -e "has(\"autoMemoryEnabled\")" "$H16/.claude/settings.json" >/dev/null && ! jq -e "has(\"autoMemoryEnabled\")" "$H16/.claude/.o2-added-keys" >/dev/null'
H17="$base/h17"; mkdir -p "$H17/.claude"
HOME="$H17" "$ROOT/install.sh" >/dev/null 2>&1 # simulate v1.5.0: O2 had added the key
jq '.autoMemoryEnabled = true' "$H17/.claude/settings.json" > "$H17/t" && mv "$H17/t" "$H17/.claude/settings.json"
jq '.autoMemoryEnabled = true' "$H17/.claude/.o2-added-keys" > "$H17/t" && mv "$H17/t" "$H17/.claude/.o2-added-keys"
HOME="$H17" "$ROOT/install.sh" >/dev/null 2>&1
ok "upgrade removes the autoMemoryEnabled O2 added" '! jq -e "has(\"autoMemoryEnabled\")" "$H17/.claude/settings.json" >/dev/null && ! jq -e "has(\"autoMemoryEnabled\")" "$H17/.claude/.o2-added-keys" >/dev/null'
H18="$base/h18"; mkdir -p "$H18/.claude"
HOME="$H18" "$ROOT/install.sh" >/dev/null 2>&1
jq '.autoMemoryEnabled = false' "$H18/.claude/settings.json" > "$H18/t" && mv "$H18/t" "$H18/.claude/settings.json"
jq '.autoMemoryEnabled = true' "$H18/.claude/.o2-added-keys" > "$H18/t" && mv "$H18/t" "$H18/.claude/.o2-added-keys"
HOME="$H18" "$ROOT/install.sh" >/dev/null 2>&1
ok "upgrade keeps an autoMemoryEnabled the user changed" '[ "$(jq .autoMemoryEnabled "$H18/.claude/settings.json")" = "false" ]'
H19="$base/h19"; mkdir -p "$H19/.claude"; echo '{"autoMemoryEnabled":true}' > "$H19/.claude/settings.json"
HOME="$H19" "$ROOT/install.sh" >/dev/null 2>&1; HOME="$H19" "$ROOT/install.sh" >/dev/null 2>&1
ok "autoMemoryEnabled set before O2 is kept" '[ "$(jq .autoMemoryEnabled "$H19/.claude/settings.json")" = "true" ]'

rm -rf "$base"
echo "install: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
