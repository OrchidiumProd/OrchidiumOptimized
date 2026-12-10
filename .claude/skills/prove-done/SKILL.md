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
   secrets, TODOs you introduced.
4. Report briefly:
   - What was done, mapped to the requirements
   - Evidence: the commands you ran and the key output lines (pass counts, exit codes)
   - What was not verified, and why
   - Anything the user needs to do next
5. If an O2 instruction got in the way, was missing or was wrong during this task, append one
   dated line to `.claude/memory/o2-feedback.md` (create it if needed): what happened and the
   change you suggest. This log is what the next O2 review starts from. Nothing to report → skip.

If a check fails, you are not done: fix it, or report the failure plainly with its output.
Never describe a check as passing without having run it in this session.
