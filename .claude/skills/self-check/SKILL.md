---
name: self-check
description: Check which parts of the O2 config are actually active in this session (guidelines, rules, skills, agents, hooks) and report what is missing. Use when the user asks whether O2 is loaded or working, or when expected O2 behavior seems absent.
---

# Self-check

Report what is really loaded, not what should be. Use only harmless probes.

1. **Guidelines and rules**: are the O2 operating guidelines ("O2 — Operating guidelines") and
   the three O2 rules (context-and-tokens, memory, subagents) in your context? Answer from what
   you actually see, not from the files on disk.
2. **Skills and agents**: list the O2 skills you can see (clarify, write-plan, tdd, root-cause,
   prove-done, handoff, pickup, remember, self-check; execute-plan, finish-branch and
   context-audit are user-only and invisible to you, which is expected) and the O2 agents you can
   delegate to (scout, researcher, test-runner, reviewer, implementer, doc-writer). Note any
   `o2:` prefix (plugin mode).
3. **Hooks**, probed without side effects. First confirm with `ls -a` that neither probe file
   exists; if one does, skip that probe and say so.
   - Session context: did a startup message with the branch, uncommitted files and memory index
     appear at session start?
   - guard-bash: run `echo o2-probe && cat .env.o2-probe`. Blocked with an O2 reason → active.
     "No such file" → inactive.
   - guard-secrets: Read the file `.o2-probe.pem` (it does not exist). Blocked with an O2
     reason → active. "File does not exist" → inactive.
4. **Mode**: deduce it. Guidelines without hooks → Project repo (mode A) or a session started
   outside the repo that holds `.claude/settings.json`. Hooks and `o2:` skills → plugin (B).
   Hooks and unprefixed skills → local install (C). Both prefixed and unprefixed skills → two
   modes at once (duplicates).
5. **Report** as a short table: component, expected, seen, status. End with the one or two
   fixes that matter (see the README's "Dépannage" section), not a list of everything.
