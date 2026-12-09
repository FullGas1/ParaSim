> **⚠️ ParaSimNative a déménagé.** Ce dépôt est archivé et ne recevra plus de versions.
> Le mod est maintenant entretenu dans l'atelier du mainteneur et publié, avec ses étapes d'installation, son dernier
> téléchargement et son contrat d'intégration, sur sa propre page : **<https://github.com/FullGas1/DCS-mods/tree/main/ParaSimNative>**.
> Les anciennes versions restent consultables ici.

# ParaSim — parachutage natif pour DCS World

*English version: [README.md](README.md).*

Ce dépôt contient le **code source** de **ParaSimNative**, un mod DCS World qui largue en parachute des groupes de vraies unités d'infanterie DCS depuis un appareil (IA ou joueur), en utilisant uniquement le mécanisme de parachutage intégré à DCS. Pendant la descente, DCS affiche son modèle d'origine du pilote F-15 sous voile ; une fois au sol, chaque parachutiste est une unité d'infanterie normale.

**Pour installer et utiliser le mod**, téléchargez la dernière version depuis la page [Releases](../../releases) et suivez son `README_fr.md` (français) ou `README.md` (anglais) : ce sont les fichiers [dist/README_fr.md](dist/README_fr.md) et [dist/README.md](dist/README.md).

## Organisation du dépôt

| Chemin | Contenu |
|---|---|
| `src/native/paranative.cpp` | module Lua natif (`paranative.dll`) qui appelle la fonction DCS `woCar::initAirDropCar` |
| `src/mod/` | fichiers installés dans `Saved Games\DCS...\` : `Mods\tech\ParaSimNative\` (déclaration du mod, API de mission) et `Scripts\Hooks\ParaSimNative_hook.lua` |
| `src/missions/` | script de démonstration et mission modèle |
| `examples/` | exemple de script appelant (embarquement, largage, regroupement, contrôle) |
| `dist/` | README livrés dans le paquet |
| `docs/INTEGRATION.md` | contrat d'intégration pour les scripts appelants (CTLD, autres frameworks), en anglais |
| `tools/package.ps1` | construit `paranative.dll` et le zip de distribution |
| `tools/check_no_decompilation.ps1` | échoue si un fichier suivi contient une sortie de décompilation |
| `.github/workflows/build.yml` | CI |

Seul le code source est suivi : la DLL et le zip sont construits par la CI.

## Construire en local

Il faut Visual Studio Build Tools (MSVC x64) sous Windows :

```powershell
powershell -ExecutionPolicy Bypass -File tools\package.ps1 -Label local
```

Le paquet est écrit dans `build\ParaSimNative-<version>-local.zip`. La version est lue dans `ParaSimNative.version`, dans `src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua`.

## CI et versions

- **Chaque push et pull request** : contrôle anti-décompilation, compilation, paquet publié comme artefact.
- **Chaque push sur `main`** : la pré-release mobile **`rc`** est remplacée par la nouvelle construction.
- **Version officielle à la demande** : Actions > build > Run workflow avec la case `release` cochée publie **`v<version>`**. Elle est refusée si cette version existe déjà : augmentez d'abord `ParaSimNative.version`.

## Règles

- Tous les livrables (code, commentaires, messages en jeu et dans le journal, messages de commit) sont en anglais ; la documentation livrée est en anglais et en français.
- Aucune sortie de décompilation n'est jamais commitée : seulement du code original et des conclusions rédigées avec nos propres mots. La CI le vérifie.
