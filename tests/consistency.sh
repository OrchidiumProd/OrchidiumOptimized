#!/usr/bin/env bash
# O2 consistency tests: the skill and agent lists copied by hand into the docs match the
# folders, and the version is the same in plugin.json, the setup script line and the CHANGELOG.
# Usage: tests/consistency.sh   (exit 0 = all pass)
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
pass=0; fail=0

sorted() { tr ' ,' '\n\n' | sed '/^$/d' | sort -u; }
names() { grep -o '`/\{0,1\}[a-z0-9-]*[` ]' | tr -d '`/ ' | sorted; } # `name`, `/name` or `/name <arg>`
same() { # label, expected list, actual list
  if [ "$2" = "$3" ]; then pass=$((pass+1)); return; fi
  fail=$((fail+1)); echo "FAIL: $1"
  diff <(printf '%s\n' "$2") <(printf '%s\n' "$3") | grep '^[<>]' | sed 's/^</  missing:/; s/^>/  unknown:/'
}
between() { sed -n "/$2/,/$3/p" "$1"; } # file, start regex, end regex (inclusive)

skills="$(for d in .claude/skills/*/; do basename "$d"; done | sorted)"
agents="$(for f in .claude/agents/*.md; do basename "$f" .md; done | sorted)"
both="$(printf '%s\n%s\n' "$skills" "$agents" | sorted)"

# 1. CLAUDE.md names the skills Claude can't see (the others are listed by Claude Code itself)
manual="$(for d in .claude/skills/*/; do grep -q '^disable-model-invocation: true' "$d/SKILL.md" && basename "$d"; done | sorted)"
same "CLAUDE.md user-only skills" "$manual" "$(between CLAUDE.md '^Skills only the user' '^$' | names)"
# 2. self-check, step 2
same "self-check step 2 skills and agents" "$both" "$(between .claude/skills/self-check/SKILL.md '^2\. \*\*Skills and agents' '^3\. ' | sed '$d' | names)"
# 3. README diagram
mermaid() { grep -m1 "^ *A --> $1\[" README.md | sed 's/^[^"]*"//; s/"\].*//; s/^.*(à la demande)//; s/^.*(isolés)//; s/<br\/>/ /g'; }
same "README diagram skills" "$skills" "$(mermaid S | sorted)"
same "README diagram agents" "$agents" "$(mermaid G | sorted)"
# 4. README counts
counts="$(sed -n 's/^\([0-9]*\) skills, \([0-9]*\) sous-agents.*/\1 \2/p' README.md | head -1)"
same "README counts (skills agents)" "$(printf '%s %s' "$(printf '%s\n' "$skills" | wc -l | tr -d ' ')" "$(printf '%s\n' "$agents" | wc -l | tr -d ' ')")" "$counts"
# 5. README catalogue
table() { between README.md "$1" "$2" | sed -n 's/^| `\([a-z0-9-]*\)` |.*/\1/p' | sorted; }
same "README catalogue skills" "$skills" "$(table '^### Skills' '^### Sous-agents')"
same "README catalogue agents" "$agents" "$(table '^### Sous-agents' '^### Hooks')"
# 6. plugin.json agents
same "plugin.json agents" "$agents" "$(jq -r '.agents[]' .claude-plugin/plugin.json | sed 's#.*/##; s#\.md$##' | sorted)"
same "plugin.json agent paths exist" "ok" "$(jq -r '.agents[]' .claude-plugin/plugin.json | while read -r p; do [ -f "$p" ] || echo "missing $p"; done | grep . || echo ok)"

# 7. Fixed cost quoted in the README and docs (about 2.7 characters per token, as the benchmark measured), within 10 %
tokens() { echo $(( $1 * 10 / 27 )); }
near() { [ -n "$2" ] && [ $(( $1 * 10 )) -ge $(( $2 * 9 )) ] && [ $(( $1 * 10 )) -le $(( $2 * 11 )) ] && echo ok; }
always_chars="$(wc -c < CLAUDE.md | tr -d ' ')"
always_lines="$(wc -l < CLAUDE.md | tr -d ' ')"
desc_chars="$(for f in .claude/skills/*/SKILL.md .claude/agents/*.md; do
  grep -q '^disable-model-invocation: true' "$f" || sed -n 's/^description: *//p' "$f"; done | tr -d '\n' | wc -c | tr -d ' ')"
cost="$(grep -m1 '^Coût fixe mesuré' -A1 README.md | tr '\n' ' ' | tr -d ' ' )"
quoted_always="$(printf '%s' "$cost" | sed -n 's/^Coûtfixemesuré:environ\([0-9]*\)tokens.*/\1/p')"
quoted_desc="$(printf '%s' "$cost" | sed -n 's/.*plusenviron\([0-9]*\)tokens.*/\1/p')"
same "README cost of CLAUDE.md (~$(tokens "$always_chars") tokens)" "ok" "$(near "$(tokens "$always_chars")" "$quoted_always")"
same "README cost of descriptions (~$(tokens "$desc_chars") tokens)" "ok" "$(near "$(tokens "$desc_chars")" "$quoted_desc")"
same "README diagram line count (~$always_lines)" "ok" "$(near "$always_lines" "$(sed -n 's/.*(~\([0-9]*\) lignes).*/\1/p' README.md | head -1)")"
same "fonctionnement.md line count (~$always_lines)" "ok" "$(near "$always_lines" "$(sed -n 's/.*environ \([0-9]*\) lignes toujours.*/\1/p' docs/fonctionnement.md | head -1)")"

# always-loaded text has a ceiling: the benchmark showed it is most of what O2 costs
same "CLAUDE.md stays under 2200 characters and descriptions under 1700" "ok" "$([ "$always_chars" -le 2200 ] && [ "$desc_chars" -le 1700 ] && echo ok)"

# 8. The O2 feedback circuit: prove-done's link names the issue form, which applies the label
# collect-feedback.sh looks for
form=".github/ISSUE_TEMPLATE/o2-feedback.yml"
same "prove-done links the o2-feedback issue form" "yes" "$(grep -q 'template=o2-feedback.yml' .claude/skills/prove-done/feedback.md && [ -f "$form" ] && echo yes)"
same "issue form has the o2-feedback label and a feedback field" "yes" "$(grep -q '^labels: \[o2-feedback\]' "$form" && grep -q 'id: feedback' "$form" && grep -q 'feedback=' .claude/skills/prove-done/feedback.md && echo yes)"
same "collect-feedback.sh looks for that label" "yes" "$(grep -q '"o2-feedback"' tools/collect-feedback.sh && echo yes)"

# 9. Trigger evals (docs/evals.md): one case per skill Claude can start by itself
auto="$(for d in .claude/skills/*/; do grep -q '^disable-model-invocation: true' "$d/SKILL.md" || basename "$d"; done | sorted)"
same "evals/ has a trigger case for each auto skill" "$auto" "$(grep -l 'tags: \[trigger\]' evals/*/prompt.md | cut -d/ -f2 | sorted)"
same "each trigger case checks for its own skill" "$auto" "$(for f in evals/*/graders/skill-fired.md; do sed -n 's/^input_match:.*?\([a-z0-9-]*\)"'"'"'$/\1/p' "$f"; done | sorted)"

# Version: the cloud setup line clones the tag of the current version, which has a CHANGELOG entry.
version="$(jq -r .version .claude-plugin/plugin.json)"
for f in README.md install.sh; do
  line="$(grep -m1 'git clone.*/tmp/o2' "$f")"
  same "$f setup line clones tag v$version" "--branch v$version" "$(printf '%s' "$line" | grep -o -- '--branch v[0-9.]*')"
  same "$f setup line removes /tmp/o2 first" "yes" "$(printf '%s' "$line" | grep -q 'rm -rf /tmp/o2 &&' && echo yes)"
done
same "CHANGELOG.md has an entry for $version" "yes" "$(grep -q "^## \[\{0,1\}$version\]\{0,1\}" CHANGELOG.md 2>/dev/null && echo yes)"

echo "consistency: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
