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
| ParaSimNative en multijoueur : est-ce qu'un client **sans** le mod voit la descente et le soldat ? | ❓ **à tester par l'utilisateur** |
| Visuel en descente de ParaSimNative | ❌ modèle « pilote éjecté » codé en dur dans le moteur ; pas de solution trouvée |
| Liste des mods actifs depuis une mission (`net.dostring_in('gui', ...)` : `pluginsById`, `pluginsEnabled`…) | ✅ faisable (voir le rapport) |

## 4. Prochaines étapes possibles

1. **Test multijoueur de ParaSimNative** (voir `ParaSimNative_V1/README.md`) : héberger `ParaSimNative_Test.miz` sur une machine avec le mod, puis connecter un client sans le mod.
2. Selon le résultat, **choisir le mod retenu** (ParaSim ou ParaSimNative).
3. ParaSimNative : stick de plusieurs parachutistes, vitesse de l'appareil virtuel, choix du type d'infanterie selon le pays.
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
