---
name: write-plan
description: Turn an agreed goal or spec into a written, step-by-step implementation plan saved to a file. Use before any multi-step or multi-file change, or when the user asks for a plan.
argument-hint: "[spec file or goal]"
effort: high
---

# Write a plan

A plan in a file lets the session be cleared and the work resumed without dragging exploration along.

Input: $ARGUMENTS (a spec path or a goal). If there is no agreed goal yet, use `clarify` first.

1. Explore just enough: delegate broad searches to the `scout` agent if subagents are allowed
   here; read the key files yourself.
2. Write `docs/plans/<yyyy-mm-dd>-<slug>.md` (or the project's plan location) with:
   - **Goal** and link to the spec
   - **Context**: key files as `path:line`, conventions to follow, gotchas found
   - **Steps**: a checklist of small steps (each roughly 2 to 10 minutes of work). Each step names
     the files it touches, what changes, and the **check** that proves it (exact command).
     Mark steps that are independent of each other with `[parallel]`.
   - **Final verification**: the full set of commands to run at the end
   - **Out of scope**: what this plan deliberately does not do
3. Prefer test-first steps for behavior changes. Keep YAGNI: no step without a requirement behind it.
4. In a cloud session (`CLAUDE_CODE_REMOTE` is set), commit the plan on the current working
   branch (never main) so a later session can find it.
5. Show the user the plan summary (goal, number of steps, risks) and the file path.
   Suggest `/clear` then `/execute-plan <path>` for a long plan.
