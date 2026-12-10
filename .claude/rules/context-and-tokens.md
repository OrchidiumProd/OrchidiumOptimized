# Context and tokens (O2)

Every token in the conversation is re-sent on every turn. Keep the context focused.

- Locate before reading: Grep/Glob first, then read the relevant range, not whole large files.
- Don't re-read a file you already have in context unless it changed.
- Run commands with quiet flags and filter output (`| tail -50`, `grep -E "FAIL|Error"`).
  Long logs, full test runs and wide searches go to a subagent that returns the conclusion.
- Don't paste large outputs or files back to the user; summarize and point to `path:line`.
- At a task boundary (plan written, feature done, topic change), suggest `/clear` after a
  `handoff`, rather than dragging stale history into the next task.
- If a session went down a wrong path, suggest `/rewind` over stacking corrections.
- Before a long autonomous run, write state to a file (plan, HANDOFF.md) so a compaction or
  a new session loses nothing.
