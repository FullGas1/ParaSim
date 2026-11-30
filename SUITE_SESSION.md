# Reprise de session — ParamSim (état au 27/11/2026)

Ce document permet de reprendre le travail sur un autre PC, avec Claude ou sans lui. Pour reprendre avec Claude : ouvrez ce dépôt et demandez-lui de lire `SUITE_SESSION.md`, `README.md` et `rapport_parachutiste_DCS.md`.

## 1. Consignes permanentes de l'utilisateur

- **Toujours répondre en français** : textes, récapitulatifs, boutons, questions. C'est impératif.
- **Pas de MIST** : uniquement l'API native de DCS.
- **Tous les parachutages de test au-dessus de Batumi** (Caucase).
- **Pas de porteur**, ni IA ni joueur : le largage se fait sans appareil.
- Le soldat au sol après l'atterrissage est géré par le **script appelant**, pas par le mod (CTLD le fait déjà).
- **CTLD** : tout développement passe par le workflow grill → PRD → issue, et on échange avec l'utilisateur **avant** tout travail sur CTLD.
- Les outils de dev restent installés pour l'instant : hook `ParaSimDev_bridge.lua` et mod ParaSim.

## 2. Décisions prises

1. **Création d'objet sans porteur** : via des DLL natives chargées dans l'état Lua « gui », lui-même joint depuis la mission par `net.dostring_in('gui', ...)`. Ce chemin fonctionne avec un `MissionScripting.lua` **sanitisé**.
2. **Identité du parachutiste** : le **code pays** (et non la coalition) est passé à l'API ; le script appelant fait la conversion pays → coalition.
3. **Descente** visée et calibrée à **5 m/s** pour `PARA_T10` (masse 130, `chute_diam` 7,5, `chute_Cx` 1,89).
4. **Deux mods indépendants** sont conservés pour choisir plus tard : **ParaSim**, qui utilise une arme, et **ParaSimNative**, qui utilise une infanterie native.
5. **Intégration CTLD envisagée** : dépendance facultative, vérifiée au moment du largage, via un adaptateur `ctld.paradrop`. Rien n'est commencé, il faut passer par grill/PRD/issue.
6. **Pistes abandonnées** :
   - piste C, qui remplaçait les chaînes du modèle « pilote » : le modèle vient de l'objet-type et non de la chaîne ;
   - valeur `parachute = 261` : donne un pilote WWII ;
   - `woFreeFall::Create`, même avec le `wsType` de `PARA_T10` : objet invisible.

## 3. État d'avancement

| Élément | État |
|---|---|
| Arme sans lanceur (`spawnWeaponByUniqueResourceName`, Weapons.dll) | ✅ validé (event SHOT sans initiateur, aucun event à l'impact) |
| ParaSim V1 : calibration 5 m/s, pays/coalition, mode sanitisé, stick de 10 | ✅ validé en solo |
| ParaSim en multijoueur | ⚠️ chaque client a besoin du mod. Le `wsType` est attribué dynamiquement : risque d'écart entre machines (un numéro fixe est possible) |
| ParaSimNative V1 : unité au sol avec le bon pays et la bonne coalition, descente d'environ 4,3 à 4,5 m/s, atterrissage en environ 177 s depuis 800 m | ✅ validé en solo |
| Mission `ParaSimNative_Test.miz` : 3 déclencheurs à 10, 20 et 30 s (rouge, bleu, neutre), menu F10, 2 TF-51D observateurs | ✅ validé en solo |
| ParaSimNative en multijoueur : est-ce qu'un client **sans** le mod voit la descente et le soldat ? | ✅ testé le 29/11/2026 : le joueur voit bien les parachutistes générés (apparence « pilote ») |
| Visuel en descente de ParaSimNative | 🔬 le modèle vient de l'objet-type (catégorie 10, `visual.parachute`) ; substitution Lua en test (T12, hypothèse H1) |
| Liste des mods actifs depuis une mission (`net.dostring_in('gui', ...)` : `pluginsById`, `pluginsEnabled`…) | ✅ faisable (voir le rapport) |

## 4. Prochaines étapes possibles

> **Décision du 30/11/2026** : le largage de parachutistes se limite à une version **native DCS, sans APIX** :
> ParaSimNative V2 (sources dans `src/`, voir la section CI ci-dessous), qui utilise uniquement `woCar::initAirDropCar`, le modèle d'origine du pilote F-15
> (types `Soldier M4`, `JTAC`, `Paratrooper RPG-16`) et aucun modèle ajouté.
> - L'API distribuée est `ParaSimNative.dropGroup(appareil, troupes, opts)`. Le largage part toujours d'un appareil, IA ou joueur ; les écarts aléatoires sont appliqués à chaque sortie.
> - Le stick à appareil virtuel ne sert qu'aux tests (`outils/parasim_dev/tests/t13_stick_realiste.lua`) et n'est pas distribué.
> - Test du 30/11/2026 (mission en cours, DLL chargée depuis le dépôt) : 3 appareils IA (C-130, An-26B, C-130) ont largué 3 × 10 parachutistes au-dessus de Batumi, sans erreur. Le rendu visuel reste à confirmer par l'utilisateur.
> - Les pistes de modèle personnalisé (ParaSimMod, `SetModelByName`) et l'intégration à APIX ci-dessous sont mises de côté.
> - **Option B retenue** : l'embarquement (manifeste multi-groupes), la recomposition et la vérification restent dans le script appelant. Voir l'exemple `examples/ParaSimNative_example_group.lua`.
>   - ParaSimNative fournit le porteur de voile pour les types non largables (`Soldier M249`, `2B11 mortar` : valeur `visual.parachute` nulle) et `onGroupLanded(landed, n)`, qui donne le point d'atterrissage de chaque unité.
>   - Test T14 validé le 30/11/2026, configuration cible sans APIX : 4 M4, 2 M249, 1 JTAC et 2 mortiers largués d'un C-130 IA, recomposés à leurs points d'atterrissage avec une destination, groupe conforme, visuel du pilote F-15 confirmé.
> - La vitesse de descente (environ 4,3 m/s) est fixée par le moteur, et aucune fonction exportée ne permet de la varier.
> - Configuration DCS de ce PC : APIX retiré (hook et mod à la Corbeille) ; installés : ParaSimNative V2 et le pont de dev.
>
> **Sources, paquet et CI** (30/11/2026) : le dépôt ne publie que les sources ; la DLL et le zip sont construits par la CI.
> - `src/native/paranative.cpp` : module natif ; `src/mod/` : arborescence à installer (sans la DLL) ; `src/missions/` : script de démo et mission modèle ; `examples/` : exemple de script appelant ; `dist/README.md` et `dist/README_fr.md` : README anglais et français livrés dans le paquet. Tous les livrables sont en anglais (code, messages, commits) ; seule la documentation livrée existe aussi en français.
> - `tools/package.ps1 [-Label rc.N]` construit `build/ParaSimNative-<version>[-label].zip`. La version est lue dans `ParaSimNative.lua` (`ParaSimNative.version`). En local, une reconstruction immédiate peut échouer quelques dizaines de secondes, le temps que Windows relâche le zip précédent.
> - `tools/check_no_decompilation.ps1` refuse tout fichier suivi contenant des traces de décompilation.
> - `.github/workflows/build.yml` :
>   - chaque push ou pull request : contrôle, compilation, paquet en artefact ;
>   - push sur `main` : pré-release mobile `rc` remplacée ;
>   - lancement manuel (« Run workflow », case `release`) : release `v<version>`, refusée si elle existe déjà (augmenter d'abord `ParaSimNative.version`).

1. ~~Test multijoueur de ParaSimNative~~ : fait le 29/11/2026, le joueur voit les parachutistes. ParaSimNative est la **solution de niveau 1** (il requiert APIX, `FullGas1/DCS-API-Extension`).
2. **Visuel « infanterie sous voile »**, livré avec APIX, qui serait alors à installer aussi chez les clients :
   - H1 : modifier `visual.parachute` en Lua dans `db.Units.Cars` (état « gui »), en cours de mission → ❌ **échec** le 29/11/2026. Un JTAC jamais largué, passé de 19 à 261, et un Soldier M4 déjà largué, passé de 19 à 261, descendent tous deux en pilote F-15. Le moteur ne relit pas la base Lua. (Le test « RPG-16 » n'a pas pu être lu : la capture montrait le témoin.)
   - H1' : faire la même modification au démarrage de DCS, par un mod (`outils/parasim_dev/visual_test_mod`, JTAC 19 → 261) → ⚠️ **test invalide** le 29/11/2026 : l'environnement des mods n'a pas de `pcall`, et le mod a planté avant de modifier quoi que ce soit. H1' est refait dans `ParaSimMod/entry.lua` ;
   - H2 : déclarer un objet-type de catégorie 10, avec un index fixe et un modèle d'infanterie ;
   - C'' natif : corriger `desc+0x68` en mémoire → ✅ **validé** le 29/11/2026 avec la DLL de test `outils/parasim_dev/native_parachute/paratest.dll`. La lecture donne 19 pour JTAC (décalages `woCar+0x2c8` puis `+0x68` confirmés) ; après écriture de 261, un nouveau JTAC descend en pilote WWII. Le descripteur est commun au type, sur la machine locale, jusqu'au redémarrage de DCS.
   - H2 par `declare_loadout` (`ParaSimMod`, `wsType` {1,3,35,30001}) → ❌ aucun objet-type (10, 30001) créé. La catégorie 10 ne contient que les index 1 à 59 et 255 à 368. L'environnement des mods n'a ni `pcall` ni `print`.
   - H3 : `viObjectShape::SetModelByName('PARA_T10')` (edObjects.dll, exporté) juste après `initAirDropCar` → ✅ le modèle du mod s'affiche en descente, mais couché (construit pour une arme, dans l'axe X) et sans la voile standard.
   - **Modèle de référence** (valeur 19) : `Bazar/World/Shapes/pilot_f15_00.edm` = pilote, voile et suspentes réunis, Y vers le haut. Séquence de parachutage sur l'**argument 3** : 0 debout, ≈0,12 extraction, ≈0,22 à 0,3 voile ouverte et pilote suspendu (le moteur pose 0,261), ≈0,39 atterrissage, ≈0,74 voile qui retombe, 1 debout. Autres arguments : 0, 5 (marche), 6 (course), 8 (mort), 10 (tête masquée ?). `pilot_parashut.edm` est l'équivalent sur l'argument 0 ; `parachute_animation.edm` contient la voile seule (argument 3) ; `pilot_f15_parachute.edm` est la voile abandonnée au sol à l'atterrissage.
   - Cahier des charges du fantassin : un seul `.edm`, Y vers le haut, soldat et voile intégrés, séquence sur l'argument 3 calquée sur `pilot_f15_00` (au minimum : voile ouverte et soldat suspendu entre 0,2 et 0,35).
   - H4 : `ParaSimMod` 0.2.0 (`Shapes/FG_paratrooper.edm`, `Textures/FG_paratrooper.zip`, voile texturée par `pilot_f15_parachute`) et `SetModelByName('FG_paratrooper')` juste après `initAirDropCar` → ✅ **validé en solo** le 29/11/2026 : fantassin armé, debout sous la voile blanche, orange et verte, ouverte, animation correcte en descente.
   - Suite : (1) vérifier l'atterrissage (animation de contact, puis retour au modèle de l'unité) ; (2) intégrer `setmodel` à l'API de largage (APIX ou ParaSimNative) ; (3) en multijoueur, appliquer le modèle chez chaque client qui a le mod, puisque l'appel ne vaut que sur la machine qui le fait ; (4) intégrer ParaSimMod à APIX.
3. **Enrichir ParaSimNative** : larguer un stick de plusieurs parachutistes, régler la vitesse de l'appareil virtuel, choisir le type d'infanterie selon le pays.
   - Objectif (consigne du 29/11/2026) : simuler un parachutage **depuis un appareil**, avion ou hélicoptère. L'appel accepte un paramètre facultatif `transporterObjectName`. S'il est fourni, la position, l'altitude et la vitesse de largage sont lues sur cet appareil.
   - Sans `transporterObjectName`, un appareil virtuel **par défaut** fixe l'altitude et la vitesse de largage. Le largage reste sans porteur réel ; les tests continuent sans appareil, au-dessus de Batumi.
   - L'API `APIX.Paradrop.drop` d'APIX a la même signature que `ParaSimNative.drop` : choisir où faire évoluer le code.
   - **Réglage par défaut du stick**, validé par l'utilisateur le 29/11/2026 (test H11, `outils/parasim_dev/tests/t13_stick_realiste.lua`) :

     | Paramètre | Valeur par défaut |
     |---|---|
     | Hauteur de largage | 400 m sol, ±8 m par parachutiste |
     | Vitesse de l'appareil virtuel | 60 m/s (≈ 117 kt) |
     | Vitesse de sortie dans l'axe | 60 ±5 m/s par parachutiste |
     | Vitesse verticale de sortie | 0 à -3 m/s |
     | Portes | deux, en alternance gauche / droite |
     | Écart latéral | 3 à 8 m de l'axe, impulsion de 1 à 2 m/s vers l'extérieur |
     | Intervalle entre sorties | 0,55 à 1,0 s, tiré à chaque sortie (rythme irrégulier) |
     | Axe de test | piste 31 de Batumi (`getRunways()[1]`, cap vrai = `-course`), stick centré sur le milieu de la piste |
     | Modèle | `FG_paratrooper` (ParaSimMod) |

     Les sorties d'un stick restent programmées après l'appel : il faut pouvoir les annuler (`timer.removeFunction`) avant d'effacer ou d'interrompre un stick. `math.randomseed` n'existe pas dans le Lua des missions DCS.
   - **À FAIRE : intégrer dans l'API de largage** (`APIX.Paradrop`) : le stick par défaut ci-dessus, `transporterObjectName` (position, altitude et vitesse lues sur l'appareil, appareil virtuel par défaut sinon), le changement de modèle `SetModelByName('FG_paratrooper')` après `initAirDropCar` (fonction `setmodel` de `paratest.cpp`), l'annulation des sorties en attente, et l'intégration de ParaSimMod (modèle et textures) dans APIX.
   - Client du pont VEAF installé sur ce PC : `outils/parasim_dev/dcs_exec_veaf.py`. Il lit la clé dans `CTLD\dcs-client.yaml` sans l'afficher.
4. Si ParaSim est retenu : fixer un `wsType` numérique identique sur toutes les machines.
5. Éventuellement, un complément visuel facultatif côté client pour remplacer le modèle « pilote ».
6. Intégration CTLD : uniquement après échange avec l'utilisateur et via grill → PRD → issue.

## 5. Mise en place sur un nouveau PC

1. **Installer un mod** : copier le contenu de `ParaSimNative_V1/` (ou de `ParaSim_V1/`) dans `Saved Games\DCS.openbeta\` (ou `Saved Games\DCS\`).
2. **Compiler les DLL** (facultatif, elles sont déjà fournies) : avec Visual Studio Build Tools (x64), lancer `sources/native_woCar/build.bat` ou `sources/native/build.bat`.
3. **Tests dynamiques avec dcs-bridge** :
   - installer dcs-bridge 1.0.0 (version précompilée) ;
   - copier `outils/dcs-bridge/dcs-serve.example.yaml` vers `dcs-serve.yaml` et y renseigner une clé ;
   - copier `outils/hooks_dev/ParaSimDev_bridge.lua` dans `Saved Games\...\Scripts\Hooks\` ;
   - utiliser `outils/parasim_dev/dcs_exec.py @tests/xxx.lua`.

   Les chemins `C:\Users\aling\...` codés dans les scripts sont à adapter.
4. **Analyse du moteur** (facultatif) : outils et méthode en local, hors dépôt.

## 6. Points techniques clés (aide-mémoire)

- **Environnements Lua** :
  - mission : sanitisé ;
  - « gui » : `require` disponible, joignable par `net.dostring_in('gui', code)` ;
  - les hooks tournent dans un état isolé, distinct de « gui ».
- **`WeaponSpawnData`** :
  - +0x00 flags ; +0x08 lanceur ; +0x10 ID imposé ;
  - +0x28 `wPosition3<double>`, position en +0x88 ;
  - +0xA8 vitesse (3 float).
  - Nom attendu : `weapons.bombs.<nom>`.
- **`woCar::initAirDropCar(uint carrierId, const wPosition3<float>&, const Vec3f&)`** (Transport.dll), appelé avec `carrierId = 0`. `wPosition3<float>` fait 0x40 octets, position en +0x30. L'objet se trouve par `RegisterManager::instance` (edObjects.dll), puis vfunc +0x10(id), puis +0x38.
- **Types d'infanterie largables** (`visual.parachute`) :
  - Soldier M4, JTAC, Paratrooper RPG-16 : 19 ;
  - Infantry AK (et ver2/ver3), Paratrooper AKS-74 : 11 ;
  - soldier_wwii_us : 261.
- **Particularités** :
  - `Unit:inAir()` renvoie `false` pendant la descente native : utiliser `onLanded` ;
  - le menu F10 n'existe que pour un joueur aux commandes d'un appareil ;
  - `net.load_mission` ne fonctionne pas en solo.

Le détail complet se trouve dans `rapport_parachutiste_DCS.md`.

## 7. Fichiers créés

| Chemin | Rôle |
|---|---|
| `rapport_parachutiste_DCS.md` | Rapport technique complet |
| `ParaSimNative_V1/Mods/tech/ParaSimNative/entry.lua` | Déclaration du plugin (0.1.0) |
| `ParaSimNative_V1/Mods/tech/ParaSimNative/bin/paranative.dll` | DLL : `probe`, `airdrop` → `woCar::initAirDropCar` |
| `ParaSimNative_V1/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua` | API mission `ParaSimNative.drop(type, pays, point, vitesse, {onLanded})` |
| `ParaSimNative_V1/Scripts/Hooks/ParaSimNative_hook.lua` | Charge la DLL dans « gui » et injecte l'API dans la mission |
| `ParaSimNative_V1/Missions/ParaSimNative_Test.miz`, `ParaSimNative_demo.lua` | Mission de test (Batumi) et script de démonstration avec le menu F10 |
| `ParaSim_V1/Mods/tech/ParaSim/...` | Mod ParaSim : `entry.lua`, `Database/para_weapons.lua` (`PARA_T10`), `Scripts/ParaSim.lua` (API 0.3.0), `bin/paraspawn.dll`, modèle et textures `PARA_T10` |
| `ParaSim_V1/Scripts/Hooks/ParaSim_hook.lua` | Hook de ParaSim |
| `sources/native/paraspawn.cpp`, `sources/native_woCar/paranative.cpp`, `build.bat` | Sources des DLL |
| `sources/build_native_test_mission.py` | Générateur de la mission de test (`trig` et `trigrules`) |
| `outils/parasim_dev/tests/t01…t11*.lua` | Scripts de test exécutés via dcs-bridge |
| `outils/parasim_dev/native_visual/`, `native_freefall/` | DLL expérimentales (pistes abandonnées) |
| `outils/hooks_dev/ParaSimDev_bridge.lua` | Pont dcs-bridge ↔ mission (mode sanitisé) |
