---
name: o2-review
description: Collect O2 feedback (o2-feedback issues on the O2 repo, and legacy o2-feedback.md files) and turn it into a triaged list of O2 fixes, each with a test.
disable-model-invocation: true
argument-hint: "[repo or path ...]"
---

# Review O2 from its feedback

Goal: turn the O2 feedback reported by `prove-done` into concrete changes to O2
(OrchidiumOptimized). Since v1.5 it arrives as open issues on the O2 repo, labelled
`o2-feedback` or titled "O2 feedback: …". Before v1.5 it was written to
`.claude/memory/o2-feedback.md` in each project: those legacy files still count.

1. **Collect.** Run `tools/collect-feedback.sh` from the O2 repo (read-only). With no argument
   it reads the open feedback issues through `gh`, then legacy files under `$HOME` and on
   GitHub; with paths, only the legacy files there. It prints `source<TAB>line` for each open
   item. GitHub code search only sees default branches and the repos this `gh` login can read,
   so say what was not reachable.
2. **Triage.** Group lines that describe the same problem. For each group: which O2 file is
   responsible (CLAUDE.md, a rule, a skill, an agent, a hook, the installer, the README), how
   many times and in how many projects it happened, and the severity (blocks work, wastes
   tokens, cosmetic).
3. **Propose.** For each group, in order of impact: the smallest change to O2 that removes the
   friction, and the check that proves it (a case in `tests/hooks.sh` or `tests/install.sh`, a
   CI step, or a manual check you can describe). Reject items that are project-specific: they
   belong in that project's CLAUDE.md, not in O2.
4. **Report** as a table (problem, occurrences, O2 file, fix, check) and ask which items to
   implement. Once a fix is merged, and with the user's agreement, close its issues with a
   comment naming the O2 version, and mark legacy lines `[done] <O2 version>` where you can
   commit, so the next review doesn't count them again.
