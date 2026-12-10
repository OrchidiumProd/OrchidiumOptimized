---
name: handoff
description: Write HANDOFF.md capturing the state of the current task, so work can resume after /clear, compaction, or in a new session. Use at a task boundary, before a long autonomous run, or when the user pauses or asks to save progress.
argument-hint: "[focus]"
---

# Handoff

Write `HANDOFF.md` at the project root (overwrite it), under 60 lines, for a reader with zero context:

```markdown
# Handoff: <task>  (<date>, branch <branch>)

## Goal
One or two sentences, plus links to spec / plan files.

## State
- Done: ... (with commit hashes if any)
- In progress: ... (file:line where you stopped)
- Not started: ...

## Decisions and why
- ...

## Ruled out (don't retry)
- <approach>: <why it failed>

## Next steps
1. ...

## How to verify
<exact commands>
```

Focus: $ARGUMENTS

Persistence: in a cloud session (environment variable `CLAUDE_CODE_REMOTE` is set) the machine
is discarded when the session ends, so commit `HANDOFF.md` (and any plan or spec it links that is
not committed yet) on the current working branch, never on main, and push if the branch has a
remote. Use `git add -f HANDOFF.md`, since projects often ignore it. It must never reach a PR:
when the task is finished, or before you open a PR, run `git rm HANDOFF.md` and commit. Locally, don't commit it
unless the user asks; suggest adding it to `.gitignore`.

Then tell the user it's saved and that they can `/clear` and run `/pickup`. Durable learnings go
to `remember`, not here.
