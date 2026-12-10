#!/usr/bin/env bash
# O2 local installer: installs O2 at user level (~/.claude), for every project on this machine.
#
#   ./install.sh              install or update
#   ./install.sh --uninstall  remove O2 (your own config is kept)
#   ./install.sh --dry-run    show what would happen
#
# Also usable as a cloud environment setup script:
#   git clone --depth 1 https://github.com/OrchidiumProd/OrchidiumOptimized /tmp/o2 && /tmp/o2/install.sh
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
  fi
  if [ -f "$CLAUDE_DIR/settings.json" ]; then
    backup "$CLAUDE_DIR/settings.json"
    if [ -z "$DRY" ]; then
      added='[]'; [ -f "$CLAUDE_DIR/.o2-added-keys" ] && added="$(cat "$CLAUDE_DIR/.o2-added-keys")"
      strip_o2_hooks "$CLAUDE_DIR/settings.json" | jq --argjson k "$added" 'reduce $k[] as $key (.; del(.[$key]))' > "$CLAUDE_DIR/settings.json.tmp" \
        && mv "$CLAUDE_DIR/settings.json.tmp" "$CLAUDE_DIR/settings.json"
      rm -f "$CLAUDE_DIR/.o2-added-keys"
    fi
  fi
  remove_marked_items ""
  run rm -rf "$DEST"
  log "done. Permission deny rules were left in settings.json; backups in $BACKUP (if any)."
  exit 0
fi

# fail before writing anything if the user's settings.json can't be merged
if [ -f "$CLAUDE_DIR/settings.json" ] && [ -s "$CLAUDE_DIR/settings.json" ] \
   && ! jq -e 'type == "object"' "$CLAUDE_DIR/settings.json" >/dev/null 2>&1; then
  echo "O2: $CLAUDE_DIR/settings.json is not a valid JSON object. Fix it (or move it away) and re-run; nothing was changed." >&2
  exit 1
fi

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
merged="$(jq -n --argjson cur "$current" --argjson o2 "$o2_settings" '
  $cur
  | .permissions.deny = ((($cur.permissions.deny // []) + $o2.permissions.deny) | unique)
  | .hooks = (reduce ($o2.hooks | keys[]) as $ev (($cur.hooks // {});
               .[$ev] = ((.[$ev] // []) + $o2.hooks[$ev])))
  | if has("statusLine") then . else .statusLine = $o2.statusLine end
  | if has("autoMemoryEnabled") then . else .autoMemoryEnabled = true end
  | if has("$schema") then . else .["$schema"] = $o2["$schema"] end')"
if [ -n "$DRY" ]; then echo "[dry-run] would write settings.json:"; echo "$merged"; else
  echo "$merged" > "$CLAUDE_DIR/settings.json"
  # remember which top-level keys O2 added, so --uninstall can remove exactly those
  if [ ! -f "$CLAUDE_DIR/.o2-added-keys" ]; then
    jq -n --argjson cur "$current" '["statusLine","autoMemoryEnabled","$schema"] | map(select(. as $k | $cur | has($k) | not))' > "$CLAUDE_DIR/.o2-added-keys"
  fi
fi
log "settings.json merged"

[ -z "$DRY" ] && chmod +x "$DEST"/hooks/scripts/*.sh "$DEST"/settings/statusline.sh
log "installed. Start a new Claude Code session and run /context to check that O2 is loaded."
[ -d "$BACKUP" ] && log "backups of changed files: $BACKUP"
exit 0
