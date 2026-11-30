# ParamSim — parachutistes sans porteur pour DCS World

Ce dépôt réunit les travaux de recherche et de développement sur le largage de parachutistes dans DCS World, **sans avion porteur**. Deux mods indépendants ont été produits ; le choix entre les deux reste à faire.

| Mod | Principe | État |
|---|---|---|
| [ParaSim_V1](ParaSim_V1/) (+ [ParaSim_V1.zip](ParaSim_V1.zip)) | Une « arme » `PARA_T10` (modèle 3D de l'utilisateur) créée sans lanceur par une DLL ; descente à 5 m/s, dérive au vent | Validé en solo, sanitisé. En multijoueur, chaque client a besoin du mod (arme recréée par son `wsType`). |
| [ParaSimNative_V1](ParaSimNative_V1/) | Une vraie unité d'infanterie DCS parachutée par `woCar::initAirDropCar` du moteur | Validé en solo. Visuel en descente = modèle « pilote éjecté ». **Test multijoueur à faire** (serveur avec le mod, client sans). |

## Pour reprendre le travail

**Commencez par [SUITE_SESSION.md](SUITE_SESSION.md)** : décisions, état d'avancement, prochaines étapes et liste des fichiers.

La démarche et les outils d'analyse du moteur restent en local, hors dépôt (`C:\Users\Moi\tools\analyse\`).

Pour installer le tout sur un autre PC, suivez **[docs/ADAPTATIONS_AUTRE_PC.md](docs/ADAPTATIONS_AUTRE_PC.md)**. Les consignes pour Claude sont dans [CLAUDE.md](CLAUDE.md).

## Contenu

- `rapport_parachutiste_DCS.md` : rapport technique complet (approches, analyse du moteur, tests T01 à T12, détection des mods, multijoueur).
- `ParaSim_V1/`, `ParaSim_V1.zip` : mod ParaSim prêt à installer.
- `ParaSimNative_V1/` : mod ParaSimNative prêt à installer, avec la mission de test `ParaSimNative_Test.miz`.
- `sources/` : sources C++ des DLL (`native/paraspawn.cpp`, `native_woCar/paranative.cpp`) et générateur de la mission de test.
- `outils/parasim_dev/` : scripts de test Lua (t01 à t11), client `dcs_exec.py`, DLL expérimentales (`native_visual`, `native_freefall`).
- `outils/hooks_dev/ParaSimDev_bridge.lua` : hook de dev qui relie dcs-bridge à la mission en mode sanitisé.
- `outils/dcs-bridge/dcs-serve.example.yaml` : configuration de dcs-bridge (clé API à renseigner).
- `memoire_claude/` : consignes permanentes retenues par Claude (français, pas de MIST, tests au-dessus de Batumi).

Dépôt **privé**, qui sert uniquement à transférer le travail d'un PC à l'autre.

## Non inclus

- Les outils d'analyse du moteur, leurs résultats et les transcriptions de session : en local, hors dépôt.
- Les exécutables de dcs-bridge : à retélécharger.
- La clé API de dcs-bridge.
