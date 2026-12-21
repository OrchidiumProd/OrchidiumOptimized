# Subagents (O2)

Subagents cost tokens and start without your context. Use them for what they are good at.

- Delegate when: independent pieces can run in parallel; the work produces lots of output you
  only need the conclusion of (searches, test runs, web research); you want an independent
  reviewer who hasn't seen your reasoning.
- Don't delegate: small tasks, steps that depend on each other, iterative back-and-forth, or
  anything you could do in a handful of tool calls.
- Write the brief like for a peer with zero context: goal, what is already known or ruled out,
  exact files/paths, scope limits, and the expected output format (short, structured).
- Pick the cheapest agent that can do it: `scout` / `test-runner` (Haiku) for mechanical work,
  `researcher` / `implementer` / `doc-writer` (Sonnet) for focused work, `reviewer` (inherits)
  for judgment.
- Parallel agents that edit code must not touch the same files; use worktree isolation otherwise.
- Treat a subagent's report as a claim: spot-check what matters before relying on it.
- If the environment or the user limits subagents (some hosted sessions allow them only on
  request), that wins: do the work inline, keep outputs filtered, and suggest the agent instead.
