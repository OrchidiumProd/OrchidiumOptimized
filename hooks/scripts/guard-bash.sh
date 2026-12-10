#!/usr/bin/env bash
# O2 PreToolUse hook (Bash): denies catastrophic commands, asks before destructive ones.
set -u
input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -z "$cmd" ] && exit 0

decide() { # $1 = deny|ask, $2 = reason
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
  exit 0
}

# rm with recursive+force on root, home, parent or wildcard-at-top targets
if printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])rm[[:space:]]+(-[a-zA-Z]*[rR][a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*[rR]|-[rR][[:space:]]+-f|-f[[:space:]]+-[rR]|--recursive[[:space:]]+--force|--force[[:space:]]+--recursive)[a-zA-Z]*[[:space:]]+(/|/\*|~|~/|~/\*|\$HOME|\$HOME/|\$HOME/\*|\.\.?|\.\./?\*?|\*)([[:space:];&|]|$)'; then
  decide deny "O2 guard: recursive force delete of a root, home, parent or wildcard path is blocked. Delete specific paths instead."
fi

# force push (not --force-with-lease) to main/master
if printf '%s' "$cmd" | grep -Eq 'git[[:space:]]+push' \
  && printf '%s' "$cmd" | grep -Eq '(--force([[:space:]]|$)|[[:space:]]-f([[:space:]]|$)|[[:space:]]\+[A-Za-z])' \
  && printf '%s' "$cmd" | grep -Eq '(^|[[:space:]:+/])(main|master)([[:space:]]|$)'; then
  decide deny "O2 guard: force-pushing to main/master is blocked."
fi

# destructive but sometimes legitimate: ask the user
if printf '%s' "$cmd" | grep -Eq 'git[[:space:]]+(reset[[:space:]]+--hard|clean[[:space:]]+-[a-zA-Z]*f|checkout[[:space:]]+--[[:space:]]+\.|branch[[:space:]]+-D|push[[:space:]].*(--force|[[:space:]]-f([[:space:]]|$)))'; then
  decide ask "O2 guard: this git command discards work or rewrites remote history. Confirm it is intended."
fi
exit 0
