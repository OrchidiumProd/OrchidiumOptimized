---
name: pickup
description: Resume work from a previous session. Use at the start of a session when the user says continue, resume, pick up, "where were we", or when HANDOFF.md exists.
---

# Pick up

Rebuild just enough context, cheaply:

1. Read `HANDOFF.md` if present, and the plan or spec files it links.
2. Read `.claude/memory/MEMORY.md` if present (index only; open topic files only if relevant).
3. `git status --short`, `git log --oneline -10`, and `git diff --stat` to see the real state.
4. Reconcile: if the code doesn't match the handoff, trust the code and note the difference.
5. Give the user a 3 to 6 line summary: goal, where things stand, next step you propose.
   Then continue with that step unless the user redirects.

Don't re-explore the whole codebase: the handoff exists so you don't have to.
