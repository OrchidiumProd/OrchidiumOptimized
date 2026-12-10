# Structure du repo et maintenance

```
CLAUDE.md                  # méthode de travail, toujours chargée (garder < ~70 lignes)
.claude/rules/             # 3 règles toujours chargées (garder < ~45 lignes au total)
.claude/skills/<nom>/      # skills (SKILL.md + fichiers éventuels)
.claude/agents/*.md        # sous-agents
.claude/settings.json      # garde-fous actifs quand on travaille sur O2 lui-même
hooks/hooks.json           # hooks du plugin (chemins via ${CLAUDE_PLUGIN_ROOT})
hooks/scripts/*.sh         # scripts des hooks (bash + jq)
.claude-plugin/            # plugin.json (pointe vers .claude/skills et .claude/agents) + marketplace.json
settings/                  # modèle de settings utilisateur + statusline (mode local)
templates/                 # CLAUDE.md projet, HANDOFF.md, mémoire
install.sh                 # installation locale (mode C)
docs/                      # guides détaillés (non chargés par Claude)
```

Une seule source de vérité : le plugin réutilise `.claude/skills` et `.claude/agents`, et le
mode local copie le repo entier. Toute modification se fait donc à un seul endroit.

## Avant de publier une modification

- `claude plugin validate .` passe.
- `jq empty hooks/hooks.json settings/settings.user.json .claude/settings.json .claude-plugin/*.json`
- `bash -n install.sh hooks/scripts/*.sh settings/statusline.sh`
- Tester les garde-fous avec une entrée JSON, par exemple :
  `echo '{"tool_input":{"command":"rm -rf /"}}' | hooks/scripts/guard-bash.sh`
- Mesurer ce qui est toujours chargé : `wc -l CLAUDE.md .claude/rules/*.md`.
- Incrémenter `version` dans `.claude-plugin/plugin.json` (sinon les installations plugin ne se
  mettent pas à jour).
