# O2 — OrchidiumOptimized

**O2 est une configuration Claude Code prête à l'emploi** : une méthode de travail (CLAUDE.md),
14 skills, 6 sous-agents et 6 hooks, pensés pour que Claude travaille mieux en dépensant moins
de contexte et de tokens.

Il suffit d'ajouter ce repo à un Projet Claude Code (ou de l'installer comme plugin) pour que
Claude l'applique dans tous tes projets.

> Les fichiers lus par Claude (CLAUDE.md, skills, agents) sont en anglais : c'est plus compact
> en tokens et plus précis pour le modèle. Claude te répond quand même dans ta langue.

---

## Sommaire

1. [O2 en 30 secondes](#1-o2-en-30-secondes)
2. [Démarrage rapide](#2-démarrage-rapide)
3. [Les concepts expliqués](#3-les-concepts-expliqués)
4. [Le workflow type](#4-le-workflow-type)
5. [Catalogue : skills, agents, hooks](#5-catalogue--skills-agents-hooks)
6. [La mémoire](#6-la-mémoire)
7. [Contexte et tokens au quotidien](#7-contexte-et-tokens-au-quotidien)
8. [Les sous-agents](#8-les-sous-agents)
9. [Les commandes intégrées à connaître](#9-les-commandes-intégrées-à-connaître)
10. [Adapter O2 à un projet](#10-adapter-o2-à-un-projet)
11. [Limites connues et dépannage](#11-limites-connues-et-dépannage)
12. [Sources](#12-sources)

---

## 1. O2 en 30 secondes

```mermaid
%%{init: {"flowchart": {"wrappingWidth": 500}}}%%
flowchart TB
    A["<b>Toujours chargé</b> (~29 lignes)<br/>CLAUDE.md : comment travailler (périmètre, vérification,<br/>contexte, sous-agents, mémoire, sécurité)"]
    A --> S["<b>Skills</b> (à la demande)<br/>clarify, equip, write-plan, execute-plan,<br/>tdd, root-cause, prove-done,<br/>finish-branch, handoff, pickup,<br/>remember, self-check, context-audit,<br/>o2-review"]
    A --> G["<b>Sous-agents</b> (isolés)<br/>scout, researcher, test-runner,<br/>reviewer, implementer, doc-writer"]
    A --> H["<b>Hooks</b> (automatiques)<br/>contexte de session, guide de compaction,<br/>garde-fous bash et secrets,<br/>auto-format, notifications"]
```

L'idée directrice : **peu de choses toujours chargées, beaucoup de choses disponibles à la
demande, et des garde-fous automatiques pour ce qui ne doit jamais être oublié.**

Coût fixe mesuré : environ 750 tokens pour le CLAUDE.md, plus environ 615 tokens
pour les descriptions des skills et agents (environ 2,7 caractères par token, d'après le benchmark).
Les hooks ne coûtent rien en contexte, mais chacun ajoute un court délai.

Pour mesurer ce que ça change en coût et en réussite face à Claude Code par défaut, sur des
tâches réelles : `bench/run.sh` (voir [docs/benchmark.md](docs/benchmark.md)). Pour vérifier que
les skills se déclenchent au bon moment : `claude plugin eval` (voir [docs/evals.md](docs/evals.md)).

## 2. Démarrage rapide

Il y a trois façons d'utiliser O2. **Choisis-en une par contexte** : si deux sont actives en
même temps, les skills apparaissent en double (`handoff` et `o2:handoff`).

| Mode | Pour qui | Ce qui est actif |
| --- | --- | --- |
| A. Repo dans un Projet | Tes Projets sur claude.ai/code | CLAUDE.md, skills, agents |
| B. Plugin | Sessions locales, ou cloud hors Projet | Skills, agents, hooks + injection du CLAUDE.md |
| C. Installation locale | Ton terminal | Tout, y compris statusline et settings |

**Dans un thread de Projet, aucun hook ni aucune règle `deny` ne s'applique, quel que soit le
mode** : c'est vérifié avec O2 v1.5.0 installé par le script de setup cloud. Là, seules les
consignes (CLAUDE.md, skills) protègent.

### Mode A : ajouter O2 à un Projet (zéro installation)

1. Ouvre ton Projet sur claude.ai/code, puis **Project settings > Environment** (ou demande au
   coordinateur : « ajoute OrchidiumProd/OrchidiumOptimized au projet »).
2. Ajoute le repo `OrchidiumProd/OrchidiumOptimized`.
3. C'est tout : chaque nouveau thread clone O2 et charge son `CLAUDE.md`, ses
   skills et ses agents, à côté du repo sur lequel tu travailles.

À savoir : dans un thread de Projet, **les hooks et les settings d'O2 ne s'exécutent pas**, ni
ceux du repo, ni ceux installés au niveau utilisateur par le script de setup cloud. Les outils
d'un thread y sont exécutés par un serveur (`claude mcp serve`) qui n'applique pas les settings.
Garde donc O2 dans les repos du Projet : c'est ce qui charge son CLAUDE.md, ses skills et ses agents.

### Mode B : installer le plugin

En local (terminal, desktop, VS Code) :

```text
/plugin install o2 --marketplace OrchidiumProd/OrchidiumOptimized
```

Avant Claude Code v2.1.275, en deux étapes :

```text
/plugin marketplace add OrchidiumProd/OrchidiumOptimized
/plugin install o2@orchidium
```

Pour le cloud : ajoute la marketplace `OrchidiumProd/OrchidiumOptimized` sur
[claude.ai/customize/plugins](https://claude.ai/customize/plugins), active `o2`, puis démarre
une nouvelle session. Ce chemin n'a pas encore été testé en conditions réelles. Dans un thread
de Projet, ses hooks ne tourneront très probablement pas (voir plus haut) ; dans une session
cloud hors Projet, vérifie avec `self-check`.

Les hooks ont besoin de `jq` pour être rapides ; sans `jq`, ils utilisent un analyseur de secours
et continuent de protéger (le hook de démarrage le signale).

Un plugin ne peut pas fournir de CLAUDE.md : O2 contourne ça avec un hook `SessionStart` qui
injecte le CLAUDE.md au démarrage. Les skills apparaissent préfixés : `/o2:handoff`.

### Mode C : installation locale

```bash
git clone https://github.com/OrchidiumProd/OrchidiumOptimized ~/src/o2
~/src/o2/install.sh            # --dry-run pour voir avant, --uninstall pour retirer
```

Le script copie O2 dans `~/.claude/o2`, ajoute un bloc d'import à `~/.claude/CLAUDE.md` (ton
contenu est conservé), copie skills et agents, et fusionne hooks, statusline et règles `deny`
dans `~/.claude/settings.json`. Avant de les modifier, il sauvegarde `CLAUDE.md` et
`settings.json` dans `~/.claude/o2-backup-<date>/`. Le dossier `~/.claude/o2` lui-même est
remplacé à chaque installation, sans sauvegarde : pour personnaliser O2, modifie ton clone et
relance le script. Il est rejouable pour mettre à jour. Il nécessite `jq`.

Il peut aussi servir de **script de setup d'un environnement cloud**
(claude.ai/code > environnement > Setup script) :

```bash
rm -rf /tmp/o2 && git clone --depth 1 --branch v1.8.0 https://github.com/OrchidiumProd/OrchidiumOptimized /tmp/o2 && /tmp/o2/install.sh || echo "O2: setup failed, continuing without it"
```

La fin de la ligne (`|| echo …`) évite qu'un échec (tag absent, réseau) bloque le démarrage.
Dans un thread de Projet, ce setup n'apporte ni hooks ni règles `deny` (voir plus haut). Qu'il
apporte les skills et agents d'O2 à un Projet qui n'a pas O2 dans ses repos n'est pas encore
vérifié : lance `self-check` dans un tel thread pour le savoir. Son CLAUDE.md, lui, n'y est
probablement pas chargé : dans un thread où le setup avait installé O2, seul celui du repo O2 l'était.

Cette ligne installe une version figée (le tag `v1.8.0`), pas le dernier état de `main` : une
modification d'O2 n'atteint tes threads que quand tu changes ce numéro. Les nouveautés de
chaque version sont dans le [CHANGELOG](CHANGELOG.md).

### Vérifier que c'est chargé

| Commande | Ce que tu dois voir |
| --- | --- |
| `/context` | Le CLAUDE.md d'O2 sous « Memory files » |
| `/skills` | `clarify`, `write-plan`, `handoff`… |
| `/agents` | `scout`, `reviewer`, `test-runner`… |
| `/hooks` | Les hooks O2 (modes B et C, hors thread de Projet) |

Ou plus simple : demande « quels skills et agents O2 as-tu ? ».

## 3. Les concepts expliqués

### Contexte, tokens et cache

- **Le contexte**, c'est tout ce que Claude « a sous les yeux » : instructions, conversation,
  fichiers lus, résultats de commandes. Il est **renvoyé en entier à chaque message**.
- **Les tokens** mesurent cette quantité (environ 4 caractères = 1 token). Plus le contexte est
  gros, plus chaque message coûte cher, et plus l'attention de Claude se dilue : on parle de
  « context rot ».
- **Le cache** réduit le coût de ce qui ne change pas d'un message à l'autre. Il dure environ
  1 heure sur abonnement (5 minutes via API). Après une longue pause, repartir d'une session neuve
  avec une passation coûte souvent moins cher que de reprendre l'ancienne.
- Les modèles actuels ont une fenêtre de 1M tokens et compactent automatiquement : on manque
  rarement de place. **Le vrai enjeu est de ne pas payer pour du contexte inutile.**

### Qui se charge quand, et combien ça coûte

| Élément | Quand il se charge | Coût en contexte | Fiable à 100 % ? |
| --- | --- | --- | --- |
| `CLAUDE.md` | Début de chaque session | Tout le fichier, à chaque message | Non : Claude juge |
| `.claude/rules/*.md` (sans `paths:`) | Début de chaque session | Idem CLAUDE.md | Non |
| `.claude/rules/*.md` (avec `paths:`) | Quand Claude touche un fichier qui correspond | Seulement à ce moment | Non |
| Skill | Description au démarrage, contenu à l'appel | Faible ; nul si `disable-model-invocation` | Non |
| Sous-agent | Quand il est lancé | Contexte séparé ; seul son résumé revient | Non |
| Hook | Sur un événement (avant un outil, au démarrage…) | Zéro, sauf ce qu'il renvoie | **Oui** : exécuté par Claude Code |
| Règle `deny` des settings | À chaque appel d'outil | Zéro | **Oui** |
| Serveur MCP | Noms des outils au démarrage | Faible tant qu'on ne s'en sert pas | — |

Retiens deux règles :

1. **Ce qui doit toujours être su** va dans CLAUDE.md, court. Ce qui sert parfois va dans un skill.
2. **Ce qui ne doit jamais être oublié** (ne pas lire les secrets, ne pas force-push sur main)
   va dans un hook ou une règle `deny`, pas dans une phrase en MAJUSCULES : CLAUDE.md est une
   consigne, un hook est une garantie.

### Skill, sous-agent, hook : la différence

- **Skill** : une fiche de procédure que Claude lit quand il en a besoin (ou quand tu tapes
  `/nom`). Elle s'exécute dans ta conversation.
- **Sous-agent** : un collègue à qui Claude confie une tâche. Il travaille dans son propre
  contexte, avec ses propres outils et son propre modèle, et ne renvoie qu'un résumé.
- **Hook** : un script lancé automatiquement par Claude Code à un moment précis, sans que
  Claude ait à y penser.

Pour aller plus loin : [docs/fonctionnement.md](docs/fonctionnement.md).

## 4. Le workflow type

```
 clarify ──► equip ──► write-plan ──► /clear ──► execute-plan ──► prove-done ──► reviewer ──► finish-branch
  (quoi)     (outils     (comment,       (contexte    (étape par       (preuves)     (regard       (commit, PR)
             du projet,  dans un         propre)      étape, agents                  neuf)
             si accepté) fichier)                     en parallèle)
                       handoff ◄──── à tout moment : pause, fin de journée, contexte lourd ────► pickup
```

Tu n'as pas besoin de tout invoquer à la main : la plupart des skills se déclenchent seuls quand
la situation correspond. Pour une petite modification, Claude fait directement la modification
puis la vérifie.

Exemple de session complète, en prompts :

1. « Je veux ajouter un export CSV des factures. » → Claude utilise `clarify`, pose 3 ou 4
   questions avec des réponses par défaut, puis écrit une mini-spec. Pour un nouveau projet ou
   une nouvelle techno, Claude propose ensuite de lancer `equip`, qui cherche 0 à 3 skills à
   installer (souvent aucun) ; il ne le lance que si tu acceptes.
2. « Ok, fais le plan. » → `write-plan` écrit `docs/plans/2026-12-10-export-csv.md`.
3. `/clear`, puis `/execute-plan docs/plans/2026-12-10-export-csv.md` → Claude avance étape par
   étape, en lançant des `implementer` en parallèle pour les étapes indépendantes, et coche le plan.
4. Claude termine avec les preuves (`prove-done`) : commandes lancées, résultats, ce qui n'a pas pu être vérifié.
5. « Fais relire par le reviewer » puis `/finish-branch`.
6. Tu dois t'arrêter en plein milieu ? `/handoff`, puis plus tard dans une nouvelle session :
   « on reprend » → `pickup`.

Un exemple détaillé : [docs/workflow-exemple.md](docs/workflow-exemple.md).

## 5. Catalogue : skills, agents, hooks

### Skills

« Auto » = Claude peut le déclencher seul quand c'est pertinent. « Manuel » = seulement quand tu
tapes `/nom` : ces skills ont des effets de bord ou servent rarement, et ne coûtent rien tant que
tu ne les appelles pas. Claude ne les voit pas, mais le CLAUDE.md lui dit de te les proposer au
bon moment.

| Skill | À quoi il sert | Invocation | Exemple de demande |
| --- | --- | --- | --- |
| `clarify` | Poser les bonnes questions et écrire une mini-spec avant de coder | Auto | « J'aimerais un système de notifications » |
| `equip` | Au cadrage, si tu acceptes la proposition de `clarify` : trouver, vérifier et installer (avec ton accord, au niveau du projet) les 0 à 3 skills les plus utiles au projet, puis s'en servir | Auto | « Quels skills ajouter pour ce projet ? » |
| `write-plan` | Écrire un plan en petites étapes vérifiables dans un fichier | Auto | « Prépare un plan pour la migration » |
| `execute-plan` | Exécuter un plan étape par étape, en déléguant le parallélisable | Manuel | `/execute-plan docs/plans/x.md` |
| `tdd` | Cycle test rouge → vert → refactor | Auto | « Corrige ce bug, test d'abord » |
| `root-cause` | Débogage méthodique : reproduire, isoler, prouver | Auto | « Ce test échoue de temps en temps » |
| `prove-done` | Ne dire « fini » qu'avec des preuves | Auto | « Vérifie que c'est vraiment fini » |
| `finish-branch` | Vérifier, commiter, rédiger la PR, nettoyer | Manuel | `/finish-branch main` |
| `handoff` | Écrire `HANDOFF.md` pour reprendre plus tard | Auto | `/handoff`, ou « on s'arrête là pour aujourd'hui » |
| `pickup` | Reprendre depuis `HANDOFF.md`, la mémoire et git | Auto | « On reprend où on en était » |
| `remember` | Enregistrer un apprentissage durable dans `.claude/memory/` | Auto | « Retiens qu'on utilise pnpm » |
| `self-check` | Vérifier ce qui est vraiment chargé (CLAUDE.md, skills, agents, hooks) et ce qui manque | Auto | « Est-ce qu'O2 est bien actif ? » |
| `o2-review` | Rassembler les retours sur O2 (issues `o2-feedback` du repo O2) et en tirer une liste triée de correctifs pour O2, chacun avec son test | Manuel | `/o2-review` |
| `context-audit` | Mesurer ce que coûte la config et proposer des coupes ; créer un CLAUDE.md projet | Manuel | `/context-audit` ou `/context-audit init` |

### Sous-agents

| Agent | Modèle | Outils | Rôle |
| --- | --- | --- | --- |
| `scout` | Haiku, effort `low` | Lecture seule | Trouver où est défini ou utilisé quelque chose ; renvoie une carte `fichier:ligne` |
| `researcher` | Sonnet | Web + lecture | Recherche dans la doc et sur le web, réponse sourcée et datée |
| `test-runner` | Haiku | Bash + lecture | Lancer tests, builds, lint ; ne renvoie que les échecs condensés |
| `reviewer` | Celui de la session, effort `high` | Lecture + Bash (sans Edit ni Write), lit `.claude/memory/` | Relecture indépendante contre la spec : bugs, sécurité, tests ; pas de style |
| `implementer` | Sonnet | Édition + Bash | Réaliser une étape de plan bien définie |
| `doc-writer` | Sonnet | Édition limitée aux docs | README, changelog, docstrings à partir du diff |

`scout` et `researcher` démarrent sans les CLAUDE.md (`omitClaudeMd`) : ils cherchent et rapportent,
ils n'ont pas besoin des consignes de travail. Si une convention du projet compte pour la recherche,
le brief doit la donner.

Tu peux les appeler explicitement : « demande au scout où on gère l'authentification »,
« fais relire le diff par le reviewer contre docs/specs/x.md ».

### Hooks (modes B et C, hors thread de Projet)

| Hook | Quand | Ce qu'il fait |
| --- | --- | --- |
| `session-context` | Démarrage, reprise, après `/clear` et compaction | Signale à Claude un `HANDOFF.md` et l'index mémoire du repo ; se tait s'il n'y en a pas, car Claude Code donne déjà la branche et l'état git. Si la session démarre dans un dossier parent, donne aussi la branche et l'état de chaque repo qu'il contient (et, en mode plugin, le CLAUDE.md d'O2) |
| `compact-guide` | Avant une compaction | Dit quoi garder dans le résumé : objectif, décisions, fichiers, commandes, prochaines étapes |
| `guard-bash` | Avant chaque commande shell (Bash et PowerShell) | Bloque une suppression récursive de `/`, `~`, `$HOME`, du dossier courant, de `..`, `../..`, `*` ou d'un dossier système (même au milieu d'autres cibles, écrits `/./`, `$PWD` ou en chemin complet), le force-push ou la suppression de main/master (y compris `HEAD` depuis main), et la lecture, la copie ou l'envoi de secrets via le shell (`cat`, `grep`, `sed`, `cp .env`, `scp`, `docker cp`, `$(<.env)`…), y compris derrière `bash -c` ou `-lc`, `powershell -Command`, `cmd /c`, `eval`, `sudo -u`, `env`, `xargs`, `timeout`, `\rm`, `( … )`, `$( … )`, `if … then`, `for … do` ou `find -exec` pour les secrets ; demande confirmation pour `git reset --hard`, `git clean -f`, `branch -D`, `checkout -- .`, `restore .`, `checkout -f`, `switch --discard-changes`, un `find . -delete` sans filtre, `rm -rf .git`, `rm -rf ~/.claude`, une recherche récursive (`grep -r`, `rg --hidden`) sur un dossier qui contient un fichier secret, tout force-push, l'ajout d'un fichier secret à git (`git add .env`, ou `git add -A` s'il n'est pas ignoré), un script téléchargé exécuté sans être lu (`curl … \| sh`, `bash <(curl …)`, `irm … \| iex`), et des suppressions définitives (`gh repo delete`, `gh api -X DELETE`, `kubectl delete`, `terraform destroy`, `docker volume rm`, `docker system prune`, `dropdb`, `mkfs`, `dd` vers un disque). C'est un filet de sécurité contre les erreurs, pas une barrière contre un contournement délibéré : les globs (`cat .e*`), les variables (`f=.env; cat $f`), les substitutions et le code d'autres langages (`python3 -c 'open(".env")'`) ne sont pas analysés, et les secrets en variables d'environnement (`env`, `printenv`) ne sont pas protégés. Le texte entre guillemets (message de commit, motif de `grep`) n'est pas pris pour un fichier ni pour une commande, même sur plusieurs lignes ; un heredoc non plus, sauf si la commande lance aussi un shell (`bash <<EOF`, `bash x.sh`) et sauf ses `$( … )`, qui s'exécutent. Si le garde-fou échoue ou dépasse 10 s, la commande est bloquée (`onFailure`, Claude Code v2.1.295 ou plus) |
| `guard-secrets` | Avant lecture, écriture ou recherche (outil Grep) dans un fichier, notebooks compris | Bloque `.env`, `*.pem`, `*.key`, clés SSH privées, credentials (dont `~/.git-credentials`, le jeton de Claude Code, gcloud et les comptes de service) ; `.env.example` et les clés publiques `.pub` restent lisibles |
| `auto-format` | Après chaque édition | Formate le fichier seulement si le projet est configuré pour ce formateur : Prettier local, Ruff ou Black configurés dans `pyproject.toml`, gofmt avec `go.mod`, rustfmt avec `Cargo.toml`, shfmt avec `.editorconfig` |
| `notify` | Quand Claude attend ou a fini | Notification bureau (macOS, Linux) ; rien dans le cloud |

Les scripts sont dans [hooks/scripts/](hooks/scripts/), en bash, et ne disent rien quand tout
va bien. Ils sont couverts par des tests ([tests/](tests/)) lancés par la CI à chaque PR.

Dans un thread de Projet, aucun de ces hooks ne tourne, ni les règles `deny`, même installés par
le script de setup cloud : le CLAUDE.md demande alors à Claude de traiter ses règles de sécurité
comme des limites strictes, mais c'est une consigne, pas une garantie.

En local, les hooks déclarés dans le `.claude/settings.json` d'un repo ne se chargent que si la
session démarre à la racine de ce repo. Ouvert depuis un dossier parent, O2 n'apporte donc pas ses
hooks : pour les avoir partout sur ta machine, passe par le mode B ou C. `self-check` te dit ce
qui tourne vraiment.

## 6. La mémoire

Claude ne se souvient de rien d'une session à l'autre, sauf de ce qui est écrit quelque part.
O2 range chaque information au niveau le moins cher qui la rend disponible au bon moment :

| Niveau | Où | Chargé | Pour quoi |
| --- | --- | --- | --- |
| Règles permanentes | `CLAUDE.md` du projet | Chaque session | Commandes de test/build, pièges, décisions non visibles dans le code |
| Mémoire durable | `.claude/memory/` du projet (versionnée) | Index au démarrage : par le hook en modes B et C, par le pointeur du CLAUDE.md projet en mode Projet ; détails à la demande | Apprentissages, corrections répétées, préférences |
| Passation | `HANDOFF.md` à la racine du projet | Par `pickup` (et signalé par le hook de démarrage en modes B et C) | L'état d'une tâche en cours. En local, non commité ; en cloud, commité sur la branche de travail, sinon il disparaît avec la session |
| Retours sur O2 | Une issue `o2-feedback` sur le repo O2, jamais dans le projet | Jamais automatiquement : `/o2-review` les lit quand tu fais évoluer O2 | Une ligne datée chaque fois qu'une consigne O2 a gêné, manqué ou s'est trompée. `prove-done` les liste en fin de tâche et propose d'ouvrir l'issue, avec ton accord à chaque fois |
| Mémoire du Projet | Réglages du Projet claude.ai | Chaque thread du Projet | Règles communes à tous tes threads |

Pourquoi une mémoire versionnée dans le repo ? La « mémoire auto » de Claude Code est stockée sur la machine (`~/.claude/projects/…`) : elle **n'existe pas dans les
sessions cloud** et n'est pas partagée. `.claude/memory/` suit le code partout.

Bonnes pratiques :

- Une correction que tu as dû faire deux fois → « retiens ça » (`remember`).
- Une règle que chaque session doit connaître (une commande, une contrainte forte) → une ligne
  dans le CLAUDE.md du projet.
- Jamais de secret ni de donnée personnelle en mémoire.
- Pour améliorer O2, lance `/o2-review` dans une session sur ce repo : il lit les issues
  `o2-feedback` ouvertes (et les anciens fichiers `o2-feedback.md` d'avant la v1.5, via
  [tools/collect-feedback.sh](tools/collect-feedback.sh)), les trie et propose un correctif
  testé par problème. Le script ne fait que lire. Le repo O2 étant public, `prove-done` écrit
  ces retours sans rien citer du projet (ni nom, ni chemin, ni code). Si `gh` ne peut pas
  écrire sur le repo O2 (un thread de Projet n'atteint que ses propres repos), il te donne un
  lien qui ouvre l'issue préremplie, avec le modèle « Retour O2 » qui pose le label `o2-feedback`.

## 7. Contexte et tokens au quotidien

Les réflexes qui comptent le plus :

| Situation | Que faire |
| --- | --- |
| Nouvelle tâche sans rapport avec la précédente | `/clear` (gratuit, repart propre) |
| Session alourdie en pleine tâche | `/compact garde les changements d'API et les commandes de test` |
| Claude est parti dans une mauvaise direction | `/rewind` (ou Échap deux fois) plutôt qu'une 3e correction |
| Plan écrit, exécution longue à venir | `/clear` puis exécuter depuis le fichier du plan |
| Pause longue ou fin de journée | `/handoff`, puis nouvelle session + « on reprend » |
| Question rapide hors sujet | `/btw ta question` (n'ajoute rien à l'historique) |
| Savoir ce qui coûte | `/context` (contenu de la fenêtre), `/usage` (consommation par skill, agent, MCP) |
| Tâche difficile | `/effort high` ; `ultrathink` dans un seul message |
| Tâche simple, allers-retours rapides | `/effort low` |

Les modèles 5.6 démarrent en effort `medium`. O2 passe en `high` là où réfléchir plus compte :
`root-cause`, `write-plan` (jusqu'à la fin du tour) et le `reviewer`.

Ce qu'il n'est plus utile de faire avec les modèles actuels : écrire en MAJUSCULES, répéter
« réfléchis bien » (c'est l'effort qui contrôle ça), décrire toute l'architecture dans CLAUDE.md
(Claude lit le code), ou déléguer à un sous-agent « pour avoir une meilleure réponse ».

La statusline d'O2 (mode C) affiche en permanence : modèle, % de contexte (vert < 50 %,
jaune < 75 %, rouge au-delà), coût de la session, % de la limite 5 h, branche.

## 8. Les sous-agents

Un sous-agent démarre **sans ton contexte** et coûte ses propres tokens. Il vaut le coup pour :

- **du parallèle** : plusieurs étapes indépendantes en même temps ;
- **du bruit** : recherches larges, suites de tests, pages web, dont tu ne veux que la conclusion ;
- **un regard neuf** : une relecture par quelqu'un qui n'a pas vu le raisonnement.

Il ne vaut pas le coup pour une petite tâche, des étapes qui dépendent les unes des autres, ou
un échange itératif.

Certains environnements limitent les sous-agents : dans un thread de Projet claude.ai, Claude ne
les lance que si tu le demandes. La règle d'O2 s'y plie : Claude fait le travail lui-même et te
propose l'agent. Pour en profiter, demande-le (« fais chercher le scout », « fais relire par le
reviewer »).

Choisir le modèle : Haiku pour le mécanique (`scout`, `test-runner`), Sonnet pour le travail
ciblé (`researcher`, `implementer`, `doc-writer`), le modèle de la session pour le jugement
(`reviewer`).

Un bon brief de sous-agent contient : l'objectif, ce qui est déjà connu ou écarté, les fichiers
exacts, les limites de périmètre et le format de réponse attendu (court et structuré). C'est ce
que le CLAUDE.md demande à Claude.

## 9. Les commandes intégrées à connaître

O2 ne les réécrit pas : elles sont maintenues par Anthropic et bien faites.

| Commande | Usage |
| --- | --- |
| `/code-review` | Relecture du diff par un sous-agent neuf, centrée sur les bugs |
| `/simplify` | Nettoyage du code modifié : réutilisation, simplification |
| `/security-review` | Revue de sécurité des changements de la branche |
| `/verify` | Lancer l'application et constater le résultat |
| `/debug` | Aide au débogage intégrée |
| `/doctor` | Diagnostic de l'installation ; `/doctor prompt-audit` audite tes instructions |
| `/goal` | Fixer une condition de fin vérifiée après chaque tour (« tous les tests passent ») |
| `/loop` | Répéter une tâche à intervalle |
| `/context`, `/usage` | Voir ce qui occupe le contexte et ce qui consomme |
| `/clear`, `/compact`, `/rewind`, `/btw` | Gérer la conversation (voir section 7) |
| `/init` | Générer un premier CLAUDE.md (à élaguer ensuite, ou utiliser `/context-audit init`) |

## 10. Adapter O2 à un projet

- **Donner à Claude les infos du projet** : `/context-audit init` crée un CLAUDE.md projet court
  à partir de [son modèle](.claude/skills/context-audit/template.md). Le CLAUDE.md du projet
  garde toujours le dernier mot sur ce qui est spécifique au projet.
- **Démarrer la mémoire** : dis « retiens que… » ; `remember` crée `.claude/memory/` au besoin.
- **Masquer un skill d'O2** : `skillOverrides` dans les settings (voir
  [docs/personnaliser.md](docs/personnaliser.md)). Pour le remplacer, donne un autre nom à ta
  version : un skill du même nom ne gagne pas toujours (en mode local, les skills O2 sont
  personnels et passent avant ceux du projet).
- **Remplacer un agent d'O2** : un agent du même nom dans `.claude/agents/` du projet a priorité.
- **Rendre les tests obligatoires avant de finir** : ajoute un hook `Stop` au projet, voir
  [docs/personnaliser.md](docs/personnaliser.md).
- **Ignorer `HANDOFF.md`** : ajoute-le au `.gitignore` du projet. En local, il reste ainsi hors
  de git ; en cloud, `handoff` le force (`git add -f`) sur la branche de travail pour qu'il
  survive à la session, et Claude le retire (`git rm`) avant toute PR (`handoff`, `prove-done`,
  `finish-branch`).

## 11. Limites connues et dépannage

| Symptôme | Cause et solution |
| --- | --- |
| Pas de hooks dans un thread de Projet | Normal : un thread de Projet n'applique ni hooks ni règles `deny`, même installés par le script de setup cloud. Rien à corriger côté O2 : les consignes du CLAUDE.md prennent le relais |
| Skills en double (`handoff` et `o2:handoff`) | Deux modes actifs en même temps. Garde-en un seul |
| Les skills O2 n'apparaissent pas dans un thread | Thread trop ancien ou environnement auto-hébergé : démarre un nouveau thread |
| Un skill O2 masque un skill de ton projet | Même nom : renomme le tien, ou masque celui d'O2 avec `skillOverrides` |
| `pickup` ne trouve pas de `HANDOFF.md` dans un nouveau thread cloud | Le fichier n'avait pas été commité : `handoff` le commite désormais sur la branche de travail en cloud |
| `install.sh` refuse de démarrer | Installe `jq` |
| Sous Windows, les hooks échouent | Ce sont des scripts bash : installe Git for Windows (Git Bash) |
| Toutes les commandes shell sont bloquées | Le script `guard-bash.sh` est absent ou plante : relance `install.sh` (ou réinstalle le plugin) |
| Un hook bloque une commande légitime | Lance-la toi-même dans le terminal, ou adapte [hooks/scripts/guard-bash.sh](hooks/scripts/guard-bash.sh) |
| Claude ignore une règle | Vérifie `/context`. Si la règle doit être absolue, transforme-la en hook ou en règle `deny` |

## 12. Sources

O2 s'appuie sur la documentation officielle (décembre 2026) et sur les meilleures configs de la
communauté :

- Claude Code : [vue d'ensemble des extensions](https://code.claude.com/docs/en/features-overview),
  [best practices](https://code.claude.com/docs/en/best-practices),
  [mémoire](https://code.claude.com/docs/en/memory), [skills](https://code.claude.com/docs/en/skills),
  [sous-agents](https://code.claude.com/docs/en/sub-agents), [hooks](https://code.claude.com/docs/en/hooks),
  [plugins](https://code.claude.com/docs/en/plugins/overview),
  [Projets](https://code.claude.com/docs/en/claude-projects)
- [Session management et contexte 1M](https://claude.com/blog/using-claude-code-session-management-and-1m-context) (Anthropic)
- [Superpowers](https://github.com/obra/superpowers) (obra) : workflow brainstorm → plan → exécution → vérification
- [Everything Claude Code](https://github.com/affaan-m/ECC) (affaan-m) : persistance mémoire, compaction, orchestration
- [Writing a good CLAUDE.md](https://www.humanlayer.dev/blog/writing-a-good-claude-md) (HumanLayer)

Structure du repo et maintenance : [docs/maintenance.md](docs/maintenance.md). Pour contribuer :
[CONTRIBUTING](.github/CONTRIBUTING.md). Pour signaler une faille : [SECURITY](.github/SECURITY.md).

Licence : [MIT](LICENSE).
