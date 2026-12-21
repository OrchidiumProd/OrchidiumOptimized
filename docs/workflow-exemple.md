# Exemple de bout en bout

Scénario : ajouter un export CSV des factures dans une application web.

## 1. Cadrer

> Toi : J'aimerais pouvoir exporter les factures en CSV.

Claude (skill `clarify`) lit rapidement le code de facturation, puis :

> Quelques questions avant de coder (réponds « ok » pour garder mes choix par défaut) :
> 1. Quelles factures : toutes, ou celles du filtre affiché ? (défaut : le filtre affiché)
> 2. Quelles colonnes ? (défaut : numéro, date, client, montant HT, TVA, TTC, statut)
> 3. Séparateur : virgule ou point-virgule pour Excel FR ? (défaut : point-virgule)
> 4. Volume max attendu ? (défaut : jusqu'à 50 000 lignes, en streaming)

Après ta réponse, Claude écrit `docs/specs/2026-12-10-export-csv.md` (objectif, périmètre,
contraintes, critères d'acceptation).

Le projet et sa techno ne sont pas nouveaux, donc Claude ne propose pas `equip`. Sur un projet
neuf, il t'aurait proposé ici de le lancer ; si tu acceptes, `equip` cherche 0 à 3 skills
adaptés (par exemple un skill de tests pour le framework), avec leur source, et attend ton
accord avant de les installer dans le projet.

## 2. Planifier

> Toi : Ok, fais le plan.

`write-plan` délègue la recherche des fichiers au `scout` (Haiku, peu coûteux), puis écrit
`docs/plans/2026-12-10-export-csv.md` avec 6 étapes, chacune avec ses fichiers et sa commande de
vérification. Les étapes 3 et 4 (sérialiseur et bouton d'UI) sont marquées `[parallel]`.

## 3. Repartir propre et exécuter

> Toi : /clear
> Toi : /execute-plan docs/plans/2026-12-10-export-csv.md

Claude relit le plan (rien d'autre), fait les étapes 1 et 2 lui-même, lance deux `implementer`
en parallèle pour les étapes 3 et 4, confie la suite de tests au `test-runner` (seuls les échecs
reviennent), et coche le plan au fur et à mesure.

## 4. Prouver et faire relire

Claude termine avec `prove-done` :

> Fait : export CSV du filtre courant, 7 colonnes, séparateur `;`, streaming.
> Preuves : `pnpm vitest run src/invoices` → 42 passés, 0 échec ; `pnpm tsc --noEmit` → OK.
> Non vérifié : le rendu dans Excel Mac (pas disponible ici).

> Toi : Fais relire par le reviewer contre la spec.

Le `reviewer` signale un cas limite (client sans nom → colonne vide non échappée). Claude corrige
avec un test.

## 5. Livrer

> Toi : /finish-branch main

Commits propres, description de PR (pourquoi, quoi, comment c'est vérifié, risques).

## Et si tu dois t'arrêter au milieu ?

> Toi : /handoff

`HANDOFF.md` est écrit (objectif, état, décisions, pistes écartées, prochaines étapes). Le
lendemain, dans une nouvelle session :

> Toi : On reprend.

`pickup` relit `HANDOFF.md`, la mémoire et `git log`, résume en 4 lignes et continue.
