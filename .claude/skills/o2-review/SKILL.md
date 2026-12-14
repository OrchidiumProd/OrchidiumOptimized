---
name: o2-review
description: Collect O2 friction logs (o2-feedback.md) from the user's projects and turn them into a triaged list of O2 fixes, each with a test.
disable-model-invocation: true
argument-hint: "[repo or path ...]"
---

# Review O2 from its friction logs

Goal: turn the `.claude/memory/o2-feedback.md` files written by `prove-done` into concrete
changes to O2 (OrchidiumOptimized).

1. **Collect.** Run `tools/collect-feedback.sh [paths...]` from the O2 repo (read-only; with no
   argument it searches `$HOME`, then GitHub through `gh`). It prints `source<TAB>line` for each
   open item. GitHub code search only sees default branches and the repos this `gh` login can
   read: in a cloud Projects thread that is usually just the Project's repos, so run this skill
   locally to see every project, and say what was not reachable.
2. **Triage.** Group lines that describe the same problem. For each group: which O2 file is
   responsible (CLAUDE.md, a rule, a skill, an agent, a hook, the installer, the README), how
   many times and in how many projects it happened, and the severity (blocks work, wastes
   tokens, cosmetic).
3. **Propose.** For each group, in order of impact: the smallest change to O2 that removes the
   friction, and the check that proves it (a case in `tests/hooks.sh` or `tests/install.sh`, a
   CI step, or a manual check you can describe). Reject items that are project-specific: they
   belong in that project's CLAUDE.md, not in O2.
4. **Report** as a table (problem, occurrences, O2 file, fix, check) and ask which items to
   implement. Once a fix is merged, mark the source lines `[done] <O2 version>` in their
   projects if you can commit there, so the next review doesn't count them again.
