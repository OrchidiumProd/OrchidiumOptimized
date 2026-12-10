#!/usr/bin/env bash
# O2 PreToolUse hook (Read|Edit|Write|MultiEdit): blocks access to secret files.
set -u
input="$(cat)"
path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.path // empty' 2>/dev/null)"
[ -z "$path" ] && exit 0
name="$(basename "$path")"

case "$name" in
  .env.example|.env.sample|.env.template|.env.dist|*.example|*.sample) exit 0 ;;
esac

blocked=""
case "$name" in
  .env|.env.*|*.pem|*.key|*.p12|*.pfx|id_rsa*|id_ed25519*|id_ecdsa*|credentials|credentials.json|*.keystore|.netrc|.pgpass) blocked=1 ;;
esac
case "$path" in
  */.aws/credentials|*/.ssh/*|*/.gnupg/*|*/secrets/*) blocked=1 ;;
esac

if [ -n "$blocked" ]; then
  jq -n --arg r "O2 guard: '$name' looks like a secret file and is blocked. Ask the user for the specific non-secret value you need, or use an example/template file." \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
fi
exit 0
