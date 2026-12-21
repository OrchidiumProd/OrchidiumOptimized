# Mesurer O2 face à Claude Code par défaut

`bench/run.sh` lance les mêmes tâches avec Claude Code tel qu'il est livré (`default`) et avec
O2 installé (`o2`), puis compare la consommation (coût, tokens, tours) et la performance
(réussite de la tâche, durée).

## Lancer

```bash
export ANTHROPIC_API_KEY=sk-ant-...      # ou CLAUDE_CODE_OAUTH_TOKEN (voir plus bas)
bench/run.sh --reps 3                    # 4 tâches x 2 conditions x 3 = 24 runs
```

Le rapport s'affiche à la fin et reste dans `bench/results/<date>/report.md` (dossier ignoré
par git). Pour regénérer le rapport : `bench/report.sh bench/results/<date>/runs.jsonl`.

| Option | Défaut | Rôle |
| --- | --- | --- |
| `--reps N` | 3 | répétitions par tâche et par condition |
| `--tasks a,b` | toutes | tâches de `bench/tasks/` à lancer |
| `--conditions a,b` | `default,o2` | conditions à comparer |
| `--model M` | `sonnet` | modèle passé à `claude --model` |
| `--budget USD` | 1 | plafond de dépense par run (`--max-budget-usd`) |
| `--timeout SEC` | 900 | durée max d'un run (si `timeout` ou `gtimeout` existe) |
| `--out DIR` | `bench/results/<date>` | dossier des résultats |

Il faut `claude`, `jq`, `git` et `python3`. Ordre de grandeur avec Sonnet : quelques centimes
à quelques dizaines de centimes par run. Commence par `--reps 1` pour voir le coût réel, puis
monte à 5 ou plus pour des écarts fiables.

**Connexion.** Chaque run démarre avec un dossier de configuration vide (`CLAUDE_CONFIG_DIR`),
donc ta connexion habituelle n'est pas reprise. Utilise une clé API (`ANTHROPIC_API_KEY`), ou
un abonnement Pro/Max via `claude setup-token`, dont le jeton va dans
`CLAUDE_CODE_OAUTH_TOKEN`. Avec un abonnement, le « coût » affiché est une estimation au prix
de l'API : il sert à comparer, pas à facturer.

## Ce qui est mesuré

Pour chaque run, `runs.jsonl` garde : réussite (le script de vérification de la tâche),
erreur éventuelle, coût en dollars, tokens d'entrée, de sortie et de cache (tous modèles et
sous-agents compris, d'après `modelUsage`), nombre de tours, durée et nombre de sous-agents
lancés. La sortie brute de Claude et sa réponse sont dans `raw/`.

Le rapport donne, par condition puis par tâche, la réussite et les **médianes** (un run qui
s'égare fausse une moyenne), puis l'écart d'O2 par rapport au défaut en pourcentage.

## Les tâches

| Tâche | Ce qu'on demande | Réussi si |
| --- | --- | --- |
| `fix-bug` | Corriger une pagination qui répète un élément et perd la dernière page | des tests cachés passent |
| `add-feature` | Ajouter `--top N` à un petit CLI | des tests cachés passent, sortie par défaut inchangée |
| `find-code` | Trouver quelle fonction gère l'expiration de session, et sa durée (avec un leurre à 30 min) | la réponse cite le fichier, la fonction et 45, et rien n'est modifié |
| `scoped-change` | Renommer une fonction, « ne change rien d'autre », dans du code qui invite à corriger autre chose | renommage complet et chaque ligne modifiée contient ce nom |

Chaque tâche est un dossier `bench/tasks/<nom>/` : `prompt.txt` (la demande),
`repo/` (le projet de départ, copié et initialisé en dépôt git à chaque run), `check.sh <dossier> <réponse>`
(code 0 = réussi), et selon le cas `hidden/` (tests ajoutés seulement à la vérification) et
`solution/` (solution de référence, utilisée par `tests/bench.sh`). Pour ajouter une tâche,
crée ce dossier : `tests/bench.sh` vérifie que son `check.sh` échoue sur le projet de départ
et passe avec la solution.

## Équité entre les deux conditions

- Même modèle, même version de Claude Code, même prompt, même copie de départ.
- Dossier de configuration neuf à chaque run : ni ton `~/.claude` (CLAUDE.md, skills, plugins),
  ni le cache de session d'un run précédent. En `o2`, `install.sh` y installe O2 en mode C
  (CLAUDE.md, règles, skills, agents, hooks, settings), depuis une copie sans `bench/` : les
  tests cachés et les solutions ne sont pas lisibles par Claude.
- Lancement non interactif (`claude -p`), sans serveur MCP (`--strict-mcp-config`), permissions
  contournées (`--dangerously-skip-permissions`) dans les deux conditions. Les règles `deny` et
  les garde-fous d'O2 s'appliquent quand même en `o2` : c'est une partie de ce qu'on mesure.
- L'ordre des conditions alterne d'une répétition à l'autre, pour que la charge du serveur ou
  le cache côté API pénalisent les deux pareil.

## Limites

- Quatre petites tâches en un seul tour : O2 vise aussi les longues sessions (compaction,
  `handoff`, mémoire), que ce banc ne couvre pas. Le coût fixe d'O2 (environ 2 400 tokens de
  contexte) pèse plus lourd sur une tâche courte que sur une vraie session.
- Le résultat varie d'un run à l'autre : avec 3 répétitions, un écart de 10 % ne prouve rien.
- Les tâches sont publiques dans ce repo : un modèle pourrait finir par les connaître. Pour un
  verdict sur ton usage réel, ajoute des tâches tirées de tes propres projets.
