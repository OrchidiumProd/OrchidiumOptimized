#!/usr/bin/env bash
# O2 local installer: installs O2 at user level (~/.claude), for every project on this machine.
#
#   ./install.sh              install or update
#   ./install.sh --uninstall  remove O2 (your own config is kept)
#   ./install.sh --dry-run    show what would happen
#
# Also usable as a cloud environment setup script:
#   rm -rf /tmp/o2 && git clone --depth 1 --branch v1.5.1 https://github.com/OrchidiumProd/OrchidiumOptimized /tmp/o2 && /tmp/o2/install.sh || echo "O2: setup failed, continuing without it"
#
# What it does (idempotent, backs up what it changes to ~/.claude/o2-backup-<date>/):
#   1. copies the repo to ~/.claude/o2
#   2. adds an O2 import block to ~/.claude/CLAUDE.md (your own content is kept)
#   3. copies O2 skills and agents to ~/.claude/skills and ~/.claude/agents
#   4. merges O2 hooks, statusline and deny rules into ~/.claude/settings.json
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DEST="$CLAUDE_DIR/o2"
BACKUP="$CLAUDE_DIR/o2-backup-$(date +%Y%m%d-%H%M%S)-$$"
MARK_START="<!-- O2:start (managed by OrchidiumOptimized install.sh) -->"
MARK_END="<!-- O2:end -->"
MODE="install"
DRY=""

for arg in "$@"; do
  case "$arg" in
    --uninstall) MODE="uninstall" ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

command -v jq >/dev/null 2>&1 || { echo "O2 needs jq (https://jqlang.org). Install it and re-run." >&2; exit 1; }

run() { if [ -n "$DRY" ]; then echo "[dry-run] $*"; else "$@"; fi; }
log() { echo "O2: $*"; }
backup() { # backup <path>
  [ -e "$1" ] || return 0
  run mkdir -p "$BACKUP"
  run cp -R "$1" "$BACKUP/"
}
skills() { ls "$SRC/.claude/skills"; }
agents() { ls "$SRC/.claude/agents"; }

strip_block() { # remove the O2 block (and the blank lines it leaves at the end) from a CLAUDE.md
  awk -v s="$MARK_START" -v e="$MARK_END" '
    $0==s{skip=1;next} $0==e{skip=0;next} skip{next}
    /^[[:space:]]*$/{blank++;next} {while(blank>0){print "";blank--} print}' "$1"
}

# Path O2 is referenced by in settings and imports: ~/... when under HOME (no spaces issue
# for imports), absolute otherwise. Hook commands quote it, so spaces in HOME are safe.
# shellcheck disable=SC2088 # a literal ~ is intended: Claude Code expands it in imports
if [ "${DEST#"$HOME"/}" != "$DEST" ]; then REF="~/${DEST#"$HOME"/}"; else REF="$DEST"; fi

remove_marked_items() { # remove O2-installed skills/agents; with "keep", only those not in this version
  local d name
  for d in "$CLAUDE_DIR"/skills/*/; do
    [ -f "$d.o2" ] || continue
    name="$(basename "$d")"
    if [ -n "$1" ] && [ -d "$SRC/.claude/skills/$name" ]; then continue; fi
    run rm -rf "$d"
  done
  for d in "$CLAUDE_DIR"/agents/*.md; do
    grep -q "^<!-- o2-managed -->" "$d" 2>/dev/null || continue
    name="$(basename "$d")"
    if [ -n "$1" ] && [ -f "$SRC/.claude/agents/$name" ]; then continue; fi
    run rm -f "$d"
  done
}

strip_o2_hooks() { # remove O2's own entries (commands under $DEST) from a settings file
  jq --arg d "$DEST" '
    def o2: (. // "") as $c | ($c | startswith("\"" + $d + "\"/")) or ($c | startswith($d + "/"));
    if .hooks then
      .hooks |= (with_entries(.value |= (map(.hooks |= map(select(.command | o2 | not)))
                                         | map(select(.hooks | length > 0))))
                 | with_entries(select(.value | length > 0)))
      | if (.hooks | length) == 0 then del(.hooks) else . end
    else . end
    | if (.statusLine.command | o2) then del(.statusLine) else . end' "$1"
}

if [ "$MODE" = "uninstall" ]; then
  log "uninstalling from $CLAUDE_DIR"
  if [ -f "$CLAUDE_DIR/CLAUDE.md" ]; then
    backup "$CLAUDE_DIR/CLAUDE.md"
    [ -z "$DRY" ] && { strip_block "$CLAUDE_DIR/CLAUDE.md" > "$CLAUDE_DIR/CLAUDE.md.tmp" && mv "$CLAUDE_DIR/CLAUDE.md.tmp" "$CLAUDE_DIR/CLAUDE.md"; }
    # O2 created it: don't leave an empty file behind
    [ -z "$DRY" ] && [ ! -s "$CLAUDE_DIR/CLAUDE.md" ] && rm -f "$CLAUDE_DIR/CLAUDE.md"
  fi
  if [ -f "$CLAUDE_DIR/settings.json" ]; then
    backup "$CLAUDE_DIR/settings.json"
    if [ -z "$DRY" ]; then
      added='{}'; jq -e . "$CLAUDE_DIR/.o2-added-keys" >/dev/null 2>&1 && added="$(cat "$CLAUDE_DIR/.o2-added-keys")"
      deny='[]'; jq -e 'type == "array"' "$CLAUDE_DIR/.o2-added-deny" >/dev/null 2>&1 && deny="$(cat "$CLAUDE_DIR/.o2-added-deny")"
      # remove a key O2 added only if it still holds the value O2 set (v1.1 stored a bare list of keys)
      strip_o2_hooks "$CLAUDE_DIR/settings.json" | jq --argjson k "$added" --argjson deny "$deny" '
        (if ($k | type) == "array" then ($k | map({key: ., value: null}) | from_entries) else $k end) as $k
        | reduce ($k | to_entries[]) as $e (.;
            if has($e.key) and ($e.value == null and $e.key != "statusLine" or .[$e.key] == $e.value)
            then del(.[$e.key]) else . end)
        | if .permissions.deny then .permissions.deny -= $deny else . end
        | if .permissions.deny == [] then del(.permissions.deny) else . end
        | if .permissions == {} then del(.permissions) else . end' > "$CLAUDE_DIR/settings.json.tmp" \
        && mv "$CLAUDE_DIR/settings.json.tmp" "$CLAUDE_DIR/settings.json" \
        || { rm -f "$CLAUDE_DIR/settings.json.tmp"
             echo "O2: could not update $CLAUDE_DIR/settings.json (is it valid JSON?). Its O2 hooks still point at $DEST, so O2 was left in place. Fix the file and re-run --uninstall." >&2
             exit 1; }
      rm -f "$CLAUDE_DIR/.o2-added-keys" "$CLAUDE_DIR/.o2-added-deny"
    fi
  fi
  remove_marked_items ""
  run rm -rf "$DEST"
  log "done. Backups in $BACKUP (if any)."
  exit 0
fi

# fail before writing anything if the user's settings.json can't be merged
if [ -f "$CLAUDE_DIR/settings.json" ] && [ -s "$CLAUDE_DIR/settings.json" ] \
   && ! jq -e 'type == "object"
       and ((.permissions // {}) | type == "object")
       and ((.permissions.deny // []) | type == "array")
       and ((.hooks // {}) | type == "object" and all(.[]; type == "array"))
       and ((.statusLine // {}) | type == "object")' "$CLAUDE_DIR/settings.json" >/dev/null 2>&1; then
  echo "O2: $CLAUDE_DIR/settings.json is not valid JSON or has an unexpected shape (permissions.deny must be a list, hooks an object of lists, statusLine an object). Fix it (or move it away) and re-run; nothing was changed." >&2
  exit 1
fi
upgrading=""; grep -qF "$MARK_START" "$CLAUDE_DIR/CLAUDE.md" 2>/dev/null && upgrading=1

log "installing from $SRC into $CLAUDE_DIR"
remove_marked_items keep  # drop O2 skills/agents that this version no longer ships
run mkdir -p "$CLAUDE_DIR/skills" "$CLAUDE_DIR/agents"

# 1. copy the repo
if [ "$SRC" != "$DEST" ]; then
  run rm -rf "$DEST"
  run mkdir -p "$DEST"
  if [ -z "$DRY" ]; then (cd "$SRC" && tar --exclude=.git -cf - .) | (cd "$DEST" && tar -xf -); fi
fi

# 2. CLAUDE.md import block
block="$MARK_START
@${REF// /\\ }/CLAUDE.md
@${REF// /\\ }/.claude/rules/context-and-tokens.md
@${REF// /\\ }/.claude/rules/subagents.md
@${REF// /\\ }/.claude/rules/memory.md
$MARK_END"
if [ -f "$CLAUDE_DIR/CLAUDE.md" ]; then
  backup "$CLAUDE_DIR/CLAUDE.md"
  if [ -z "$DRY" ]; then
    { strip_block "$CLAUDE_DIR/CLAUDE.md"; printf '\n%s\n' "$block"; } > "$CLAUDE_DIR/CLAUDE.md.tmp"
    mv "$CLAUDE_DIR/CLAUDE.md.tmp" "$CLAUDE_DIR/CLAUDE.md"
  fi
else
  [ -z "$DRY" ] && printf '%s\n' "$block" > "$CLAUDE_DIR/CLAUDE.md"
fi
log "CLAUDE.md: O2 block written"

# 3. skills and agents (an existing non-O2 item with the same name is kept, with a warning)
for s in $(skills); do
  target="$CLAUDE_DIR/skills/$s"
  if [ -e "$target" ] && [ ! -f "$target/.o2" ]; then log "skip skill '$s': you already have one with that name"; continue; fi
  run rm -rf "$target"
  run cp -R "$SRC/.claude/skills/$s" "$target"
  [ -z "$DRY" ] && touch "$target/.o2"
done
for a in $(agents); do
  target="$CLAUDE_DIR/agents/$a"
  if [ -e "$target" ] && ! grep -q "^<!-- o2-managed -->" "$target"; then log "skip agent '$a': you already have one with that name"; continue; fi
  if [ -z "$DRY" ]; then
    # keep the frontmatter first; the marker goes right after it
    awk 'NR==1{print;next} !done && /^---$/{print; print "<!-- o2-managed -->"; done=1; next} {print}' "$SRC/.claude/agents/$a" > "$target"
  fi
done
log "skills and agents copied"

# 4. settings.json merge (hooks appended per event, deny rules unioned, statusline set if you have none)
# point O2 commands at $DEST, quoted (safe with spaces and any character)
o2_settings="$(jq --arg d "$DEST" 'walk(if type == "string" and startswith("~/.claude/o2/") then "\"" + $d + "\"/" + ltrimstr("~/.claude/o2/") else . end)' "$SRC/settings/settings.user.json")"
if [ -f "$CLAUDE_DIR/settings.json" ]; then
  backup "$CLAUDE_DIR/settings.json"
  if [ -s "$CLAUDE_DIR/settings.json" ]; then current="$(strip_o2_hooks "$CLAUDE_DIR/settings.json")"; else current='{}'; fi
else
  current='{}'
fi
# rules that older O2 versions added and this one dropped (they also hid .env.example)
if [ -n "$upgrading" ]; then
  current="$(printf '%s' "$current" | jq 'if .permissions.deny then .permissions.deny -= ["Read(**/.env.*)", "Edit(**/.env.*)"] else . end')"
fi
merged="$(jq -n --argjson cur "$current" --argjson o2 "$o2_settings" '
  $cur
  | .permissions.deny = ((($cur.permissions.deny // []) + $o2.permissions.deny) | unique)
  | .hooks = (reduce ($o2.hooks | keys[]) as $ev (($cur.hooks // {});
               .[$ev] = ((.[$ev] // []) + $o2.hooks[$ev])))
  | if has("statusLine") then . else .statusLine = $o2.statusLine end
  | if has("$schema") then . else .["$schema"] = $o2["$schema"] end')"
# O2 up to v1.5.0 turned autoMemoryEnabled on: take it back if O2 added it and it is unchanged
# (object record: same value; v1.1 list record or no record on an upgrade: still true)
if [ "$(jq -n --argjson cur "$current" --arg up "$upgrading" --slurpfile r <(cat "$CLAUDE_DIR/.o2-added-keys" 2>/dev/null || true) '
    ($r[0] // null) as $rec | ($cur | has("autoMemoryEnabled")) and (
      if ($rec | type) == "object" then ($rec | has("autoMemoryEnabled")) and $rec.autoMemoryEnabled == $cur.autoMemoryEnabled
      elif ($rec | type) == "array" then ($rec | index("autoMemoryEnabled")) != null and $cur.autoMemoryEnabled == true
      else $up != "" and $cur.autoMemoryEnabled == true end)' 2>/dev/null)" = "true" ]; then
  merged="$(printf '%s' "$merged" | jq 'del(.autoMemoryEnabled)')"
fi
if [ -n "$DRY" ]; then echo "[dry-run] would write settings.json:"; echo "$merged"; else
  echo "$merged" > "$CLAUDE_DIR/settings.json"
  # remember the top-level keys O2 added and their values, so --uninstall removes them only if
  # unchanged. On an upgrade from a version that kept no record, keys equal to O2's value count.
  # A key whose value differs from O2's default is the user's: never recorded.
  rec="$CLAUDE_DIR/.o2-added-keys"
  defaults="$(jq -n --argjson o2 "$o2_settings" '{statusLine: $o2.statusLine, autoMemoryEnabled: true, "$schema": $o2["$schema"]}')"
  if jq -e 'type == "array"' "$rec" >/dev/null 2>&1; then # v1.1 record: those keys, if still O2's value
    jq --argjson new "$merged" --argjson def "$defaults" \
      'map(select(. as $k | $new | has($k) and .[$k] == $def[$k])) | map({key: ., value: $new[.]}) | from_entries' "$rec" > "$rec.tmp" && mv "$rec.tmp" "$rec"
  elif ! jq -e 'type == "object"' "$rec" >/dev/null 2>&1; then
    jq -n --argjson cur "$current" --argjson new "$merged" --argjson def "$defaults" --arg up "$upgrading" '
      ["statusLine","autoMemoryEnabled","$schema"]
      | map(select(. as $k | $new | has($k)))
      | map(select(. as $k | ($cur | has($k) | not) or ($up != "" and $cur[$k] == $def[$k])))
      | map({key: ., value: $new[.]}) | from_entries' > "$rec"
  fi
  if jq -e 'type == "object"' "$rec" >/dev/null 2>&1; then
    jq 'del(.autoMemoryEnabled)' "$rec" > "$rec.tmp" && mv "$rec.tmp" "$rec"
  fi
  # deny rules O2 added (not ones you already had), so --uninstall removes only those
  # (an upgrade from a version that kept no record adopts O2's rules, which it had added)
  drec="$CLAUDE_DIR/.o2-added-deny"; prev='[]'; adopt=""
  if [ -f "$drec" ]; then jq -e 'type == "array"' "$drec" >/dev/null 2>&1 && prev="$(cat "$drec")"
  elif [ -n "$upgrading" ]; then adopt=1; fi
  jq -n --argjson cur "$current" --argjson o2 "$o2_settings" --argjson prev "$prev" --arg adopt "$adopt" \
    '(($o2.permissions.deny - ($cur.permissions.deny // [])) + $prev
      + (if $adopt != "" then $o2.permissions.deny else [] end)) | unique' > "$drec"
fi
log "settings.json merged"

[ -z "$DRY" ] && chmod +x "$DEST"/hooks/scripts/*.sh "$DEST"/settings/statusline.sh
log "installed. Start a new Claude Code session and run /context to check that O2 is loaded."
[ -d "$BACKUP" ] && log "backups of changed files: $BACKUP"
exit 0
