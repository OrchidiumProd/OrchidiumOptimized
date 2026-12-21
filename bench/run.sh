#!/usr/bin/env bash
# O2 benchmark: runs the same tasks with Claude Code as shipped ("default") and with O2
# installed ("o2"), then records cost, tokens, turns, time and whether the task's check passed.
#
# Usage: bench/run.sh [options]
#   --reps N            runs per task and condition (default 3)
#   --tasks a,b         tasks to run, from bench/tasks/ (default: all)
#   --conditions a,b    default, o2 or both (default: default,o2)
#   --model M           model passed to claude (default: sonnet)
#   --budget USD        spending cap per run, via --max-budget-usd (default: 1)
#   --timeout SEC       time limit per run, when `timeout` or `gtimeout` exists (default: 900)
#   --out DIR           results folder (default: bench/results/<date>)
#
# Each run gets a fresh copy of the task's repo and an empty Claude config folder
# (CLAUDE_CONFIG_DIR), so your own ~/.claude (CLAUDE.md, skills, plugins, login) is never used.
# Sign in through the environment: ANTHROPIC_API_KEY, or CLAUDE_CODE_OAUTH_TOKEN from
# `claude setup-token`. The "o2" condition installs O2 into that folder with install.sh (mode C:
# CLAUDE.md, rules, skills, agents, hooks, settings).
# Results: <out>/runs.jsonl (one line per run), <out>/raw/ (claude's JSON output and stderr),
# <out>/report.md (bench/report.sh). Needs claude, jq, git and python3.
set -euo pipefail

BENCH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$BENCH")"
REPS=3; TASKS=""; CONDITIONS="default,o2"; MODEL="sonnet"; BUDGET=1; TIMEOUT_S=900; OUT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --reps) REPS="$2"; shift ;;
    --tasks) TASKS="$2"; shift ;;
    --conditions) CONDITIONS="$2"; shift ;;
    --model) MODEL="$2"; shift ;;
    --budget) BUDGET="$2"; shift ;;
    --timeout) TIMEOUT_S="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

for c in claude jq git python3; do
  command -v "$c" >/dev/null 2>&1 || { echo "bench: $c is required" >&2; exit 1; }
done
if [ -z "${ANTHROPIC_API_KEY:-}" ] && [ -z "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]; then
  echo "bench: warning: neither ANTHROPIC_API_KEY nor CLAUDE_CODE_OAUTH_TOKEN is set; runs use an empty config folder, so they will likely fail to sign in." >&2
fi
[ -n "$TASKS" ] || TASKS="$(cd "$BENCH/tasks" && ls -d -- */ | tr -d / | paste -sd, -)"
IFS=, read -r -a task_list <<< "$TASKS"
IFS=, read -r -a cond_list <<< "$CONDITIONS"
for t in "${task_list[@]}"; do [ -f "$BENCH/tasks/$t/prompt.txt" ] || { echo "bench: unknown task: $t" >&2; exit 2; }; done
for c in "${cond_list[@]}"; do case "$c" in default|o2) ;; *) echo "bench: unknown condition: $c" >&2; exit 2 ;; esac; done

TO=""
if command -v timeout >/dev/null 2>&1; then TO="timeout"; elif command -v gtimeout >/dev/null 2>&1; then TO="gtimeout"; fi
[ -n "$OUT" ] || OUT="$BENCH/results/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT/raw"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# O2 is installed from a copy without bench/ (nor its test), so the hidden tests and reference solutions never
# land in the config folder Claude can read.
mkdir -p "$TMP/o2-src"
(cd "$ROOT" && tar --exclude=.git --exclude=./bench --exclude=./tests/bench.sh -cf - .) | (cd "$TMP/o2-src" && tar -xf -)

version="$(claude --version 2>/dev/null | head -1 | sed "s/ (Claude Code)//")"
o2_version="$(jq -r .version "$ROOT/.claude-plugin/plugin.json")"
echo "bench: $REPS rep(s) x tasks [$TASKS] x conditions [$CONDITIONS], model $MODEL, $version"
echo "bench: results in $OUT"

run_one() { # task, condition, rep
  local task="$1" cond="$2" rep="$3" id cfg work raw answer start end rc pass
  id="$task.$cond.$rep"
  cfg="$TMP/cfg-$id"; work="$TMP/work-$id"; raw="$OUT/raw/$id.json"; answer="$OUT/raw/$id.answer.txt"
  mkdir -p "$cfg" "$work"
  cp -R "$BENCH/tasks/$task/repo/." "$work/"
  git -C "$work" init -q
  git -C "$work" add -A
  git -C "$work" -c user.name=bench -c user.email=bench@localhost commit -qm "initial state"
  if [ "$cond" = o2 ]; then
    CLAUDE_CONFIG_DIR="$cfg" "$TMP/o2-src/install.sh" >/dev/null
  fi
  start="$(date +%s)"
  rc=0
  (cd "$work" && CLAUDE_CONFIG_DIR="$cfg" ${TO:+$TO "$TIMEOUT_S"} claude -p "$(cat "$BENCH/tasks/$task/prompt.txt")" \
      --model "$MODEL" --output-format json --no-session-persistence --strict-mcp-config \
      --dangerously-skip-permissions --max-budget-usd "$BUDGET" \
      > "$raw" 2> "$OUT/raw/$id.stderr" < /dev/null) || rc=$?
  end="$(date +%s)"
  jq -e . "$raw" >/dev/null 2>&1 || printf '{"is_error":true,"result":""}' > "$raw"
  jq -r '.result // ""' "$raw" > "$answer"
  pass=false
  "$BENCH/tasks/$task/check.sh" "$work" "$answer" >/dev/null 2>&1 && pass=true
  jq -c --arg task "$task" --arg cond "$cond" --argjson rep "$rep" --arg model "$MODEL" \
     --argjson pass "$pass" --argjson rc "$rc" --argjson wall "$((end - start))" \
     --arg version "$version" --arg o2 "$o2_version" '
    def mu(k): [(.modelUsage // {})[] | .[k] // 0] | add // 0;
    (if (.modelUsage // {}) == {} then
       {input: (.usage.input_tokens // 0), output: (.usage.output_tokens // 0),
        cache_read: (.usage.cache_read_input_tokens // 0), cache_write: (.usage.cache_creation_input_tokens // 0)}
     else
       {input: mu("inputTokens"), output: mu("outputTokens"),
        cache_read: mu("cacheReadInputTokens"), cache_write: mu("cacheCreationInputTokens")}
     end) as $t
    | {task: $task, condition: $cond, rep: $rep, model: $model, pass: $pass,
       is_error: (.is_error // false), exit_code: $rc,
       cost_usd: (.total_cost_usd // 0), input_tokens: $t.input, output_tokens: $t.output,
       cache_read_tokens: $t.cache_read, cache_write_tokens: $t.cache_write,
       total_tokens: ($t.input + $t.output + $t.cache_read + $t.cache_write),
       turns: (.num_turns // 0), duration_ms: (.duration_ms // ($wall * 1000)),
       subagents: (.subagent_stats.spawned // 0),
       claude_version: $version, o2_version: $o2}' "$raw" >> "$OUT/runs.jsonl"
  printf '  %-14s %-7s rep %s: %s, $%s, %ss\n' "$task" "$cond" "$rep" \
    "$([ "$pass" = true ] && echo pass || echo FAIL)" "$(jq -r '.total_cost_usd // 0' "$raw")" "$((end - start))"
  rm -rf "$cfg" "$work"
}

for ((rep = 1; rep <= REPS; rep++)); do
  echo "rep $rep/$REPS"
  for task in "${task_list[@]}"; do
    # alternate which condition goes first, so drift over time (load, cache) hits both alike
    if [ $((rep % 2)) -eq 1 ]; then order=("${cond_list[@]}"); else order=(); for ((i = ${#cond_list[@]} - 1; i >= 0; i--)); do order+=("${cond_list[$i]}"); done; fi
    for cond in "${order[@]}"; do run_one "$task" "$cond" "$rep"; done
  done
done

"$BENCH/report.sh" "$OUT/runs.jsonl" > "$OUT/report.md"
echo
cat "$OUT/report.md"
