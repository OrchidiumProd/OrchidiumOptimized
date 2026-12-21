# Memory (O2)

Store each fact at the cheapest level that makes it available when needed.

1. The project's `CLAUDE.md`: stable rules every session needs (commands, gotchas, decisions
   not visible in the code).
2. `.claude/memory/` in the project repo, versioned: durable learnings (`MEMORY.md` = one-line
   index, one file per topic). Written via the `remember` skill. Read the index when starting
   real work in a repo that has one.
3. `HANDOFF.md` at the project root: the state of an unfinished task, written by `handoff`,
   read by `pickup`. Delete or overwrite it once the task is finished. In cloud sessions
   (`CLAUDE_CODE_REMOTE` set) uncommitted files are lost: commit it on the working branch.
4. Project instructions/memory of a Claude Projects workspace: rules across threads (set by the user).

Claude Code's own auto memory also exists, but it is machine-local and absent in cloud sessions:
don't rely on it for anything the project needs.

Friction with O2 itself (an instruction that hindered, was missing or was wrong) is not project
memory: `prove-done` reports it and offers an issue on the O2 repo. Never write it to the project.

Remember things the code can't tell: corrections the user had to repeat, decisions and their
reasons, environment quirks. Never store secrets, and don't duplicate what CLAUDE.md or the
code already says.
