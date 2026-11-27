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
