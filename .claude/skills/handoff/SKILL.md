---
name: handoff
description: Write HANDOFF.md capturing the state of the current task, so work can resume after /clear, compaction, or in a new session.
disable-model-invocation: true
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

Then tell the user it's saved and that they can `/clear` and run `/pickup`. Don't commit
`HANDOFF.md` unless the user asks (suggest adding it to `.gitignore`). Durable learnings go to
`remember`, not here.
