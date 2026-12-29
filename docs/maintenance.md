# Structure du repo et maintenance

```
CLAUDE.md                  # méthode de travail, toujours chargée (2 200 caractères au plus)
.claude/skills/<nom>/      # skills (SKILL.md + fichiers éventuels, ex. context-audit/template.md)
.claude/agents/*.md        # sous-agents
.claude/settings.json      # garde-fous actifs quand on travaille sur O2 lui-même
hooks/hooks.json           # hooks du plugin (chemins via ${CLAUDE_PLUGIN_ROOT})
hooks/scripts/*.sh         # scripts des hooks (bash ; jq si présent, sinon analyseur de secours)
hooks/scripts/lib.sh       # fonctions partagées : lecture JSON, décision, détection des secrets
.claude-plugin/            # plugin.json (pointe vers .claude/skills et .claude/agents) + marketplace.json
settings/                  # modèle de settings utilisateur + statusline (mode local)
tests/                     # tests ; tests/all.sh lance tout (CI et local)
tools/                     # outils de maintenance (collecte des retours sur O2)
bench/                     # benchmark O2 contre Claude par défaut (docs/benchmark.md)
evals/                     # une demande type par skill automatique (docs/evals.md)
CHANGELOG.md               # nouveautés de chaque version taguée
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

- `tests/all.sh` passe. C'est la commande que lance la CI : syntaxe et `shellcheck` des scripts,
  JSON, frontmatter des skills et agents, tests des hooks, de l'installeur et des outils, et
  cohérence des listes de skills et d'agents recopiées dans la doc. Sans `shellcheck` installé
  (cas des sessions cloud), il le saute avec un avertissement ; la CI, elle, échoue. Ajoute un
  cas de test pour tout nouveau motif de garde-fou, dangereux et légitime.
- Un skill ou un agent ajouté, renommé ou retiré : mets à jour les listes du CLAUDE.md, de
  `self-check` (étape 2), du README (schéma, compte, catalogue) et de `plugin.json` pour les
  agents. Un skill automatique a aussi son cas dans `evals/`. `tests/consistency.sh` dit lesquelles
  ne correspondent pas.
- Une `description` de skill modifiée : relance son cas, `claude plugin eval . --case <skill>
  --ablation none --no-publish` (voir [evals.md](evals.md) ; demande une connexion Claude).
- `claude plugin validate .` passe. L'avertissement `ICON_MISSING` est attendu : il ne compte
  que pour une publication dans l'annuaire des plugins.
- Si O2 est aussi installé en mode C sur ta machine, les garde-fous tournent deux fois quand tu
  ouvres ce repo (son `.claude/settings.json` et `~/.claude/settings.json`) : c'est sans danger.
- Mesurer ce qui est toujours chargé : `wc -c CLAUDE.md`. `tests/consistency.sh` impose un plafond au CLAUDE.md
  et aux descriptions : pour y ajouter une ligne, retires-en une autre.
- Incrémenter `version` dans `.claude-plugin/plugin.json` dès qu'un fichier du plugin change
  (la CI le vérifie), sinon les installations plugin ne se mettent pas à jour.

## Publier une version

1. Dans la PR : monter `version` dans `.claude-plugin/plugin.json`, ajouter son entrée en tête
   de `CHANGELOG.md`, et mettre le même numéro dans la ligne de setup cloud (`--branch vX.Y.Z`
   dans le README et en tête de `install.sh`). `tests/consistency.sh` vérifie que les trois
   concordent.
2. Après la fusion, taguer le commit de `main` et pousser le tag :
   `git tag vX.Y.Z origin/main && git push origin vX.Y.Z`. Tant que le tag n'existe pas, la
   ligne de setup du README échoue.
3. Dans les environnements cloud qui utilisent O2, remplacer l'ancien numéro par le nouveau
   dans le script de setup.

## Faire évoluer O2 à partir de l'usage

- En fin de tâche, `prove-done` liste les frictions avec O2 (une ligne datée : ce qui a gêné ou
  manqué, et le changement suggéré) et propose d'en faire une issue `o2-feedback` sur ce repo,
  avec ton accord à chaque fois. Rien n'est écrit dans le projet. Avant la v1.5, ces lignes
  allaient dans `.claude/memory/o2-feedback.md` de chaque projet : ces anciens fichiers sont
  encore lus.
- Pour une nouvelle version, lance `/o2-review` : il rassemble ces retours, regroupe ceux qui
  reviennent et propose pour chacun un correctif et le test qui le prouve. Traite-les dans une
  PR sur ce repo (en montant la version de `plugin.json`, la CI le vérifie), puis ferme les
  issues traitées en citant la version (et marque `[done] <version>` les anciennes lignes).
- Dans un projet, `self-check` (« est-ce qu'O2 est bien actif ? ») dit ce qui est réellement
  chargé : utile avant de conclure qu'une consigne ne marche pas.
