# Contribuer à O2

Merci de vouloir améliorer O2. En participant, tu acceptes le
[code de conduite](CODE_OF_CONDUCT.md).

## Signaler un problème ou proposer une idée

- **Bug** ou **idée** : ouvre une [issue](https://github.com/OrchidiumProd/OrchidiumOptimized/issues/new/choose)
  avec le modèle adapté.
- **Faille de sécurité** : jamais en issue publique, suis la [politique de sécurité](SECURITY.md).

## Proposer une modification

`main` est protégée : tout passe par une pull request, et la CI doit être verte pour fusionner.

1. Crée une branche depuis `main`.
2. Fais une modification ciblée : une PR = un sujet. Respecte les limites de taille de
   [docs/maintenance.md](../docs/maintenance.md) (CLAUDE.md, règles).
3. Lance les tests en local :
   ```bash
   tests/hooks.sh && tests/install.sh && tests/tools.sh
   ```
   Ajoute un cas de test pour tout nouveau motif de garde-fou, dangereux et légitime.
4. Si un fichier du plugin change (`CLAUDE.md`, `.claude/rules`, `.claude/skills`,
   `.claude/agents`, `hooks`, `.claude-plugin`), incrémente `version` dans
   `.claude-plugin/plugin.json`. La CI le vérifie.
5. Ne commite ni `HANDOFF.md`, ni secret, ni fichier de configuration locale.
6. Ouvre la PR et remplis le modèle.

Les PR sont fusionnées en *squash* : le titre de la PR devient le message du commit sur `main`,
il doit donc dire clairement ce qui change.
