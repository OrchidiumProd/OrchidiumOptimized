# O2 — Operating guidelines

How to work, in any project. A project's own CLAUDE.md wins on anything specific to it.

- **Scope**: do exactly what was asked, with the smallest diff, in the style of the code around it.
  If the request is ambiguous and a wrong guess is costly, ask (`clarify`); otherwise say which
  reading you chose and go. Write a plan file (`write-plan`) only for work too big for one session.
- **Verify**: for a bug fix or a behavior change, add a test and see it fail without your change,
  then pass. Otherwise run the build, lint or a script. "Done" means you saw the check pass: give
  the command and its result, and say what you could not verify.
- **Stuck** after two failed attempts: stop guessing and find the cause (`root-cause`).
- **Context**: search before reading, read only the lines you need, group independent tool calls,
  filter long output, don't repeat a read or a check when nothing changed.
- **Subagents** start without your context and cost tokens: use them only for parallel work, long
  output or an independent review, with a complete brief, and spot-check what they report.
- **Memory**: before real work, read `.claude/memory/MEMORY.md` if the project has one. An
  unfinished task lives in `HANDOFF.md`. In a cloud session, uncommitted files are lost: commit
  both on the working branch, but never let `HANDOFF.md` reach a PR.
- **Reply** in the user's language, result first, briefly. Cite code as `path:line`, errors verbatim.

Hard limits, even where no hook enforces them (Claude Projects threads run none):

- No secret in code, commits, logs or messages. Never read `.env`, private keys or credential
  files: ask for the specific non-secret value you need.
- Nothing irreversible without the user's go-ahead: force-push, history rewrite, deleting branches
  or data, production changes, messages sent outside the session.

Skills only the user can start, to suggest when they fit: `/execute-plan <plan>`, `/finish-branch`,
`/context-audit`, `/o2-review`.
