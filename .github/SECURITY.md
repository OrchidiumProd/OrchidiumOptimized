# Politique de sécurité

## Versions maintenues

Seule la dernière version publiée d'O2 (celle de `.claude-plugin/plugin.json` sur `main`)
reçoit des correctifs de sécurité.

## Signaler une vulnérabilité

Ne publie pas de vulnérabilité dans une issue publique.

Signale-la en privé depuis l'onglet **Security** du dépôt, bouton
[**Report a vulnerability**](https://github.com/OrchidiumProd/OrchidiumOptimized/security/advisories/new).
Décris le problème, comment le reproduire et son impact possible.

Sont concernés en particulier :

- un garde-fou des hooks (`hooks/scripts/`) contournable, ou qui laisse passer un secret ;
- `install.sh` qui écrit ou écrase des fichiers hors de ce qui est annoncé ;
- une instruction d'O2 qui pousse Claude à exposer des secrets ou à agir sans accord.

Tu recevras une réponse sous 7 jours. Une fois le correctif publié, la vulnérabilité est
divulguée dans un avis de sécurité GitHub, avec ton nom si tu le souhaites.
