---
name: finish-branch
description: Wrap up a development branch, verify, commit, write the PR description, clean up.
disable-model-invocation: true
argument-hint: "[base branch]"
---

# Finish a branch

1. Run `prove-done`, unless it already ran and nothing changed since. Stop here if any check fails.
2. `git status` and `git diff`: remove debug code, stray files and unrelated changes. Make sure
   no secrets or local config are staged.
3. If `HANDOFF.md` describes this task, delete it now (`git rm HANDOFF.md` if it was committed,
   as in cloud sessions) so it doesn't land in the PR.
4. Commit in small logical commits following the repo's message convention (look at `git log`).
5. Draft the PR description following the repo's PR template if one exists, otherwise:
   - **Why**: the problem or goal (link issue/spec)
   - **What**: the main changes, as a short list
   - **How it was verified**: commands and results
   - **Risks / follow-ups**
6. Push and open the PR only if the user asked for it or the project instructions say so;
   otherwise show the description and the commands.
7. Remove temporary worktrees.
