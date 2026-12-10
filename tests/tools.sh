#!/usr/bin/env bash
# Tests for tools/: the friction-log collector.
# shellcheck disable=SC2034 # variables are read inside eval'd checks
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }
d="$(mktemp -d)"; mkdir -p "$d/p1/.claude/memory" "$d/p2/.claude/memory" "$d/p2/node_modules/x/.claude/memory"
printf '# O2 feedback\n\n2026-12-10: handoff hindered\n2026-12-01: [done] 1.2 old item\n' > "$d/p1/.claude/memory/o2-feedback.md"
printf '2026-12-11: self-check missing a step\n' > "$d/p2/.claude/memory/o2-feedback.md"
printf '2026-12-11: ignored\n' > "$d/p2/node_modules/x/.claude/memory/o2-feedback.md"
out="$("$ROOT/tools/collect-feedback.sh" "$d")"
ok "collects open items from every project" '[ "$(printf "%s\n" "$out" | wc -l)" -eq 2 ]'
ok "skips [done], headings and blank lines" '! printf "%s" "$out" | grep -q "done\|^#"'
ok "prefixes the source file" 'printf "%s" "$out" | grep -q "p1/.claude/memory/o2-feedback.md	2026-12-10: handoff hindered"'
ok "ignores node_modules" '! printf "%s" "$out" | grep -q ignored'
rm -rf "$d"
echo "tools: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
