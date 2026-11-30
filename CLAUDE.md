# Consignes pour Claude — projet ParamSim (parachutistes DCS World)

## Consignes permanentes de l'utilisateur (impératives)

- **Toujours répondre en français**, sans exception : messages, récapitulatifs, boutons, questions.
- **Livrables en anglais** : code, commentaires, messages en jeu et dans `dcs.log`, menus, noms visibles dans les missions, scripts de construction, CI, et **titres et messages de commit**. Seule la documentation livrée est en **anglais et en français** (`dist/README.md` et `dist/README_fr.md`).
- **Pas de MIST** : missions de test et mods utilisent uniquement l'API native de DCS.
- **Tous les parachutages de test se font au-dessus de Batumi** (carte Caucase).
- **Pas de porteur** (ni IA ni joueur) : le largage se fait sans appareil.
- Le soldat au sol après l'atterrissage est géré par le script appelant (CTLD le fait déjà), pas par le mod.
- **CTLD** : tout développement passe par le workflow grill → PRD → issue, et on échange avec l'utilisateur **avant** tout travail sur CTLD.
- Les outils de dev (hook `ParaSimDev_bridge.lua`, mod ParaSim) restent installés tant que l'utilisateur ne demande pas de les retirer.

## Pour reprendre

Lire dans l'ordre :
1. `SUITE_SESSION.md` : état, décisions, prochaines étapes ;
2. la méthode d'analyse, en local hors dépôt : `C:\Users\Moi\tools\analyse\` ;
3. `docs/ADAPTATIONS_AUTRE_PC.md` : chemins à adapter sur ce PC.

Le rapport technique complet est dans `rapport_parachutiste_DCS.md`.
