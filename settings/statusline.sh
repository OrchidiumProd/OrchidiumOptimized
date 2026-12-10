#!/usr/bin/env bash
# O2 status line: model · context used · session cost · 5h limit · git branch
input="$(cat)"
command -v jq >/dev/null 2>&1 || { echo "[O2] statusline needs jq"; exit 0; }
model="$(printf '%s' "$input" | jq -r '.model.display_name // "?"')"
pct="$(printf '%s' "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)"
cost="$(printf '%s' "$input" | jq -r '.cost.total_cost_usd // 0')"
five="$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty' | cut -d. -f1)"
dir="$(printf '%s' "$input" | jq -r '.workspace.current_dir // .cwd // "."')"
branch="$(git -C "$dir" branch --show-current 2>/dev/null)"

# green < 50%, yellow < 75%, red above: a hint to /compact or /clear + handoff
if [ "$pct" -ge 75 ] 2>/dev/null; then c='\033[31m'; elif [ "$pct" -ge 50 ] 2>/dev/null; then c='\033[33m'; else c='\033[32m'; fi
out="[$model] ${c}ctx ${pct}%\033[0m · \$$(LC_NUMERIC=C printf '%.2f' "$cost")"
[ -n "$five" ] && out="$out · 5h ${five}%"
[ -n "$branch" ] && out="$out · ⎇ $branch"
printf '%b\n' "$out"
