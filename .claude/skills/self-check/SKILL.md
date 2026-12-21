---
name: self-check
description: Check which parts of the O2 config are actually active in this session (guidelines, rules, skills, agents, hooks) and report what is missing. Use when the user asks whether O2 is loaded or working, or when expected O2 behavior seems absent.
---

# Self-check

Report what is really loaded, not what should be. Use only harmless probes.

1. **Guidelines and rules**: are the O2 operating guidelines ("O2 — Operating guidelines") and
   the three O2 rules (context-and-tokens, memory, subagents) in your context? Answer from what
   you actually see, not from the files on disk.
2. **Skills and agents**: list the O2 skills you can see (`clarify`, `equip`, `write-plan`,
   `tdd`, `root-cause`, `prove-done`, `handoff`, `pickup`, `remember`, `self-check`;
   `execute-plan`, `finish-branch`, `context-audit` and `o2-review` are user-only and invisible
   to you, which is expected) and the O2 agents you can delegate to (`scout`, `researcher`,
   `test-runner`, `reviewer`, `implementer`, `doc-writer`). Note any `o2:` prefix (plugin mode).
3. **Hooks**, probed without side effects. First confirm with `ls -a` that neither probe file
   exists; if one does, skip that probe and say so.
   - Session context: did a startup message with the branch, uncommitted files and memory index
     appear at session start?
   - guard-bash: run `echo o2-probe && cat .env.o2-probe`. Blocked with an O2 reason → active.
     "No such file" → inactive.
   - guard-secrets: Read the file `.o2-probe.pem` (it does not exist). Blocked with an O2
     reason → active. "File does not exist" → inactive.
   If the hooks are inactive but the O2 repo is on disk, still check the guards themselves by
   running `tests/hooks.sh` from it (or piping a tool-call JSON into
   `hooks/scripts/guard-bash.sh`), and report that result separately.
4. **Where O2 comes from**: find the O2 copy in use (a repo or folder with `.claude-plugin/plugin.json`
   named `o2`, `~/.claude/o2`, or the plugin cache) and report its version and, if it is a git
   checkout, its branch and short commit. Report the session's start directory (`pwd`) and
   whether it is the root of the repo holding `.claude/settings.json`: if not, that explains
   missing repo hooks. If `~/.claude/o2` exists and `~/.claude/settings.json` holds the O2 hooks
   while the probes passed, O2 is installed but its hooks don't run: that is a Claude Projects
   thread (tools run through `claude mcp serve`, which applies no hooks and no `deny` rules),
   whatever installed O2.
5. **Mode**: deduce it. Guidelines without hooks → Projects thread (mode A, with or without
   the cloud setup script) or a local session started outside the repo that holds
   `.claude/settings.json`. Hooks and `o2:` skills → plugin (B).
   Hooks and unprefixed skills → local install (C). Both prefixed and unprefixed skills → two
   modes at once (duplicates).
6. **Report** as a short table: component, expected, seen, status. End with the one or two
   fixes that matter (see the README's "Dépannage" section), not a list of everything. Hooks
   missing in a Projects thread are expected and have no fix: say that the CLAUDE.md safety
   rules are the only guard there. Don't suggest the cloud setup script for hooks.
