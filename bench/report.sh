#!/usr/bin/env bash
# Turns bench/run.sh results into a Markdown report: success rate, cost, tokens, turns and time,
# per condition, then per task. Medians, because a few runs that wander off skew a mean.
# Usage: bench/report.sh <runs.jsonl>
set -euo pipefail
[ -f "${1:-}" ] || { echo "usage: $0 <runs.jsonl>" >&2; exit 2; }

jq -rs '
  def median: sort | if length == 0 then null
    elif length % 2 == 1 then .[(length - 1) / 2]
    else (.[length / 2 - 1] + .[length / 2]) / 2 end;
  def r(n): if . == null then null else (. * pow(10; n) | round) / pow(10; n) end;
  def pct: if . == null then "–" else "\(. * 100 | round) %" end;
  def num: if . == null then "–" else tostring end;
  def stats: {
    n: length,
    pass: ([.[] | select(.pass)] | length),
    errors: ([.[] | select(.is_error)] | length),
    cost: (map(.cost_usd) | median | r(4)),
    cost_total: (map(.cost_usd) | add | r(4)),
    tokens: (map(.total_tokens) | median | r(0)),
    output: (map(.output_tokens) | median | r(0)),
    turns: (map(.turns) | median | r(1)),
    seconds: (map(.duration_ms / 1000) | median | r(1)),
    subagents: (map(.subagents) | add)
  };
  def row(name): "| \(name) | \(.pass)/\(.n) | $\(.cost | num) | \(.tokens | num) | \(.output | num) | \(.turns | num) | \(.seconds | num) s | \(.subagents) | \(.errors) |";
  def delta(a; b): if a == null or b == null or a == 0 then "–"
    else ((b - a) / a * 100 | round) as $d | "\(if $d > 0 then "+" else "" end)\($d) %" end;
  def header: "| Condition | Réussite | Coût médian | Tokens médians | Tokens de sortie | Tours | Durée médiane | Sous-agents | Erreurs |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- |";

  . as $runs
  | ($runs | map(.condition) | unique) as $conds
  | ($runs | map(.task) | unique) as $tasks
  | [ "# Benchmark O2",
      "",
      "Modèle : \($runs[0].model) · Claude Code \($runs[0].claude_version) · O2 \($runs[0].o2_version) · \($runs | length) runs",
      "",
      "## Ensemble",
      "",
      header,
      ($conds[] as $c | [$runs[] | select(.condition == $c)] | stats | row($c)),
      "",
      ( ([$runs[] | select(.condition == "default")] | stats) as $d
        | ([$runs[] | select(.condition == "o2")] | stats) as $o
        | if $d.n > 0 and $o.n > 0 then
            "O2 par rapport au défaut : coût \(delta($d.cost; $o.cost)), tokens \(delta($d.tokens; $o.tokens)), durée \(delta($d.seconds; $o.seconds)), réussite \($d.pass / $d.n | pct) → \($o.pass / $o.n | pct). Coût total : $\($d.cost_total) contre $\($o.cost_total).\n"
          else empty end ),
      "## Par tâche",
      "",
      ( $tasks[] as $t
        | "### \($t)", "", header,
          ($conds[] as $c | [$runs[] | select(.task == $t and .condition == $c)] | select(length > 0) | stats | row($c)),
          "" ),
      "Tokens : entrée + sortie + cache (lecture et écriture), tous modèles confondus, sous-agents compris.",
      "Avec peu de répétitions, un petit écart ne prouve rien : compare surtout la réussite et les ordres de grandeur."
    ] | join("\n")
' "$1"
