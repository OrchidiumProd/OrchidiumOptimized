---
name: prove-done
description: Gather evidence before saying a task is complete. Use right before claiming work is done, fixed, passing or ready, and before handing work back to the user.
---

# Prove it's done

"Looks done" is not done. Before claiming completion:

1. Re-read the original request (and spec or plan if any). List each requirement.
2. Run the checks that apply, with the project's commands: tests for the changed area, the build,
   typecheck, lint. For UI or app behavior, run the app (built-in `/verify` can help).
3. Review your own diff (`git diff`): leftover debug code, unrelated changes, missing files,
   secrets, TODOs you introduced. A committed `HANDOFF.md` must not ship: `git rm` it before
   a PR.
   For a read-only task (review, investigation, question), steps 2 and 3 become: check each
   claim against its source (file:line, command output, link) and say which ones you didn't.
4. Report briefly:
   - What was done, mapped to the requirements
   - Evidence: the commands you ran and the key output lines (pass counts, exit codes)
   - What was not verified, and why
   - Anything the user needs to do next
5. If an O2 instruction got in the way, was missing or was wrong during this task, end the
   report with an "O2 feedback" section: one dated line each, what happened and the change you
   suggest. Nothing to report → skip. Never write these lines to a file of the project.
   Then offer to open them as an issue on the O2 repo, and do it only if the user says yes,
   each time. The O2 repo is public: the issue must name nothing of the project (no names,
   paths, code or data), only the O2 file at fault and what went wrong. To open it:
   `gh api repos/OrchidiumProd/OrchidiumOptimized/issues -f title="O2 feedback: <summary>" -f body="<lines>" -f "labels[]=o2-feedback"`.
   If `gh` can't reach that repo (a Projects thread only reaches its own repos), give the user
   a prefilled link instead:
   `https://github.com/OrchidiumProd/OrchidiumOptimized/issues/new?template=o2-feedback.yml`
   followed by URL-encoded `&title=O2 feedback: <summary>&feedback=<lines>`.

If a check fails, you are not done: fix it, or report the failure plainly with its output.
Never describe a check as passing without having run it in this session.
