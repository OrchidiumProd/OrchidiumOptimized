# <Project name>

<!-- Lean project CLAUDE.md (O2 template). Keep it under ~60 lines.
     Only what Claude can't work out from the code. Delete unused sections. -->

## Commands
- Install: `<command>`
- Run one test file: `<command path/to/test>`
- Full tests: `<command>`
- Typecheck / lint: `<command>`
- Build / run locally: `<command>`

## Conventions
- <A decision that isn't obvious from the code, e.g. "use the error helpers in src/lib/errors.ts">
- <An old pattern that exists but must not be copied, e.g. "src/legacy/ is live; don't copy its patterns">

## Gotchas
- <Environment quirk, e.g. "integration tests need DATABASE_URL, see .env.example">

## Workflow
- Branches: <naming>, PRs target `<branch>`. Commit messages: <convention>.

## Memory
- Durable project learnings: `.claude/memory/MEMORY.md` (index). Read it before non-trivial work.
