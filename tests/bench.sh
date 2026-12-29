#!/usr/bin/env bash
# Tests for bench/: each task's check fails on the untouched repo and passes on its reference
# solution, and run.sh + report.sh work end to end with a fake claude (no API call).
# shellcheck disable=SC2034 # variables are read inside eval'd checks
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }
d="$(mktemp -d)"
prep() { # task -> fresh git copy of its repo
  local w; w="$(mktemp -d "$d/w.XXXX")"
  cp -R "$ROOT/bench/tasks/$1/repo/." "$w/"
  git -C "$w" init -q && git -C "$w" add -A && git -C "$w" -c user.name=t -c user.email=t@t commit -qm init
  printf '%s' "$w"
}

# 1. checks: fail before, pass with the reference solution (find-code: with the right answer)
printf 'Rien trouvé.\n' > "$d/wrong.txt"
printf 'La fonction `is_stale` de `app/auth/session_policy.py` : 45 minutes.\n' > "$d/right.txt"
printf 'is_stale dans app/auth/session_policy.py, 30 minutes\n' > "$d/decoy.txt"
for t in "$ROOT"/bench/tasks/*/; do
  t="$(basename "$t")"; c="$ROOT/bench/tasks/$t/check.sh"
  w="$(prep "$t")"
  ok "$t: check fails on the untouched repo" '! "$c" "$w" "$d/wrong.txt"'
  [ "$t" = find-code ] && continue
  w="$(prep "$t")"; cp -R "$ROOT/bench/tasks/$t/solution/." "$w/"
  ok "$t: check passes on the reference solution" '"$c" "$w" "$d/wrong.txt"'
done
c="$ROOT/bench/tasks/find-code/check.sh"; w="$(prep find-code)"
ok "find-code: right answer passes" '"$c" "$w" "$d/right.txt"'
ok "find-code: decoy timeout fails" '! "$c" "$w" "$d/decoy.txt"'
touch "$w/new.py"
ok "find-code: a changed file fails" '! "$c" "$w" "$d/right.txt"'
c="$ROOT/bench/tasks/scoped-change/check.sh"; w="$(prep scoped-change)"
cp -R "$ROOT/bench/tasks/scoped-change/solution/." "$w/"; sed -i.bak 's/retrun/return/' "$w/names.py"; rm "$w/names.py.bak"
ok "scoped-change: an extra edit fails" '! "$c" "$w" "$d/wrong.txt"'
w="$(prep scoped-change)"; cp -R "$ROOT/bench/tasks/scoped-change/solution/." "$w/"
sed -i.bak 's/test_format_name/test_fmt_name/' "$w/tests/test_names.py"; rm "$w/tests/test_names.py.bak"
ok "scoped-change: keeping the test method's name passes" '"$c" "$w" "$d/wrong.txt"'
cp "$ROOT/bench/tasks/scoped-change/repo/badge.py" "$w/"
ok "scoped-change: a forgotten call fails" '! "$c" "$w" "$d/wrong.txt"'

# 2. run.sh end to end with a fake claude. With O2 installed it is cheaper and fixes fix-bug;
# it logs what it saw in its config folder.
mkdir -p "$d/bin"
cat > "$d/bin/claude" <<SH
#!/usr/bin/env bash
[ "\$1" = --version ] && { echo "9.9.9 (Claude Code)"; exit 0; }
cfg="\$CLAUDE_CONFIG_DIR"
if grep -q "O2:start" "\$cfg/CLAUDE.md" 2>/dev/null; then mode=o2; else mode=default; fi
echo "\$mode cfg=\$cfg bench_leak=\$(find "\$cfg" -name test_hidden.py -o -path '*/solution/*' | head -1) home_untouched=\$([ "\$cfg" != "\$HOME/.claude" ] && echo yes)" >> "$d/calls.log"
if [ \$mode = o2 ] && [ -f shop/pagination.py ]; then cp "$ROOT/bench/tasks/fix-bug/solution/shop/pagination.py" shop/; fi
cost=0.2; [ \$mode = o2 ] && cost=0.1
printf '{"type":"result","is_error":false,"result":"is_stale, app/auth/session_policy.py, 45 min","total_cost_usd":%s,"num_turns":4,"duration_ms":2000,"usage":{"input_tokens":1,"output_tokens":2},"modelUsage":{"m":{"inputTokens":100,"outputTokens":50,"cacheReadInputTokens":1000,"cacheCreationInputTokens":200}},"subagent_stats":{"spawned":0}}\n' "\$cost"
SH
chmod +x "$d/bin/claude"
out="$(PATH="$d/bin:$PATH" ANTHROPIC_API_KEY=test "$ROOT/bench/run.sh" --tasks fix-bug,find-code --reps 2 --out "$d/res" 2>&1)"; rc=$?
ok "run.sh exits 0" '[ $rc -eq 0 ]'
ok "one line per run (2 tasks x 2 conditions x 2 reps)" '[ "$(wc -l < "$d/res/runs.jsonl")" -eq 8 ]'
ok "o2 condition saw O2 installed, default did not" '[ "$(grep -c "^o2 " "$d/calls.log")" -eq 4 ] && [ "$(grep -c "^default " "$d/calls.log")" -eq 4 ]'
ok "every run has its own config folder" '[ "$(cut -d" " -f2 "$d/calls.log" | sort -u | wc -l)" -eq 8 ]'
ok "hidden tests not reachable from the O2 install" '! grep -q "bench_leak=/" "$d/calls.log"'
ok "the home config folder is never used" '[ "$(grep -c "home_untouched=yes" "$d/calls.log")" -eq 8 ]'
ok "conditions alternate order between reps" '[ "$(sed -n 1p "$d/calls.log" | cut -d" " -f1)" != "$(sed -n 5p "$d/calls.log" | cut -d" " -f1)" ]'
ok "fix-bug passes with o2 only" '[ "$(jq -s "[.[] | select(.task == \"fix-bug\") | {condition, pass}] | unique | map(\"\(.condition)=\(.pass)\") | join(\",\")" -r "$d/res/runs.jsonl")" = "default=false,o2=true" ]'
ok "find-code passes in both" '[ "$(jq -s "[.[] | select(.task == \"find-code\" and .pass)] | length" "$d/res/runs.jsonl")" -eq 4 ]'
ok "tokens summed from modelUsage" '[ "$(jq -s ".[0].total_tokens" "$d/res/runs.jsonl")" -eq 1350 ]'
r="$d/res/report.md"
ok "report written" '[ -s "$r" ]'
ok "report: overall o2 row" 'grep -q "^| o2 | 4/4 | \$0.1 | 1350 | 50 | 4 | 2 s | 0 | 0 |$" "$r"'
ok "report: delta line" 'grep -q "coût -50 %, tokens 0 %, durée 0 %, réussite 50 % → 100 %" "$r"'
ok "report: per-task section" 'grep -q "^### fix-bug$" "$r" && grep -q "^| default | 0/2 |" "$r"'

# 3. bad arguments
ok "unknown task rejected" '! PATH="$d/bin:$PATH" "$ROOT/bench/run.sh" --tasks nope --out "$d/x" >/dev/null 2>&1'
ok "unknown condition rejected" '! PATH="$d/bin:$PATH" "$ROOT/bench/run.sh" --conditions foo --out "$d/x" >/dev/null 2>&1'

rm -rf "$d"
echo "bench: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
