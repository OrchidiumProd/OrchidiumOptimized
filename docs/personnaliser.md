# Personnaliser O2

## Rendre les tests obligatoires avant que Claude termine

Ajoute un hook `Stop` dans le `.claude/settings.json` du **projet** (pas d'O2), avec la commande
de test du projet. Si elle échoue, Claude reçoit la sortie d'erreur et continue à travailler :

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          { "type": "command", "command": "pnpm tsc --noEmit 1>&2 && pnpm vitest run --silent 1>&2 || exit 2" }
        ]
      }
    ]
  }
}
```

Rappel : ce hook ne s'exécute pas dans les threads de Projet cloud. Après 8 blocages consécutifs
sans action, Claude Code laisse quand même Claude s'arrêter.

## Remplacer ou masquer un skill ou un agent d'O2

- **Masquer sans modifier** (settings du projet ou personnels) :

```json
{ "skillOverrides": { "context-audit": "off", "tdd": "user-invocable-only" } }
```

Valeurs : `on`, `name-only`, `user-invocable-only` (seulement via `/nom`), `off`.

- **Remplacer un skill** : crée ta version sous un **autre nom** et masque celle d'O2. Un skill du
  même nom ne gagne pas toujours : les skills personnels passent avant ceux du projet, et en mode
  local les skills d'O2 sont personnels.
- **Remplacer un agent** : `.claude/agents/<même-nom>.md` dans le projet a priorité sur l'agent
  personnel.

## Changer le modèle d'un agent

Copie l'agent dans `.claude/agents/` du projet et modifie `model:` (`haiku`, `sonnet`, `opus`,
`inherit`) ou `effort:` (`low` à `max`). Exemple : un `reviewer` sur `opus` pour un projet critique.

Si ta session tourne en `xhigh` ou `max`, le `high` fixé par O2 dans `reviewer`, `root-cause` et
`write-plan` est plus bas : monte-le ou retire la ligne dans ta copie.

## Ajouter un skill à O2

1. Crée `.claude/skills/<nom>/SKILL.md` avec une `description` qui commence par le cas d'usage
   principal (c'est elle que Claude lit pour décider).
2. Si le skill a des effets de bord (commit, push, envoi, déploiement), ajoute
   `disable-model-invocation: true`.
3. Garde le `SKILL.md` court ; mets les références longues dans des fichiers à côté, cités dans
   le `SKILL.md`.
4. Ajoute une ligne dans la section « O2 toolbox » du `CLAUDE.md` et dans le README.
5. Teste : une session avec et sans le skill, sur une vraie demande.

## Garde-fous : ajuster les règles

Les motifs bloqués sont dans [../hooks/scripts/guard-bash.sh](../hooks/scripts/guard-bash.sh) et
[../hooks/scripts/guard-secrets.sh](../hooks/scripts/guard-secrets.sh). Ils renvoient `deny`
(bloqué) ou `ask` (confirmation demandée). Après modification, en mode local, relance
`install.sh` pour mettre à jour la copie dans `~/.claude/o2`.
