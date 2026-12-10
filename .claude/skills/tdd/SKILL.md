---
name: tdd
description: Test-driven development cycle (red, green, refactor). Use when implementing a feature or fixing a bug in code that has, or can have, automated tests.
---

# Test-driven development

1. **Red**: write the smallest test that expresses the next required behavior (or reproduces the bug).
   Run it and watch it fail for the expected reason. A test that passes immediately proves nothing.
2. **Green**: write the minimum code to make it pass. Run the test.
3. **Refactor**: clean up names and duplication with the test still green. Run the related suite.
4. Repeat per behavior. Commit at green points when the user wants granular commits.

Rules:
- Use the project's existing test framework, layout and helpers. Find the single-test command first.
- Test behavior through public interfaces, not implementation details.
- Never weaken, skip or delete a failing test to get green. If a test is wrong, say why and fix it explicitly.
- Long suite output goes to the `test-runner` agent; keep only the failures in context.
