---
name: context-audit
description: Audit what the Claude Code configuration costs in context (CLAUDE.md, rules, skills, agents, MCP) and propose cuts, or bootstrap a lean CLAUDE.md for a project.
disable-model-invocation: true
argument-hint: "[audit | init]"
---

# Context audit

Mode: $ARGUMENTS (default `audit`).

## audit

1. Ask the user to run `/context` (and `/usage` if available) and paste the summary, or read what
   is visible. Measure the always-loaded files: `wc -l` on every CLAUDE.md, CLAUDE.local.md,
   `.claude/rules/*.md` without `paths:`, and count skill and agent descriptions.
2. Flag, with file:line:
   - CLAUDE.md over ~150 lines, or content Claude can derive from the code (architecture tours,
     file listings, generic advice), duplicated or contradictory rules, ALL-CAPS emphasis
   - Rules that should be hooks (must-always / must-never) and hooks that are only preferences
   - Long, vague or overlapping skill/agent descriptions; side-effect skills without
     `disable-model-invocation: true`
   - MCP servers not used recently
3. Propose concrete edits, ordered by tokens saved. Apply only what the user approves.
   Built-in `/doctor prompt-audit` is a useful complement.

## init

Create a lean project CLAUDE.md from `templates/CLAUDE.project.md` in the O2 repo (if O2 is
not on disk, use the structure below). Fill it only with what the code can't tell: exact
install/test/lint/build commands (verified by running them), conventions that differ from the
obvious, gotchas, decisions. Target under 60 lines. Sections: Commands, Conventions, Gotchas,
Memory (pointer to `.claude/memory/MEMORY.md`).
