# Comment O2 fonctionne, en détail

Ce document explique les mécanismes de Claude Code sur lesquels O2 s'appuie, et pourquoi O2 est
construit ainsi.

## Ce qui se passe au démarrage d'une session

1. Claude Code charge son propre prompt système, puis les fichiers de « mémoire » :
   les `CLAUDE.md` du dossier de travail et des dossiers parents, `~/.claude/CLAUDE.md`, et les
   `.claude/rules/*.md` sans champ `paths:`.
2. Il liste les **noms et descriptions** des skills et des agents disponibles (pas leur contenu).
3. Il liste les noms des outils MCP (leurs schémas complets ne sont chargés qu'à l'usage).
4. Les hooks `SessionStart` s'exécutent ; ce qu'ils affichent est ajouté au contexte.

Dans un **thread de Projet**, chaque repo du Projet est cloné et son `CLAUDE.md`, son
`.claude/CLAUDE.md` et ses `.claude/rules/` (sans `paths:`) sont chargés, ainsi que ses skills,
agents et commandes. En revanche ses `.claude/settings.json` (hooks, permissions, `env`) et
`.mcp.json` ne sont pas appliqués, et les settings utilisateur (`~/.claude/settings.json`) non
plus, même remplis par le script de setup cloud : les outils d'un thread sont exécutés par un
serveur (`claude mcp serve`) qui ignore hooks et règles `deny`. C'est pour ça qu'O2 met
l'essentiel dans CLAUDE.md, règles, skills et agents, et réserve les hooks au terminal local.

## Pourquoi un CLAUDE.md si court

Chaque ligne de CLAUDE.md est relue à chaque message et prend un peu d'attention sur chaque
tâche, pertinente ou non. Les études et la documentation convergent : au-delà de ~200 lignes,
l'adhérence baisse. O2 vise environ 115 lignes toujours chargées (CLAUDE.md + 3 règles), et ne contient
que des principes qui s'appliquent à presque toutes les tâches. Le reste vit dans des skills.

Pourquoi pas de règles par langage (`paths: "**/*.ts"`) ? Parce qu'une règle avec `paths:` ne se
charge pas au démarrage d'un thread, et que ses motifs sont relatifs au repo qui la contient :
une règle d'O2 ne s'appliquerait qu'aux fichiers d'O2. Ce savoir-là appartient au CLAUDE.md ou
aux règles du projet lui-même.

## Pourquoi des hooks plutôt que des consignes pour la sécurité

Une phrase dans CLAUDE.md est une consigne : Claude la suit presque toujours, mais il garde le
droit de juger. Un hook est exécuté par Claude Code lui-même, à chaque fois. O2 suit la règle
officielle : **ce qui doit toujours ou ne jamais arriver est un hook ou une règle `deny` ; ce qui
relève du jugement est une consigne.**

Les garde-fous d'O2 utilisent deux niveaux :

- `deny` pour l'irréparable (supprimer `/` ou `~`, force-push sur main, lire des secrets, y
  compris via `cat` dans le shell) ;
- `ask` pour ce qui est destructeur mais parfois voulu (`git reset --hard`, `git clean -f`) :
  Claude Code te demande confirmation.

## Pourquoi ces skills et pas d'autres

Chaque skill auto-invocable ajoute sa description à chaque message. O2 n'en garde donc que 10
auto-invocables, aux descriptions courtes et distinctes (pour que Claude choisisse bien), et passe
en manuel (`disable-model-invocation: true`, coût nul) ceux qui ont des effets de bord ou servent
rarement : `execute-plan`, `finish-branch`, `context-audit`, `o2-review`. Un skill manuel est invisible pour
Claude : c'est pourquoi le CLAUDE.md les nomme et demande à Claude de te les proposer.

O2 ne réécrit pas les skills intégrés (`/code-review`, `/simplify`, `/debug`, `/verify`,
`/security-review`) et n'utilise pas leurs noms : un skill de projet du même nom les remplacerait.

## Pourquoi ces sous-agents

Les sous-agents intégrés (Explore, Plan, general-purpose) tournent par défaut sur le modèle de la
session. Les agents d'O2 apportent ce qu'ils n'ont pas :

- un **modèle moins cher** pour le travail mécanique (`scout`, `test-runner` sur Haiku) ;
- des **outils restreints** : le `reviewer`, le `scout` et le `test-runner` n'ont ni Edit ni Write,
  et Claude Code le garantit ; le `reviewer` et le `test-runner` gardent Bash, dont l'usage en
  lecture seule n'est qu'une consigne, comme la limite « docs seulement » du `doc-writer` ;
- un **format de retour court et structuré**, pour que leurs résultats ne remplissent pas le
  contexte principal ;
- une **mémoire partagée** : le `reviewer` lit `.claude/memory/` et propose des « Memory
  candidate » que la session principale enregistre avec `remember`.

Les noms de modèles génériques (`haiku`, `sonnet`, `inherit`) suivent automatiquement les
nouvelles versions.

## Le cycle de vie du contexte avec O2

```
session ──► travail ──► contexte qui grossit ──► statusline jaune/rouge
   ▲                                                    │
   │                    ┌───────────────────────────────┴───────────────┐
   │                    ▼                                               ▼
   │        même tâche : /compact <focus>                  tâche finie ou pause : /handoff
   │        (le hook PreCompact dit quoi garder,                    │
   │         le hook SessionStart ré-oriente)                       ▼
   └──────────────────────────────────── /clear ou nouvelle session + pickup
```
