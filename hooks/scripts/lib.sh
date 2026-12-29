#!/usr/bin/env bash
# Shared helpers for O2 hook scripts. Sourced, not executed.

# Longest text the hooks search and edit in bash itself: bash 3.2 (macOS) is very slow at it.
BASH_LIMIT=8000; [ "${BASH_VERSINFO[0]}" -lt 4 ] && BASH_LIMIT=1000

# json_field <json> <field>...: sets FIELD to the first non-empty string field of .tool_input.
# Each process a hook starts delays Claude (tens of ms on Windows), so ordinary input is read by
# bash alone. Long input or rare escapes go to jq, or to sed without jq, so guards never fail open.
# Substitutions are unquoted: bash 3.2 (macOS) would keep inner quotes.
json_field() {
  local json="$1" rest="" long="" f v bs='\' q='"' nl=$'\n' tab=$'\t' bs2=$'\001' q2=$'\002'; shift
  if [ ${#json} -gt $BASH_LIMIT ]; then long=1
  else rest="${json#*\"tool_input\"}"; rest=${rest//"$bs$bs"/$bs2}; rest=${rest//"$bs$q"/$q2}; fi
  for f in "$@"; do
    FIELD=""
    v="$bs" # not read yet
    if [ -z "$long" ]; then
      case "$rest" in *"\"$f\""*) ;; *) continue ;; esac
      v="${rest#*\""$f"\"}"; v="${v#"${v%%[!: ]*}"}"
      case "$v" in \"*) v="${v#?}"; v="${v%%\"*}" ;; *) v="$bs" ;; esac
      v=${v//"${bs}n"/$nl}; v=${v//"${bs}t"/$tab}
    fi
    if [ "${v#*"$bs"}" = "$v" ]; then
      v=${v//$q2/$q}; FIELD=${v//$bs2/$bs}
    elif command -v jq >/dev/null 2>&1; then
      FIELD="$(printf '%s' "$json" | jq -r --arg f "$f" '.tool_input[$f] // empty' 2>/dev/null)"
    else
      FIELD="$(printf '%s' "$json" | tr '\n' ' ' \
        | sed -nE "s/.*\"$f\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p" \
        | sed -e 's/\\\\/@@O2BS@@/g' -e 's/\\n/;/g' -e 's/\\r//g' -e 's/\\t/ /g' -e 's/\\"/"/g' -e 's/@@O2BS@@/\\/g')"
    fi
    [ -n "$FIELD" ] && return 0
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
