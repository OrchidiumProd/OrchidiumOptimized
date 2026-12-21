#!/usr/bin/env bash
# Tests for tools/: the O2 feedback collector (issues and legacy o2-feedback.md files).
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

# issues of the O2 repo (default mode), through a fake gh; HOME has one legacy file
mkdir -p "$d/bin" "$d/home/p/.claude/memory"
printf '2026-12-01: legacy line\n' > "$d/home/p/.claude/memory/o2-feedback.md"
cat > "$d/issues.json" <<'JSON'
[{"number":12,"title":"O2 feedback: clarify","labels":[{"name":"o2-feedback"}],"body":"2026-12-20: clarify asked too much\r\n\r\n2026-12-20: equip slow"},
 {"number":13,"title":"Bug in install","labels":[],"body":"not feedback"},
 {"number":14,"title":"O2 feedback: tdd","labels":[],"body":"2026-12-21: tdd unclear"},
 {"number":15,"title":"O2 feedback PR","labels":[{"name":"o2-feedback"}],"body":"a PR","pull_request":{}}]
JSON
cat > "$d/bin/gh" <<SH
#!/usr/bin/env bash
case "\$*" in
  *issues*page=1) cat "$d/issues.json" ;;
  *issues*) echo '[]' ;;
  *search/code*) echo '{"items":[]}' ;;
esac
SH
chmod +x "$d/bin/gh"
out="$(HOME="$d/home" PATH="$d/bin:$PATH" "$ROOT/tools/collect-feedback.sh" 2>/dev/null)"
ok "issues: labelled or titled O2 feedback, one item per line" '[ "$(printf "%s\n" "$out" | grep -c "^issue #")" -eq 3 ]'
ok "issues: source is the issue number" 'printf "%s\n" "$out" | grep -qx "issue #12	2026-12-20: clarify asked too much"'
ok "issues: no carriage return" '! printf "%s" "$out" | grep -q $'"'"'\r'"'"''
ok "issues: other issues and PRs skipped" '! printf "%s" "$out" | grep -q "not feedback\|a PR"'
ok "legacy files under HOME still read" 'printf "%s" "$out" | grep -q "legacy line"'
rm -rf "$d"
echo "tools: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
