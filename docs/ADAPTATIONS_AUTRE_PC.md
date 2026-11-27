# Adaptations à effectuer sur l'autre PC (tour)

Ce document liste, dans l'ordre, ce qu'il faut faire ou modifier pour reprendre le travail sur la tour. Les chemins du portable sont donnés tels quels ; remplacez-les par ceux de la tour.

Convention utilisée ci-dessous :
- `<SG>` = dossier de sauvegarde DCS de la tour : `C:\Users\<vous>\Saved Games\DCS.openbeta` ou `...\Saved Games\DCS` ;
- `<DCS>` = dossier d'installation de DCS : sur le portable, `C:\Program Files\Eagle Dynamics\DCS World OpenBeta` ;
- `<TOOLS>` = dossier des outils : sur le portable, `C:\Users\aling\tools`.

---

## 1. Récupérer le dépôt (privé)

```powershell
git clone https://github.com/FullGas1/ParamSim.git C:\Users\<vous>\github\FullGas1\ParamSim
```
Le dépôt est privé : il faut s'authentifier, soit par la fenêtre de Git Credential Manager, soit avec `gh auth login` au préalable.

## 2. Reprendre avec Claude Code

- Ouvrez le dossier du dépôt dans Claude Code. Le fichier **`CLAUDE.md`** à la racine est chargé automatiquement : il contient les consignes permanentes (français, pas de MIST, Batumi, CTLD…).
- Facultatif : recopiez `memoire_claude\*.md` dans le dossier mémoire du projet sur la tour, `C:\Users\<vous>\.claude\projects\<chemin-du-dépôt-encodé>\memory\`.
- Première demande à faire : « lis SUITE_SESSION.md et docs/ADAPTATIONS_AUTRE_PC.md ».

## 3. Utiliser les mods (aucune modification de fichier)

1. Repérez `<SG>` sur la tour.
2. Copiez le **contenu** de `ParaSimNative_V1\` dans `<SG>\` (fusion). Faites de même pour `ParaSim_V1\` si vous voulez aussi l'autre mod.
3. Ne touchez pas à `MissionScripting.lua` : les mods fonctionnent en mode sanitisé.
4. Lancez la mission `<SG>\Missions\ParaSimNative_Test.miz`, puis vérifiez dans `<SG>\Logs\dcs.log` :
   ```
   ParaSimNative (Main): module natif (état gui) : true OK paranative 0.1 ...
   SCRIPTING (Main): [ParaSimNative] API de mission chargée, version 0.1.0
   ```
5. **Version de DCS** : la DLL retrouve les fonctions du moteur par leur nom.
   - Si la tour a une version de DCS différente et que la ligne ci-dessus affiche une erreur (symbole introuvable), il faut refaire l'analyse (méthode en local, hors dépôt).
   - Le plus simple est d'avoir la même version sur les deux PC.
6. Pour ParaSim (arme) : le `wsType` est attribué dynamiquement. Les deux PC doivent avoir **les mêmes mods installés** pour les tests multijoueur.

## 4. Banc de test dynamique (dcs-bridge)

| Étape | Fichier | Modification |
|---|---|---|
| Installer dcs-bridge 1.0.0 (version précompilée) dans `<TOOLS>\dcs-bridge-1.0.0` | — | À retélécharger |
| Créer la configuration | `outils\dcs-bridge\dcs-serve.example.yaml` → `<TOOLS>\dcs-bridge-1.0.0\dcs-serve.yaml` | Remplacer `<A_RENSEIGNER>` par une **nouvelle** clé (chaîne aléatoire). Ports 8080 et 7777 à changer seulement s'ils sont déjà pris. |
| Installer le hook de dev | `outils\hooks_dev\ParaSimDev_bridge.lua` → `<SG>\Scripts\Hooks\` | Ligne 8 (`PORT = 7777`) seulement si le port TCP a changé |
| Client de test | `outils\parasim_dev\dcs_exec.py` | **Ligne 9** : `CFG = r"<TOOLS>\dcs-bridge-1.0.0\dcs-serve.yaml"`. **Ligne 17** : port 8080 seulement s'il a changé. |
| Test t03a | `outils\parasim_dev\tests\t03a_probe.lua` | **Ligne 2** : `local dir = '<dépôt>/outils/parasim_dev/native/'`, avec des `/`. Les autres tests utilisent `lfs.writedir()` et n'ont rien à changer. |

Lancement :
```powershell
cd <TOOLS>\dcs-bridge-1.0.0; .\dcs-serve.exe --config dcs-serve.yaml
```
Ensuite, avec DCS lancé et une mission en cours :
```powershell
python -I <dépôt>\outils\parasim_dev\dcs_exec.py "return env.mission.theatre"
```

Si `pip` échoue en SSL à cause d'un antivirus qui inspecte le HTTPS, faites `pip install truststore` ou utilisez la version précompilée de dcs-bridge.

## 5. Compiler les DLL

Les DLL compilées sont déjà dans le dépôt : cette étape n'est utile que pour modifier le C++.

1. Installez **Visual Studio 2022 Build Tools** (charge de travail « Développement Desktop en C++ », x64).
2. Vérifiez la **ligne 3** de chaque `build.bat` :
   ```
   call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat"
   ```
   Si la tour a une autre édition, adaptez `BuildTools` : `Community` ou `Professional`.

   Fichiers concernés :
   - `sources\native\build.bat` ;
   - `sources\native_woCar\build.bat` ;
   - `outils\parasim_dev\native\build.bat` ;
   - `outils\parasim_dev\native_woCar\build.bat` ;
   - `outils\parasim_dev\native_visual\build.bat` ;
   - `outils\parasim_dev\native_freefall\build.bat`.
3. Après compilation, copiez la DLL dans `<SG>\Mods\tech\ParaSimNative\bin\` (ou `ParaSim\bin\`), **DCS fermé** : la DLL est verrouillée tant que DCS tourne.

## 6. Analyse du moteur

Les outils et la méthode d'analyse ne sont pas dans le dépôt : ils restent en local (`C:\Users\Moi\tools\analyse\`) et se recopient à la main d'un PC à l'autre.

## 7. Régénérer les missions de test

La mission modèle est fournie dans `outils\missions\AAA_test_dynSpwan..miz`.
```powershell
python -I outils\parasim_dev\build_native_test_mission.py outils\missions\AAA_test_dynSpwan..miz ParaSimNative_V1\Missions\ParaSimNative_demo.lua <SG>\Missions\ParaSimNative_Test.miz
```
Chargez ensuite la mission par **Mission → Ouvrir** dans DCS, et non avec « relancer », qui rejoue l'ancienne `tempMission.miz`.

## 8. Vérification finale sur la tour

- [ ] Le dépôt est cloné, et `CLAUDE.md` est lu par Claude Code.
- [ ] ParaSimNative est installé ; `dcs.log` affiche `paranative 0.1` et `API de mission chargée`.
- [ ] La mission `ParaSimNative_Test.miz` montre 3 parachutages (10, 20 et 30 s), et le menu F10 fonctionne (depuis le TF-51D).
- [ ] *(dev)* `dcs_exec.py "return 1"` renvoie un résultat.
- [ ] *(dev)* Un `build.bat` compile sans erreur.
