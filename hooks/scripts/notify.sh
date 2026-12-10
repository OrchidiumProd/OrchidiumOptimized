#!/usr/bin/env bash
# O2 Notification/Stop hook: desktop notification on local machines. No-op in the cloud.
cat >/dev/null
[ -n "${CLAUDE_CODE_REMOTE:-}" ] && exit 0
msg="${1:-Claude Code needs your attention}"
if command -v osascript >/dev/null 2>&1; then
  osascript -e "display notification \"$msg\" with title \"Claude Code\"" >/dev/null 2>&1
elif command -v notify-send >/dev/null 2>&1; then
  notify-send "Claude Code" "$msg" >/dev/null 2>&1
elif command -v powershell.exe >/dev/null 2>&1; then
  powershell.exe -NoProfile -Command "[console]::beep(800,200)" >/dev/null 2>&1
fi
exit 0
