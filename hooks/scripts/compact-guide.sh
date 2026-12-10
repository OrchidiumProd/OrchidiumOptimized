#!/usr/bin/env bash
# O2 PreCompact hook: stdout becomes extra instructions for the compaction summary.
cat >/dev/null
cat <<'TXT'
When summarizing, preserve precisely:
- The user's current goal and any explicit constraints or preferences they stated.
- Decisions taken and why; approaches tried and ruled out (so they are not retried).
- Files created or modified (paths), and where work stopped (path:line).
- The exact commands used to test/build/verify, and their latest results.
- Paths of spec, plan and HANDOFF.md files, and the remaining next steps.
Drop: raw tool output, file contents that can be re-read, and resolved dead ends' details.
TXT
exit 0
