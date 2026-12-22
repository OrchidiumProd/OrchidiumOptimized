#!/usr/bin/env bash
# Shared helpers for O2 hook scripts. Sourced, not executed.

# json_field <json> <field>...: prints the first non-empty string field of .tool_input.
# Uses jq when available, otherwise a sed fallback so guards never fail open without jq.
json_field() {
  local json="$1"; shift
  local f v
  for f in "$@"; do
    if command -v jq >/dev/null 2>&1; then
      v="$(printf '%s' "$json" | jq -r --arg f "$f" '.tool_input[$f] // empty' 2>/dev/null)"
    else
      v="$(printf '%s' "$json" | tr '\n' ' ' \
        | sed -nE "s/.*\"$f\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p" \
        | sed -e 's/\\\\/@@O2BS@@/g' -e 's/\\n/;/g' -e 's/\\r//g' -e 's/\\t/ /g' -e 's/\\"/"/g' -e 's/@@O2BS@@/\\/g')"
    fi
    [ -n "$v" ] && { printf '%s' "$v"; return 0; }
  done
  return 0
}

# decide <deny|ask> <reason>: prints the PreToolUse decision JSON and exits.
decide() {
  local reason="${2//\\/\\\\}"
  reason="${reason//\"/\\\"}"
  reason="$(printf '%s' "$reason" | tr -d '\000-\037')"
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"%s","permissionDecisionReason":"%s"}}\n' "$1" "$reason"
  exit 0
}

# is_secret_path <path>: true if the path looks like a secret file (case-insensitive,
# since macOS and Windows file systems are).
is_secret_path() {
  local rc
  # not tr: guard-bash calls this for each word of a command, and a process each time is too slow
  shopt -s nocasematch
  match_secret_path "$1"; rc=$?
  shopt -u nocasematch
  return $rc
}
match_secret_path() {
  local path="$1" name="${1##*/}"
  case "$name" in
    .env.example|.env.sample|.env.template|.env.dist|*.example|*.sample|*.pub|known_hosts|known_hosts.old|authorized_keys) return 1 ;;
    .env|.env.*|.envrc|*.pem|*.key|*.p12|*.pfx|*.keystore|*.jks|*.tfvars|*.tfvars.json) return 0 ;;
    id_rsa|id_dsa|id_ecdsa|id_ed25519|credentials|credentials.json|.netrc|.pgpass|.npmrc|.pypirc) return 0 ;;
    .git-credentials|.credentials.json|application_default_credentials.json|*service-account*.json|*service_account*.json) return 0 ;;
  esac
  case "$path" in
    */.ssh/config|.ssh/config) return 1 ;;
    */.aws/credentials|*/.ssh/*|.ssh/*|*/.gnupg/*|*/.kube/config|*/.docker/config.json|*/.config/gh/hosts.yml) return 0 ;;
  esac
  return 1
}
