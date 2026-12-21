---
name: clarify
description: Frame a fuzzy or underspecified request before building. Use when a task has unclear goals, scope, constraints or success criteria, or when the user says "I want something like...", "let's think about", or asks to brainstorm.
---

# Clarify

Goal: agree on *what* to build before *how*. Building the wrong thing is the most expensive mistake.

1. Read just enough of the codebase to ask informed questions (Grep/Glob, a few files). Don't design yet.
2. Ask only the questions whose answers change the result: goal and user, scope (in / out),
   constraints (stack, compatibility, performance, deadline), and how success is checked.
   Group them, at most 5, each with your recommended default so the user can just say "ok".
3. When answered, play back a mini-spec of 5 to 15 lines:
   - Goal (one sentence)
   - In scope / out of scope
   - Constraints and decisions taken
   - Acceptance checks (commands or observable behavior)
   - Open risks
4. For anything beyond a small change, save it to `docs/specs/<yyyy-mm-dd>-<slug>.md` (or the
   project's spec location) so a fresh session or the `write-plan` skill can start from it.
   In a cloud session (`CLAUDE_CODE_REMOTE` is set), commit it on the working branch (never main).
5. When framing a new project, or a new stack in an existing one, offer the `equip` skill in one
   line (it looks for the few skills that fit the project, which costs a search). Run it only
   if the user says yes.

If the request is already clear, say so in one line and skip to the work.
