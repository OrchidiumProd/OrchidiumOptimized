---
name: execute-plan
description: Execute a written plan file step by step, delegating independent steps and ticking progress in the file.
argument-hint: "<plan file>"
disable-model-invocation: true
---

# Execute a plan

Plan: $ARGUMENTS

1. Read the plan. If anything is ambiguous or contradicts the code, ask before starting.
2. For each unchecked step, in order:
   - Do it yourself when it's small or depends on the previous step.
   - Steps marked `[parallel]` that touch disjoint files: if subagents are allowed here, dispatch
     them to `implementer` agents in one batch, each with the step text, the files, the check, and
     the conventions from the plan. Otherwise do them yourself, one after the other.
   - Run the step's check (or have `test-runner` run it for long suites). Don't move on while it fails.
   - Tick the step in the plan file (`- [x]`) and add a one-line note if something deviated.
3. If a step turns out wrong, stop, update the plan with what you learned, and tell the user
   before improvising a different approach.
4. At the end, run the plan's final verification and report as in `prove-done`, without running the
   same checks twice. For a large or risky diff, suggest a review by the `reviewer` agent.

The plan file is the source of truth for progress: after a compaction or `/clear`, re-read it and continue.
