---
name: prove-done
description: Check with evidence that work is really finished. Use when the user asks to confirm that something is done, works or is ready to ship.
---

# Prove it's done

1. Re-read the request (and spec or plan if any) and list each requirement.
2. Run the checks that apply: tests for the changed area, build, typecheck, lint; for UI or app
   behavior, run the app. A check that already passed in this session counts if nothing changed since.
3. Read your diff once (`git diff`): debug code, unrelated changes, missing files, secrets. A
   committed `HANDOFF.md` must not ship: `git rm` it before a PR.
   For a review or an investigation, check instead each claim against its source.
4. Report briefly: each requirement, the evidence (command and key output line), what was not
   verified and why, and what the user must do next.

If a check fails, you are not done: fix it, or report the failure with its output. Never describe
a check as passing without having run it in this session.

If an O2 instruction got in the way, was missing or was wrong during this task, follow
`${CLAUDE_SKILL_DIR}/feedback.md`. Otherwise don't mention it.
