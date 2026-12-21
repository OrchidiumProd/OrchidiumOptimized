# Structure du repo et maintenance

```
CLAUDE.md                  # méthode de travail, toujours chargée (garder < ~65 lignes)
.claude/rules/             # 3 règles toujours chargées (garder < ~55 lignes au total)
.claude/skills/<nom>/      # skills (SKILL.md + fichiers éventuels, ex. context-audit/template.md)
.claude/agents/*.md        # sous-agents
.claude/settings.json      # garde-fous actifs quand on travaille sur O2 lui-même
hooks/hooks.json           # hooks du plugin (chemins via ${CLAUDE_PLUGIN_ROOT})
hooks/scripts/*.sh         # scripts des hooks (bash ; jq si présent, sinon analyseur de secours)
hooks/scripts/lib.sh       # fonctions partagées : lecture JSON, décision, détection des secrets
.claude-plugin/            # plugin.json (pointe vers .claude/skills et .claude/agents) + marketplace.json
settings/                  # modèle de settings utilisateur + statusline (mode local)
tests/                     # tests des hooks, de l'installeur et des outils (lancés par la CI)
tools/                     # outils de maintenance (collecte des o2-feedback.md)
.github/workflows/ci.yml   # CI : syntaxe, shellcheck, JSON, frontmatter, tests, version
.github/                   # CONTRIBUTING, SECURITY, code de conduite, modèles d'issue et de PR, dependabot
install.sh                 # installation locale (mode C)
docs/                      # guides détaillés (non chargés par Claude)
```

Une seule source de vérité : le plugin réutilise `.claude/skills` et `.claude/agents`, et le
mode local copie le repo entier. Toute modification se fait donc à un seul endroit.

## Avant de publier une modification

La CI ([.github/workflows/ci.yml](../.github/workflows/ci.yml)) vérifie tout cela à chaque PR ;
pour le faire en local :

- `tests/hooks.sh`, `tests/install.sh` et `tests/tools.sh` passent (ajoute un cas de test pour tout nouveau motif
  de garde-fou, dangereux et légitime).
- `shellcheck -S warning install.sh hooks/scripts/*.sh settings/statusline.sh tests/*.sh tools/*.sh`
- `jq empty hooks/hooks.json settings/settings.user.json .claude/settings.json .claude-plugin/*.json`
- `claude plugin validate .` passe. L'icône est `.claude-plugin/icon.png`
  (PNG carré, 512 à 2048 px, moins de 2 Mo). Elle ne devient l'icône de l'annuaire qu'une fois, à la
  première soumission du plugin : la changer ensuite ne change pas l'icône publiée.
- Si O2 est aussi installé en mode C sur ta machine, les garde-fous tournent deux fois quand tu
  ouvres ce repo (son `.claude/settings.json` et `~/.claude/settings.json`) : c'est sans danger.
- Mesurer ce qui est toujours chargé : `wc -l CLAUDE.md .claude/rules/*.md`.
- Incrémenter `version` dans `.claude-plugin/plugin.json` dès qu'un fichier du plugin change
  (la CI le vérifie), sinon les installations plugin ne se mettent pas à jour.

## Faire évoluer O2 à partir de l'usage

- Dans chaque projet, `prove-done` note les frictions avec O2 dans `.claude/memory/o2-feedback.md`
  (une ligne datée : ce qui a gêné ou manqué, et le changement suggéré).
- Pour une nouvelle version, lance `/o2-review` : il rassemble ces fichiers, regroupe les retours
  qui reviennent et propose pour chacun un correctif et le test qui le prouve. Traite-les dans une
  PR sur ce repo (en montant la version de `plugin.json`, la CI le vérifie), puis marque les
  lignes traitées `[done] <version>`.
- Dans un projet, `self-check` (« est-ce qu'O2 est bien actif ? ») dit ce qui est réellement
  chargé : utile avant de conclure qu'une consigne ne marche pas.
