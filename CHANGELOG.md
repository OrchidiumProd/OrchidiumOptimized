# Changelog

Les versions d'O2. Chaque version publiée a un tag `vX.Y.Z` sur `main`, que le script de setup
cloud clone (voir le README, mode C).

## [1.8.0] - 2026-12-29

Version allégée d'après les benchmarks (voir [docs/benchmark.md](docs/benchmark.md)) : O2 coûtait 20 à
40 % de plus que Claude par défaut, surtout à cause du texte chargé au démarrage et des hooks.

- CLAUDE.md réécrit en 29 lignes, et les trois règles de `.claude/rules/` y sont fondues : 2 000
  caractères toujours chargés au lieu de 6 700. La consigne de vérification est gardée et précisée :
  ajouter un test et le voir échouer sans la correction.
- Descriptions des skills et agents raccourcies de près de moitié. Celles de `tdd`, `root-cause` et
  `prove-done`, qui ne se déclenchaient pas aux évaluations, disent maintenant quelles demandes les
  concernent. Les demandes d'évaluation de `root-cause` et `prove-done` contiennent leur code.
- `write-plan` n'est plus demandé dès trois étapes, seulement pour un travail trop gros pour une
  session. `prove-done`, `execute-plan` et `finish-branch` ne relancent plus un contrôle déjà passé.
- Hooks plus rapides : la plupart des commandes et des lectures sont validées par bash seul, sans
  lancer `jq`, `sed` ni `awk`. Les décisions du garde-fou ne changent pas.
- `session-context` ne répète plus la branche et l'état git, que Claude Code donne déjà. Il ne parle
  que s'il y a un `HANDOFF.md`, une mémoire ou plusieurs repos.
- macOS (bash 3.2) : `rm -rf //` et `rm -rf /./` passaient le garde-fou, ils sont bloqués.
- `tests/consistency.sh` impose un plafond au texte toujours chargé.

## [1.7.3] - 2026-12-29

Premiers essais sur un vrai Windows :

- `guard-bash` bloque des suppressions PowerShell qui passaient : dans un bloc collé à son accolade
  (`if ($x) {Remove-Item C:\ -Recurse}`), par un pipe (`Get-ChildItem C:\ | Remove-Item -Recurse`),
  avec `-Path:C:\`, et derrière `powershell -Command`, `pwsh -c` ou `cmd /c` (`rd /s`, `del /s`), y
  compris lancés depuis Bash. Une liste filtrée (`Get-ChildItem -Filter *.pyc | Remove-Item`) passe.
- Entre guillemets doubles, une barre oblique inverse n'est plus retirée que là où bash la retire :
  `"C:\Users"` devenait `C:Users`.
- Benchmark : `scoped-change` n'échoue plus quand le nom de la méthode de test `test_fmt_name` est
  gardé. La consigne ne demande de renommer que la fonction.

## [1.7.2] - 2026-12-22

- `guard-bash` ne prend plus pour des commandes les lignes d'un heredoc, d'un texte entre
  guillemets sur plusieurs lignes ou d'un commentaire : écrire une doc ou un message de commit qui
  contient `rm -rf /` ou `source .env` était bloqué. Ce qui s'exécute reste vérifié : heredoc quand
  la commande lance aussi un shell (`bash <<EOF`, `cat <<EOF | sh`, script écrit puis lancé),
  `$( … )` dans un heredoc ou entre guillemets, texte de `bash -c`.
- `echo "$(true; rm -rf /)"` est maintenant bloqué : les `;`, `&&` et `|` d'une substitution entre
  guillemets n'étaient pas vus.
- Confirmation demandée pour `git restore --staged --worktree .`, `git restore --source=… .` et
  `git branch --delete --force`.

## [1.7.1] - 2026-12-22

Correctifs de `guard-bash` :

- Les commandes placées après un mot-clé du shell (`if`, `then`, `else`, `do`, `while`, `!`…), après
  une `{` en début de ligne, ou coupées par un `\` en fin de ligne sont maintenant vérifiées :
  `if true; then rm -rf /; fi` passait. `if [ -f .env ]` n'est plus bloqué à tort.
- Analyse bien plus rapide : un heredoc de 2 000 lignes dépassait le délai de 10 s, et la commande
  passait sans contrôle. Si le hook échoue ou dépasse quand même le délai, la commande est bloquée
  (`"onFailure": "block"`, Claude Code v2.1.295 ou plus).
- Bloqués : `rm -rf ../..` et tout chemin qui finit par `/..`, `find … -name .env -exec cat {}`.
- Confirmation demandée : `git clean --force`, `git checkout -f`, `git switch -f` et
  `--discard-changes`.

## [1.7.0] - 2026-12-22

- `guard-bash` demande confirmation dans trois nouveaux cas :
  - suppressions définitives : `gh repo delete` (et release, secret, `gh api -X DELETE`),
    `kubectl delete`, `terraform destroy`, `docker volume rm`, `docker system prune`, `dropdb`,
    `mkfs`, `dd` vers un disque ;
  - script téléchargé exécuté sans être lu : `curl … | sh`, `bash <(curl …)`, `irm … | iex` ;
  - fichier secret ajouté à git, nommé ou pris par `git add -A`.
- `guard-bash` surveille aussi l'outil PowerShell (Windows) : `Remove-Item -Recurse C:\`,
  `Get-Content .env`…
- Effort réglé pour les modèles 5.6, qui démarrent en `medium` : `high` pour `reviewer`,
  `root-cause` et `write-plan`, `low` pour `scout`.
- `scout` et `researcher` démarrent sans les CLAUDE.md (`omitClaudeMd`, Claude Code v2.1.271) :
  moins de tokens à chaque lancement.
- `evals/` : une demande type par skill automatique et deux demandes banales, à jouer avec
  `claude plugin eval` pour vérifier que les skills se déclenchent au bon moment. Voir
  `docs/evals.md`.

## [1.6.0] - 2026-12-21

- `session-context` : quand la session démarre dans un dossier qui n'est pas un repo (cas d'un
  thread de Projet, ou d'un dossier parent en local), il donne branche, `HANDOFF.md` et index
  mémoire de chaque repo qu'il contient, au lieu de ne rien dire.
- Modèle d'issue « Retour O2 » (`.github/ISSUE_TEMPLATE/o2-feedback.yml`) avec le label
  `o2-feedback` : le lien prérempli de `prove-done` l'utilise, ce qui marche aussi quand les
  issues vierges sont désactivées. `tests/consistency.sh` vérifie le circuit.
- Benchmark `bench/run.sh` : les mêmes tâches (corriger un bug, ajouter une option, trouver du
  code, renommer sans rien toucher d'autre) avec Claude Code par défaut et avec O2, chacune dans
  une configuration vierge. Le rapport compare réussite, coût, tokens, tours et durée. Voir
  `docs/benchmark.md`. Testé par `tests/bench.sh` avec un faux `claude`.

## [1.5.1] - 2026-12-21

Correctifs de la relecture v1.5.0, faite dans un thread de Projet avec O2 installé par le
script de setup cloud :

- Documentation : dans un thread de Projet, ni hooks ni règles `deny` ne s'appliquent, même
  installés par le setup cloud (vérifié). Le README ne le promet plus et ne conseille plus de
  retirer O2 des repos du Projet. Le CLAUDE.md demande de traiter les règles de sécurité comme
  des limites strictes dans ce cas.
- `self-check` reconnaît « installé mais non exécuté » et ne conseille plus le setup cloud pour
  les hooks.
- `equip` cherche en session cloud en clonant les sources publiques, et fait la recherche
  lui-même quand les sous-agents sont limités ; `write-plan` et `execute-plan` aussi.
- La ligne de setup cloud ne bloque plus le démarrage si le clonage échoue.
- `install.sh` n'active plus `autoMemoryEnabled`, et le retire à la mise à jour là où O2
  l'avait ajouté sans que tu le changes.
- Coûts fixes du README remis à jour, et vérifiés par `tests/consistency.sh`.

## [1.5.0] - 2026-12-21

- Tests des 4 hooks qui n'en avaient pas : `session-context.sh` (dont `--guidelines`, qui
  charge le CLAUDE.md en mode plugin), `auto-format.sh`, `compact-guide.sh` et `notify.sh`.
- `tests/consistency.sh` : la liste des skills et des agents est la même dans le CLAUDE.md,
  `self-check`, le schéma, le compte et le catalogue du README, et `plugin.json`. Il vérifie
  aussi que la ligne de setup cloud clone le tag de la version courante.
- `tests/all.sh` : une seule commande pour tout vérifier, en local comme en CI. Sans
  `shellcheck` installé, il le saute avec un avertissement (sauf en CI, où il échoue).
- Le script de setup cloud clone un tag de version (`--branch v1.5.0`) au lieu de `main`.
- Ajout de ce CHANGELOG.
- Retours sur O2 : `prove-done` n'écrit plus `.claude/memory/o2-feedback.md` dans les projets.
  Il propose d'ouvrir une issue sur le repo O2, seulement avec l'accord de l'utilisateur.
  `/o2-review` lit ces issues (et encore les anciens fichiers `o2-feedback.md`).
- `clarify` propose `equip` au lieu de le lancer d'office.

## [1.4.1] - 2026-12-21

Correctifs de la relecture v1.4 : l'outil Grep est surveillé par le garde-fou des secrets,
`scp`, `sftp`, `docker cp` et `$(<fichier)` sont bloqués sur un secret, une recherche récursive
demande confirmation quand un secret est dans le dossier, de nouveaux fichiers d'identifiants
sont reconnus, `rm -rf .git` et `rm -rf ~/.claude` demandent confirmation. `equip` ne cite plus
de nom de marketplace et copie les skills dans le projet en thread de Projet. Documentation.

## [1.4.0] - 2026-12-21

Skill `equip` : au cadrage, trouver, vérifier et installer les 0 à 3 skills utiles au projet.

## [1.3.0] - 2026-12-14

Garde-fous sans faux positifs sur le texte cité, nouveaux chemins d'exfiltration fermés, mise à
jour de l'installation plus sûre.

## [1.2.0] - 2026-12-10

Contournements des garde-fous corrigés, circuit `HANDOFF.md` et désinstallation réparés, skill
`o2-review`.

## [1.1.0] - 2026-12-10

Garde-fous et installeur renforcés, persistance en cloud, tests et CI, `self-check`, journal de
frictions, licence.

## [1.0.0] - 2026-12-10

Première version : CLAUDE.md, règles, skills, agents, hooks, plugin, installeur et guide.
