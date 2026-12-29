# Vérifier que les skills se déclenchent

Un skill automatique ne sert que si Claude pense à le lancer. `evals/` contient une demande type
par skill automatique (« On reprend où on en était hier. » doit lancer `pickup`) et deux demandes
banales qui ne doivent en lancer aucun. `claude plugin eval` les joue avec O2 chargé comme plugin,
dans une session vierge.

## Lancer

Depuis la racine du repo, avec ta connexion Claude habituelle (Claude Code v2.1.299 ou plus récent) :

```bash
claude plugin eval . --ablation none --runs 1 --no-publish                    # premier essai : 12 runs
claude plugin eval . --ablation none --runs 3 --no-publish --max-cost-usd 10  # résultat fiable : 36 runs
```

Chaque run consomme ton abonnement ou ton crédit API ; `--max-cost-usd` fixe un plafond.
`--ablation none` évite les runs sans O2, inutiles ici : sans lui, ses skills n'existent pas.
`--no-publish` garde le rapport sur ta machine, dans `evals/results/` (ignoré par git).

| Pour | Option |
| --- | --- |
| Un seul skill | `--case pickup` |
| Seulement les demandes banales | `--tag no-trigger` |
| Un autre modèle | `--model sonnet` |

## Lire le résultat

- `SCORE` à 1.00 : le skill s'est lancé à chaque fois (ou aucun ne s'est lancé, pour les cas
  `no-skill-*`).
- Score bas sur un skill : sa `description` ne correspond pas à la façon dont tu formules la
  demande. Corrige-la, puis relance ce cas avec `--case`.
- Score bas sur `no-skill-*` : une description est trop large.
- Une erreur `max_turns` ou `timeout` dans `NOTES` : le skill a pu se lancer, mais la session a été
  coupée. Regarde le rapport avant de conclure.

Chaque run démarre dans un dossier vide : si la demande parle d'un code, elle doit le contenir. Sans
ça, Claude cherche des fichiers absents au lieu de lancer le skill.

Ces cas mesurent le déclenchement, pas la qualité du travail fait ensuite. Pour le coût et la
réussite face à Claude Code par défaut, voir [benchmark.md](benchmark.md).

## Ajouter un cas

Un dossier `evals/<nom-du-skill>/` avec `prompt.md` (la demande, écrite comme tu la taperais, sans
nommer le skill) et `graders/skill-fired.md` (copie celui d'un autre cas et change le nom).
`tests/consistency.sh` vérifie que chaque skill automatique a le sien ; la CI ne lance pas les
évaluations elles-mêmes, qui demandent une connexion Claude.
