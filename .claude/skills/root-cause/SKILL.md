---
name: root-cause
description: Systematic debugging to find the root cause of a bug, failing test, crash or unexpected behavior instead of guessing. Use when a fix attempt failed, or the cause is not obvious.
effort: high
---

# Root-cause debugging

Don't change code until you can explain the bug.

1. **Reproduce**: get a reliable, minimal reproduction (a failing test is best). Note the exact
   error, inputs and environment. No repro, no fix: say what's missing.
2. **Isolate**: narrow down where expected and actual diverge. Trace the data backwards from the
   symptom to its origin; use logs, a debugger, `git bisect`, or by halving the input.
   Delegate wide searches through code or logs to `scout`.
3. **Hypothesize**: state one hypothesis that explains *all* observations. Predict what you'd see
   if it's true, then check that prediction. If it fails, discard the hypothesis, don't patch around it.
4. **Fix and prove**: fix the cause, not the symptom. Add or keep the reproducing test, run it
   plus the related suite. Remove temporary logging.
5. Report in 3 to 5 lines: cause, evidence, fix, test. If the same class of bug can exist
   elsewhere, say where.

After two failed fixes, stop and re-run steps 1 to 3 with what you learned, or ask the user.
