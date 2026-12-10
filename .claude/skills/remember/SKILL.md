---
name: remember
description: Save a durable learning to the project's versioned memory (.claude/memory/). Use when the user says remember, note that, from now on, or corrects the same thing twice, or when a non-obvious fact about the project is discovered.
argument-hint: "[what to remember]"
---

# Remember

Memory lives in the project repo, versioned, so it works in cloud sessions and for every collaborator.

1. What to save: $ARGUMENTS (or the learning just discovered). Keep it only if a future session
   would get it wrong without it, and if it isn't already in CLAUDE.md or obvious from the code.
   Never save secrets or personal data.
2. Read `.claude/memory/MEMORY.md` (create it from this format if missing):
   ```markdown
   # Project memory
   One line per entry: [topic](file.md): what it covers.
   ```
3. Update an existing topic file if one fits, otherwise create `.claude/memory/<topic>.md`
   with a short title, the fact, *why* it matters, and the date. Keep entries short.
4. Update the index line. Keep `MEMORY.md` under 50 lines: merge or prune stale entries.
5. If the fact is a rule every session must know (a command, a hard constraint), propose
   adding one line to the project's CLAUDE.md instead.
6. Tell the user what was saved and where, in one line. Commit only if the user asks, except in
   a cloud session (`CLAUDE_CODE_REMOTE` set), where uncommitted memory is lost: commit it on the
   working branch (never main).

This skill and `write-plan` stay model-invocable although they write files: they only write
documentation files, never code, and never push to shared branches.
