# Mod parachutiste DCS World : approches possibles

*Rapport du 2026-11-27. Il repose d'abord sur l'analyse des fichiers Lua et SDK de l'installation et des mods locaux. Les points qui demandaient une analyse du moteur sont marqués **[moteur]**.*

## 1. Ce que l'installation révèle déjà

| Élément trouvé | Fichier | Intérêt |
|---|---|---|
| Arme « parachutiste » `CH47_Marines`, classe **`wAmmunitionBallute`**, `VyHold = -10`, `control.delay_par = 2.0`, ×30 par chargement | `Saved Games/.../Mods/aircraft/CH47 Chinook/Weapons/Ch47_Chinook_Weapons.lua:319` | Modèle direct pour l'hypothèse A. C'est la classe des bombes éclairantes : chute libre, ouverture après `delay_par`, puis descente stabilisée à `VyHold`. |
| Largage par `dev:launch_station(3)` toutes les `release_interval2` (stick de paras) | `.../CH47 Chinook/Cockpit/Scripts/Systems/weapon_system.lua:147` | Montre qu'un largage en série vient de l'avion porteur. |
| **Système de parachute physique natif** `declare_drop_system` : éléments `"shute"` définis par `area` (m²) et `dragFactor`, multi-coupoles, fonction `CdAreaForWeightAndDescentRate(masse, Vz)` | `CoreMods/aircraft/AircraftWeaponPack/cargo_drop_system.lua`, `CoreMods/tech/C-130-Assets/Database/db_C130_Cargos.lua:52` | Vraie traînée aérodynamique (vitesse de largage amortie, dérive au vent), introduite pour les largages du C-130J. Bien plus réaliste que `VyHold`. |
| `PARACHUTE_ON_GROUND = 55` (« coupole éteinte ») | `Scripts/Database/wsTypes.lua:176` | Objet « voile au sol » qui existe déjà dans le moteur : utile pour l'atterrissage. |
| Unités sol `Paratrooper AKS-74` et `Paratrooper RPG-16` | `Scripts/Database/db_countries.lua:1349` | Unité de remplacement à l'atterrissage, en attendant votre propre unité sol. |
| SDK EFM (`ED_FM_Template`) : `ed_fm_set_atmosphere` fournit **le vent avec la turbulence**, `ed_fm_add_global_force` | `API/ExternalFMTemplate`, `API/include/FM/wHumanCustomPhysicsAPI.h:77` | Permet un vrai modèle de vol de voile codé en C++. |

**Point clé côté réalisme.** Un para militaire en ouverture automatique sous voile ronde (T-10, EPC) n'est pas piloté : il descend à environ 5 m/s et dérive avec le vent. Une arme de type ballute modélise donc correctement ce cas. Un modèle de vol complet n'est utile que pour une voile pilotable (HALO/HAHO).

## 2. Les approches

### A. Le parachutiste comme arme (`wAmmunitionBallute`, ou drop system)

Le blocage : une arme ne peut naître que d'une station d'emport. Il y a deux contournements.

**A1. Porteur fantôme (fiable, faisable tout de suite)**
1. Créer un petit mod « porteur » : un hélicoptère en IA, sans modèle ou avec un modèle vide, et le pylône `{PARA_XX}` (votre arme, sur la base de `CH47_Marines`).
2. Côté script de mission : `coalition.addGroup` place le porteur **en vol** n'importe où, à l'altitude et au cap voulus. On lui applique les commandes `SetInvisible` et `SetImmortal`, puis une tâche `Bombing` ou `AttackMapObject` avec `expend = All` sur le point visé.
   - La vitesse du porteur donne la **vitesse de largage**. Un hélicoptère en stationnaire donne un largage à vitesse nulle.
3. `S_EVENT_SHOT` renvoie l'objet `Weapon`. On le suit avec `timer.scheduleFunction` et `getPoint` / `isExist`. On détruit le porteur aussitôt (`Unit:destroy()`, sans événement de crash).
4. Quand l'arme disparaît (impact), on fait apparaître au dernier point connu une unité sol (para) et un objet statique « voile au sol ».
- **Pour :** physique et vent gérés par le moteur, compatible multijoueur, même schéma que les mods CH-47 et Hercules.
- **Contre :** l'IA ne largue que si la géométrie d'attaque la satisfait, d'où un délai de quelques secondes et une précision approximative. Il faut le tester. Le porteur est brièvement présent dans le monde.
- **[moteur]** Vérifier comment `wAmmunitionBallute` prend en compte le vent : ce n'est sans doute pas `fm.wind_time`/`wind_sigma`, qui servent à la dispersion. Trouver aussi l'événement émis à l'impact d'une arme sans charge militaire.

**A2. Détourner `trigger.action.illuminationBomb(point, power)`**
C'est la seule API documentée qui crée une arme à parachute **sans porteur**, n'importe où.
- **[moteur]** Retrouver dans le binaire le handler de cette fonction et le type d'arme (`wsType`) qu'il instancie. Vérifier si ce type est codé en dur ou lu depuis la base d'armes, et si un paramètre caché permet d'en passer un autre.
- Si le type est codé en dur, la seule voie est un patch : réservé à l'usage local, cassé à chaque mise à jour et contraire à l'intégrité multijoueur. **Non recommandé pour un mod distribué.**

**A3. Utiliser le `drop_system` du C-130J (le plus réaliste)**
Déclarer un `declare_drop_system` « T-10 » (une coupole, `area` d'environ 67 m², `dragFactor` calé par `CdAreaForWeightAndDescentRate(120, 5.5)`). Y associer un cargo ou une charge « parachutiste ».
- **[moteur]** Comprendre comment un cargo se lie à son `drop_system`, aujourd'hui seulement par le C-130J. Vérifier aussi si un objet statique de catégorie Cargo créé en altitude par `coalition.addStaticObject` déclenche la physique de chute et la coupole. Si c'est le cas, cela donne **un parachutiste sans porteur, avec une vraie traînée**. C'est la piste la plus prometteuse à creuser.

### B. Le parachutiste comme aéronef

**B1. Mod d'aéronef SFM piloté par l'IA**
Un hélicoptère SFM plutôt qu'un avion, parce qu'un avion SFM a une vitesse minimale et décroche. Le principe : vitesse max d'environ 10 m/s, taux de descente imposé, tâche `Land` au point visé, puis remplacement par une unité sol.
- **Pour :** apparition partout par `addGroup`, l'unité est une cible pour la DCA ou l'IA, et elle se dirige vers une zone d'atterrissage (comportement d'une voile pilotable).
- **Contre :** le pilote automatique de l'IA **compense le vent** pour suivre sa route, donc la dérive est irréaliste. Il faut aussi une entrée d'aéronef complète (base de données, signature radar, IA). La logique de crash de l'IA près du sol est à neutraliser par script.

**B2. Aéronef EFM (modèle de vol externe en C++)**
Le SDK fournit le vent et la turbulence ainsi que l'application de forces. On peut y écrire un vrai modèle de voile : portance et traînée de l'aile, freins, virages, flare. C'est **le seul moyen d'avoir un vol sous voile physiquement fidèle et pilotable par un joueur.**
- **Contre :** l'EFM ne vaut que pour l'appareil piloté par un joueur ; l'IA utilise toujours le SFM. Il faut une DLL C++ à maintenir. Le joueur doit occuper un slot pour être parachutiste : c'est une autre fonctionnalité que « faire apparaître des paras n'importe où ».

### C. Pistes écartées
- **Cinématique en Lua pur, avec un objet statique recréé à chaque image :** l'API ne permet pas de déplacer un objet. Le résultat scintille, coûte cher en multijoueur et ne gère pas de collisions. Acceptable au mieux comme effet visuel.
- **Export.lua / hooks GUI :** ces environnements ne peuvent pas créer d'objets dans la simulation, ils ne font que lire ou relayer vers `net.dostring_in`.

### D. Créer l'arme sans porteur par un module natif (nouvelle piste, 2026-11-27)

**Constat.** Les DLL de `bin-mt` exportent leurs symboles C++ avec les noms décorés MSVC. Il y a par exemple 1715 exports dans `Weapons.dll` et 3199 dans `WorldGeneral.dll`. On peut donc appeler les fabriques du moteur par leur nom, sans adresse codée en dur. Les fonctions repérées sont les suivantes (signatures démanglées à la main, sens des paramètres à confirmer **[moteur]**) :

| DLL | Symbole | Signature déduite |
|---|---|---|
| `Weapons.dll` | `?create@wBomb@@SAPEAV1@II…` | `static wBomb* wBomb::create(uint, uint, const osg::Vec3f& vitesse, wsType, const wPosition3<float>& pos, osg::Vec3f&, uint, const ed::vector<float>&, bool)` |
| `WeaponsBase.dll` | `?wCreateAmmunitionByType@@…` | `wAmmunition* wCreateAmmunitionByType(MovingObject* hôte, uint, wsType, bool, Lua::Loader*)` |
| `WeaponsBase.dll` | `?wCreateAmmunitionByDesc@@…` | idem, à partir d'un `wAmmunitionDescriptor*` |
| `Weapons.dll` | `wAmmunitionBallute` (constructeur, `netCreate`, `SetBalluteSuppress`, `BalluteNetMessage`) | la classe de l'arme `CH47_Marines`, synchronisée en réseau |
| `WorldGeneral.dll` | `?Create@woFreeFall@@SAPEAV1@K…` | `woFreeFall* woFreeFall::Create(ulong, const wPosition3<float>&, const wsType&, Graphics::ModelInstance*)` (objet en chute libre posé à une position donnée) |
| `Transport.dll` | `?create@woCharacterHuman@@…`, `?spawnColorFlare@woCar@@…` | personnages animés ; un véhicule terrestre qui tire une fusée, donc une munition émise par un porteur qui n'est pas un aéronef |

`wBomb::create` prend **une vitesse, un type et une position** : c'est exactement « faire apparaître une arme n'importe où, au moment voulu, avec la vitesse de l'avion largueur ».

**Mise en œuvre.** Le moyen d'injecter du code natif est déjà éprouvé par SRS, Tacview, DCS-gRPC et Olympus : un module C Lua (DLL) chargé par `require` dans un environnement non nettoyé, côté **serveur uniquement**.
- Il passe soit par `Saved Games/Scripts/Hooks`, avec appel sur `onSimulationFrame`, soit par un `MissionScripting.lua` désanitisé.
- La DLL résout les symboles par `GetProcAddress(GetModuleHandle("Weapons.dll"), "?create@wBomb@@…")`.
- Elle expose à CTLD une fonction du genre `para.drop(x, y, z, vx, vy, vz, "PARA_T10")`. CTLD déclenche alors le largage exactement quand il le veut, à la position et à la vitesse de l'appareil réel. **Le porteur fantôme disparaît.**
- La réplication vers les clients serait assurée par `netGetCreate`/`netCreate` de la munition, ce qui reste à vérifier **[moteur]**. Rien ne serait alors à installer côté client, en dehors de la définition de l'arme.

**Points à lever (analyse ciblée, désormais bien délimitée).**
1. Le sens des deux `uint` de tête (ID du lanceur, ID réseau ?) et ce qui se passe si le lanceur vaut 0 ou n'existe pas. Les événements `S_EVENT_SHOT` et l'attribution des tirs en dépendent.
2. La structure `wsType`, sur 4 octets niveau 1 à 4, et la résolution des `WSTYPE_PLACEHOLDER` de l'arme au chargement, pour la retrouver par nom.
3. L'ABI : le compilateur MSVC, `ed::vector` / `allocator128` et l'agencement de `wPosition3<float>`. Il faut appeler depuis le thread de simulation.
4. `wBomb::create` instancie-t-il bien la classe `wAmmunitionBallute` du descripteur, ou faut-il passer par `wCreateAmmunitionByDesc` ?
- **Risques :** une mise à jour qui change la signature fait disparaître le symbole. L'échec est alors propre (`GetProcAddress` renvoie NULL) plutôt qu'un crash silencieux. Le contrat de licence d'ED encadre l'ingénierie inverse : c'est à vérifier pour une diffusion publique.

## 2bis. Tests dynamiques (dcs-bridge, au-dessus de Batumi)

**T01 — `trigger.action.illuminationBomb` à 1 000 m sol, vent de 5 à 12 m/s d'est** (`tests/t01_illum_track.lua`)

| Constat | Mesure | Conséquence pour le mod |
|---|---|---|
| Type instancié | `LUU_2B` (catégorie 3, bombe), imposé | A2 abandonnée : impossible de faire apparaître notre arme par cette API |
| Vitesse initiale | ≈ 0 (aucune vitesse de porteur) | La vitesse de largage exige la voie native (`setVelocity`) |
| Ouverture | ≈ 4 s, environ 50 m de chute | — |
| Descente sous voile | 2,6 m/s constante, alors que `VyHold = −10` est déclaré | La vitesse réelle ne vient pas de `VyHold` : à calibrer (cible T-10 ≈ 5 m/s) |
| Dérive | Égale au vent local à 0,1 m/s près, et suit le profil vertical | Réaliste pour une voile ronde non pilotée |
| Fin de combustion (≈ 242 s = `start_time` + `duration`) | **Largage de la voile, puis chute à 75 m/s** | Le bloc `light` fixe la durée de vie de la voile : il faut `start_time` très grand (le mod CH-47 met 3600) |
| Impact | L'objet disparaît, sans événement dédié | Le mod doit détecter la disparition pour remplacer l'objet par l'unité au sol |

**T02 — CH47_Marines par porteur IA** : arrêté avant tout largage, à la demande de l'auteur (pas de porteur). Ce qu'on a quand même relevé : `S_EVENT_WEAPON_ADD` (wname `CH47_MARINES`) est émis à l'apparition du porteur chargé.

## 2ter. Création d'arme sans porteur : ce que montre l'analyse du moteur (DLL à jour, `bin\`)

- **`IwWeapon* spawnWeaponByUniqueResourceName(const ed::string& nom, const WeaponSpawnData& d)`** (`Weapons.dll`, exporté). C'est le point d'entrée « faire apparaître une arme par son nom » du moteur, **importé par `DCS.exe`**.
  - Il traite les armes du nouveau système (descripteur → `wCreateAmmunitionByDesc`), les anciennes bombes `wsType` (`wBomb::netCreate`) et les obus.
  - Il inscrit l'arme dans `globalScoreList`, ce qui la rend vraisemblablement visible des events et des statistiques.
  - `WeaponSpawnData` contient un pointeur de lanceur facultatif (+0x08), la vitesse en double (+0x28/+0x30/+0x38, dont il déduit le cap et l'assiette) et la position en double (+0x88/+0x90/+0x98).
  - Structure exacte à finir de relever **[moteur]**.
- **Chaîne interne** : `wGetAmmunitionDescriptorByName` (lève une exception C++ si le nom est inconnu) → `createServer(lanceur, loader)` → `create_()` (WorldManager) + `initServer` → `initCommon_`.
  - `initCommon_` contient explicitement **`if (lanceur != NULL) setLauncher(...)`** : une munition sans lanceur est prévue par le moteur.
  - `initCommon_` place aussi elle-même l'activité de simulation au calendrier.
- **`setVelocity`** ne teste pas la présence du port « vitesse » du schéma de simulation : un schéma sans ce port ferait planter le jeu. À vérifier pour le schéma `bomb-light` **[moteur]**.
- **Aucune API Lua de mission ne crée d'arme**. Inventaire complet fait par le pont : `trigger.action`, `world`, `coalition`, etc.
- **Fonctions « descent » (troupes aéroportées) non documentées** présentes dans l'API Lua de mission : `coalition.getAllDescents`, `checkDescent`, `getDescentsOnBoard`, `Unit:getDescentCapacity`, `getDescentOnBoard`, `markDisembarkingTask`, `LoadOnBoard`, `UnloadCargo`, `openRamp`, `Group:embarking`.
  - Il existe aussi une **tâche IA native `ParatroopersDrop`** (paramètres `groupsOnBoard`, `attackType = "Carpet"`, `carpetLength`, `altitude`, `x`/`y`), utilisée par le générateur de missions (`Scripts/GeneratedTasks/modules/one_plane_airborn_*.lua`) et par l'éditeur (`me_action_param_panels.lua:3094`).
  - Cette tâche exige un porteur, mais elle révèle comment le moteur représente un parachutiste natif : piste à explorer.

## 2ter-bis. T03 — Arme créée SANS PORTEUR par module natif (validé)

Module `paraspawn.dll` (C++/MSVC, `parasim_dev/native/`), chargé dans la mission par `require` (machine de test désanitisée).
- Il appelle `spawnWeaponByUniqueResourceName` avec un `WeaponSpawnData` construit à la main.
- Les appels au moteur sont protégés par SEH : les exceptions C++ d'ED sont interceptées, sans plantage.

| Point vérifié | Résultat |
|---|---|
| Nom attendu par la base | **`weapons.bombs.<nom>`**, sensible à la casse (`weapons.bombs.CH47_Marines`). Un nom court lève une exception C++ |
| Création sans porteur | **OK**. L'ID natif renvoyé (`16777984`) est égal à l'`id_` de l'objet Lua |
| Vitesse de largage | **Appliquée** : v initiale (0, −1,2, −40,0) pour une demande de 40 m/s vers l'ouest |
| Events | **`S_EVENT_SHOT` émis** à t = 0, avec l'arme et **sans initiateur** (nil) ; **aucun event à l'impact** |
| Suivi | L'arme est vue à la fois par l'event et par `world.searchObjects` |
| Descente (1 000 m sol, Batumi) | Sol atteint en **60,6 s**, soit **16 à 18 m/s** de descente, au lieu des ~5 m/s d'une T-10. Paramètres du mod CH-47 non réalistes |
| Horizontal | Les 40 m/s initiaux tombent à ~17 m/s en 10 s, puis l'objet garde **~6,5 m/s de plus que le vent** (et 1,6 m/s en x, où le vent est nul) : il ne fait pas que dériver, il plane légèrement. Dérive totale : 1 068 m |

**Conséquences** :
- La création sans porteur est validée, avec vitesse de largage maîtrisée et event `SHOT` : on peut déclencher exactement au moment voulu depuis CTLD.
- Il reste à créer notre propre arme (`PARA_T10`) avec des paramètres calibrés (masse, `Cx`, `fm`, bloc `light` neutralisé) pour une descente d'environ 5 m/s.
- La fin de descente doit être détectée par la disparition de l'objet, puisque aucun event n'est émis à l'impact.

## 2ter-ter. T04/T05 — Mod ParaSim (hook + DLL + API) et stick de 10 parachutistes

**Chaîne du mod validée** (`Mods/tech/ParaSim` + `Scripts/Hooks/ParaSim_hook.lua`) : hook chargé, DLL chargée, API `ParaSim` injectée dans la mission, `weapons.bombs.PARA_T10` reconnu, modèle V1 affiché en jeu.

Deux corrections apportées pendant les tests :
- **Les hooks tournent dans leur propre état Lua.** Il est distinct de l'état « gui » joignable par `net.dostring_in` : le hook doit donc charger la DLL **dans l'état gui** (`net.dostring_in('gui', "require 'paraspawn'")`).
- **Juste après la création, l'objet n'est pas toujours indexé par `world.searchObjects`.** L'API recherche donc l'objet pendant 3 s avant de conclure.

**T05 — stick de 10 `PARA_T10`, un toutes les 3 s**, dans l'axe de la piste 31 de Batumi (cap 305,6°), avion simulé à 67 m/s (130 kt) à 400 m sol, vent d'environ 5 à 10 m/s vers l'ouest :

| Mesure | Valeur |
|---|---|
| Temps de descente (400 m) | 25 à 26 s (un cas à 20,5 s), soit ~15,5 m/s : toujours trop rapide |
| Projection vers l'avant | Atterrissage 350 à 600 m devant le point de largage (vitesse de l'avion + composante du vent dans l'axe) |
| Décalage latéral | 50 à 190 m à gauche de l'axe (composante traversière du vent) ; un cas à +58 m |
| Régularité du stick | **Ordre non conservé** (le n° 2 atterrit derrière le n° 1) ; dispersion d'environ ±150 m dans l'axe |
| Longueur au sol | ~2 000 m pour 1 808 m de points de largage |

**Interprétation** : la dispersion individuelle vient très probablement de `fm.wind_sigma = 50` (rafales aléatoires) et des variations de descente. Pour un stick réaliste, avec un espacement conservé, il faudra réduire `wind_sigma` au moment de la calibration.

## 2ter-quater. T06 — Calibration 5 m/s et coalition (DCS **sanitisé**)

**Modèle physique retenu** : classe `wAmmunition_viHeavyObject`, schéma `bomb-light-2`, avec paramètres de voile `chute_*` (le même que la LUU-2B).
- Loi de traînée : ½ρV² · `chute_Cx` · π`chute_diam`²/4. Vérifiée sur la LUU-2B : 2,60 m/s calculés, 2,6 m/s mesurés.
- `PARA_T10` : 130 kg, diamètre 7,5 m, `chute_Cx` 1,89, `chute_open_time` 4 s, `chute_cut_time` 3 600 s, `wind_sigma` 0.

| | 800-600 m | 500-300 m | 200-50 m | Niveau de la mer | Ouverture |
|---|---|---|---|---|---|
| PARA_T10 (×3) | 5,22 m/s (loi 5,21) | 5,15 (5,13) | 5,08 (5,07) | **4,99 m/s** (cible 5) | stabilisé à 4,2 s, après 82 m (chute libre max 36 m/s) |
| Contrôle Cx/2 | 7,40 (7,39) | 7,30 (7,28) | 7,20 (7,19) | 7,08 (attendu 7,07) | 4,7 s, après 89 m |

- Écart mesure/loi inférieur à 0,03 m/s ; les trois `PARA_T10` sont identiques (plus de dispersion aléatoire).
- **Coalition** : demandée 2/1/0, lue 2/1/0 par `Weapon:getCoalition()`. La valeur interne `wcCoalitionName` = `coalition.side`. Sans coalition demandée, la valeur est **0 (neutre)**.
- **Pays** : `getCountry()` renvoie **99** dans tous les cas : le pays n'est pas fixé par `setCoalition`. Point à traiter si le script appelant en a besoin.
- **Environnement** : test réalisé avec `MissionScripting.lua` d'origine (sanitisé). Hook, DLL et API fonctionnent sans aucune désanitisation.
- Variante de contrôle retirée du mod après le test.
- **Pont de dev** : `a_do_script` ne renvoie pas la valeur du code exécuté, contrairement à la documentation d'ED ; le pont de dev passe donc le résultat par l'état gui.

## 2ter-quinquies. T07 — Code pays au lieu de la coalition (API 0.3.0, DCS sanitisé)

- **Champ moteur** : `wAmmunition::setCoalition` range la valeur **brute** ; `Weapon:getCoalition()` la relit telle quelle (essai avec 18 : relu 18).
  - Pour une arme tirée normalement, `setLauncher` recopie dans ce champ la valeur du lanceur (`setCoalition(lanceur->Coalition())`), puis son état et son ID.
- **`Weapon:getCountry()`** vaut **99** pour une arme sans porteur, quelle que soit la valeur passée : le pays ne peut pas être fixé par ce champ. Il faudrait poursuivre l'ingénierie inverse sur `DCS.exe`, qui est protégé.
  - La tentative de référence (obus de mortier tirés normalement) n'a pas abouti : les mortiers créés par script n'ont pas tiré.
- **Choix retenu** :
  - `ParaSim.drop(..., { country = country.id.X })` ;
  - l'API conserve le pays et le rend dans `onLanded` (`info.country`) ; la conversion pays -> coalition revient au script appelant ;
  - en interne, l'API écrit dans le champ moteur la coalition du pays dans la mission (`coalition.getCountryCoalition`), pour que l'objet en vol reste cohérent.

| Pays demandé | `getCoalition` en vol | `getCountry` en vol | `info.country` |
|---|---|---|---|
| 18 | 1 | 99 | 18 |
| 80 | 2 | 99 | 80 |
| 2 | 2 | 99 | 2 |
| aucun | 0 | 99 | nil |
| 250 (inexistant) | refusé : « code pays inconnu » | | |

- `coalition.getCountryCoalition` ne signale pas un code inconnu : l'API contrôle donc le code dans `country.id`.

## 2ter-sexies. Multijoueur : le client doit-il avoir le mod ?

**Analyse du code réseau** (`WeaponsBase.dll`) :
- **Côté serveur** : les données de création envoyées aux clients (`wAmmunition::getBaseAmmunitionHotJoinData`) contiennent :
  - l'ID de l'objet et l'ID du lanceur ;
  - **le type numérique `wsType`** (octets +8, +9, +10) ;
  - la coalition et l'état.

  **Le nom de l'arme n'est pas transmis.**
- **Côté client** : `wAmmunition::netCreate` (de même pour `wAmmunitionBallute::netCreate`) appelle `wCreateAmmunitionByType(lanceur, id, wsType, …)`. Cette fonction cherche le descripteur **dans la base d'armes locale du client**, et renvoie NULL s'il est absent : rien n'est alors créé chez le client.

**Conséquences (à confirmer par un test client/serveur)** :

| Partie du mod | Serveur | Client |
|---|---|---|
| `Mods\tech\ParaSim\Database` (définition de `PARA_T10`) | requis | **requis** : sans elle, le parachutiste n'existe pas chez le client |
| `Shapes` / `Textures` (modèle 3D) | requis | **requis** pour voir le modèle |
| `Scripts\Hooks\ParaSim_hook.lua` + `bin\paraspawn.dll` | requis (création des parachutistes) | inutiles (sans effet s'ils sont présents) |

- **Risque de numérotation** : le dernier niveau du `wsType` (`WSTYPE_PLACEHOLDER`) est attribué dynamiquement au chargement des mods. Exemple dans l'état gui : `ModsWeaponNames` → `4.5.49.547 ParaSim - parachutiste T-10`. Si le client n'a pas exactement les mêmes mods que le serveur, chargés dans le même ordre, le numéro peut différer : le client afficherait alors **une autre arme**, ou rien.
- **Pas de contournement simple** par une arme d'origine : DCS contient des modèles de pilote sous parachute (`pilot_f15_parachute.edm`, `parash.edm`, `parachute_animation.edm`), mais la *définition* d'arme doit de toute façon exister chez le client.
- **Test à réaliser** : le serveur dédié DCS (non installé sur la machine de test) avec le mod complet, et un client avec puis sans `Mods\tech\ParaSim`, en observant ce que voit le client.

## 2ter-sexies-bis. Pilotes éjectés et parachutage NATIF d'infanterie (mod ParaSimNative)

**Pilote éjecté** : c'est un objet aérien en chute libre, pas une unité. Son type est fixe dans `Scripts/Database/wsTypes.lua` : `wsType_Air`/`wsType_Free_Fall`, avec au 4e niveau `PILOT_PARASHUT` (11) ou `PILOT_PARASHUT_US` (19). Dans la même famille : `PILOT_K36` (10), `PILOT_DEAD` (54) et `PARACHUTE_ON_GROUND` (55). Chaque avion déclare ses modèles (`drop_parachute_name = "pilot_f15_parachute"`, `ejection_seat_name`, `pilot_name`). Ces numéros sont codés en dur, donc connus de tous les clients.

**Parachutage natif d'une unité au sol** (`Transport.dll`) :
- `woCar::procStartParachuting()` appelle **`woCar::initAirDropCar(0 /*id porteur*/, position, vitesse)`** (publique, exportée).
- `woCar::procCompliteParachuting()` replace l'unité au sol et relance son déplacement : **le parachutiste redevient l'unité, sans remplacement**.
- Condition : le descripteur du type d'unité doit avoir un indicateur non nul (`desc+0x68`) ; sinon l'unité est simplement posée au sol.
- `wPosition3<float>` : 4 lignes de 16 octets, position en +0x30 ; la vitesse est un `Vec3f`.
- Recherche de l'objet moteur par ID : `RegisterManager::instance` (`edObjects.dll`) → vfunc +0x10(id) → vfunc +0x38. Vérification : vtable égale à `??_7woCar@@6BviObject@@@` (contrôlé : identique).
- Le générateur de missions de DCS (tâche IA `ParatroopersDrop`) utilise « Soldier M4 » et « Infantry AK ».

**T09 — mod indépendant `ParaSimNative`** (`Mods/tech/ParaSimNative` + `Scripts/Hooks/ParaSimNative_hook.lua`, DLL `paranative.dll`, **aucune arme, aucun modèle**).
- Largage à 1 000 m au-dessus de Batumi, vitesse nulle, DCS sanitisé.
- « Soldier M4 » (pays USA) et « Infantry AK » (pays Russie).

| Mesure | Résultat |
|---|---|
| Déclenchement | `initAirDropCar` accepté pour les deux types (infanterie d'origine largable) |
| Ouverture | immédiate : 2,9 m/s dès 0,3 s, pas de phase de chute libre |
| Descente | **4,40 m/s en haut, 4,21 m/s près du sol** (voile native) |
| Dérive | vitesse horizontale égale au vent (jusqu'à 10,7 m/s), 2 145 m vers l'ouest |
| Atterrissage | 222,5 s ; l'unité existe, vie 1/1, `inAir=false`, contrôleur IA présent |
| Pays / coalition | **pays et coalition corrects** (USA 2/bleu, Russie 0/rouge), contrairement à l'arme sans porteur |
| Visuel en descente | **modèle générique de type « pilote »**, identique pour les deux types (constat de l'auteur) |
| Particularité | `Unit:inAir()` renvoie `false` pendant toute la descente : ne pas s'en servir pour détecter l'atterrissage |

**Portabilité** : l'infanterie d'origine a des types fixes, connus de tous les clients ; seul le serveur aurait besoin de ParaSimNative (hook + DLL). Deux points restent à confirmer :
- l'affichage de la descente chez un client (test client/serveur) ;
- l'origine du modèle de descente (fixe ou propre au type d'unité).

**Garantir le même `wsType` pour l'arme `PARA_T10` (mod ParaSim)** : remplacer `WSTYPE_PLACEHOLDER` par un numéro fixe, comme ED le fait pour ses armes (`LUU_2B`), par exemple une valeur haute du champ 16 bits. Le type devient alors identique sur toutes les machines qui ont le mod, quels que soient leurs autres mods. L'installation reste obligatoire chez tous les clients, et le risque de collision avec un autre mod est faible sans être nul.

### Origine du modèle « pilote » pendant le parachutage natif

**Qu'est-ce qui rend une unité largable ?** `Vehicle_Descriptor::read` (`Transport.dll`) lit le champ Lua **`visual.parachute`** de la définition d'unité et le range en `desc+0x68`, l'indicateur testé par `initAirDropCar`. Huit types d'infanterie d'origine l'ont (base `db.Units.Cars` de l'état gui) :

| Unité | `visual.parachute` |
|---|---|
| Soldier M4, JTAC, Paratrooper RPG-16 | 19 (`PILOT_PARASHUT_US`) |
| Infantry AK-74 Rus ver1/2/3, Paratrooper AKS-74 | 11 (`PILOT_PARASHUT`) |
| M1 Garand (WWII) | 261 |

**Choix du modèle, codé en dur** dans `Transport.dll` :
La fonction choisit `pilot_f15_parachute` quand la valeur parachute de l'unité vaut 19 (pilote US), et `pilot_su27_parachute` dans tous les autres cas.
Le moteur réutilise donc les **modèles de pilote éjecté** : F-15 pour la valeur 19, Su-27 pour toutes les autres.

**Seconde branche, inutilisée** : pour les personnages squelettiques (`woCharacterHuman::initAirDrop`, classe `waParachute`), `Skeleton_Human_Descriptor::read` lit `shape_pilot_parachute`, `shape_parachute` et `shape_parachute_rigging`. Aucune unité de la base actuelle ne renseigne ces champs : la catégorie `Personnel` ne contient que le personnel de porte-avions.

**Pistes pour un vrai fantassin sous voile** :

| Piste | Principe | Installation côté clients | Inconvénient |
|---|---|---|---|
| A | Accepter le modèle « pilote » | aucune | rendu « pilote » |
| B | Mod visuel remplaçant `pilot_f15_parachute.edm` / `pilot_su27_parachute.edm` par nom de fichier | facultative (sans le mod, le client voit le pilote, sans désynchronisation) | change aussi les pilotes éjectés des avions qui utilisent ces modèles ; serveurs « modèles purs » |
| C | Module natif côté client qui remplace en mémoire les deux noms codés en dur par un modèle dédié (≤ 20 caractères) | facultative (hook + DLL) | n'affecte que le parachutage d'infanterie ; le modèle doit respecter les arguments d'animation du modèle pilote |
| D | Type d'unité « parachutiste » en mod, avec modèles squelettiques propres | obligatoire | retombe sur le problème de `wsType` ; branche moteur jamais utilisée par ED, risquée |

Les pistes B et C ont une propriété intéressante : la logique (largage, descente, unité au sol) ne demande rien aux clients ; seul l'**aspect** pendant la descente dépend d'un complément visuel facultatif, et un client qui ne l'a pas voit simplement le modèle « pilote ».

**T10 — piste C testée (remplacement en mémoire des deux noms) : ÉCHEC pour la descente.**
- Module `paravisual.dll` (`Mods/tech/ParaSimNative/bin`) : remplacement réussi des chaînes `pilot_f15_parachute` / `pilot_su27_parachute` par `PARA_T10`.
- L'auteur constate que le modèle « pilote » s'affiche toujours en descente. Les noms d'origine ont été restaurés pendant le vol.

**Vraie source du modèle en vol** (initialisation de l'objet de largage) :
La fonction lit la valeur `parachute` du type d'unité (19 par défaut si elle est nulle), demande au gestionnaire d'objets-types l'objet de catégorie 10 qui porte cet index, puis applique son modèle à l'unité elle-même pendant la descente.
- **Le visuel en descente dépend uniquement de la valeur `visual.parachute`**, via un objet-type (catégorie 10).
- Les deux chaînes codées en dur ne servent qu'à cette autre fonction (3 appelants) : très probablement la voile laissée au sol à l'atterrissage.

Types largables (noms exacts) : `Paratrooper RPG-16` (19), `Paratrooper AKS-74` (11), `Infantry AK`, `Infantry AK ver2`, `Infantry AK ver3` (11), `Soldier M4` (19), `JTAC` (19), **`soldier_wwii_us` (261)**.

Test `soldier_wwii_us` : l'objet-type 261 est **un pilote WWII** (gilet de sauvetage, casque en cuir), constaté par l'auteur.

**Conclusion** : les trois objets-types utilisés (11, 19, 261) sont tous des **pilotes éjectés**. DCS n'a pas de modèle d'origine de fantassin sous voile. Un visuel « infanterie » exige donc un modèle personnalisé, présent chez chaque client qui doit le voir : une installation visuelle facultative, qui ne change rien à la logique de jeu.

**Pistes visuelles révisées** :
- **C'** : modifier en mémoire, côté client, le modèle de l'objet-type (10, 19) / (10, 11). Effet de bord possible sur d'autres usages de ce type, à vérifier.
- **C''** : modifier en mémoire, côté client, la valeur `parachute` du descripteur d'un type d'infanterie (`desc+0x68`) vers un objet-type existant dont le modèle convient (par exemple 261, s'il s'avère être un vrai parachutiste).

### T11 — « Éjection simulée » par `woFreeFall::Create` : ABANDONNÉE

`WorldGeneral.dll` est **protégée sur disque** (code chiffré, « bad instruction data ») ; analyse faite pendant l'exécution de DCS.
- **`woFreeFall::Create(idParent, wPosition3<float>, wsType, ModelInstance*)`** : création via `WorldManager`, puis `SetShape`, puis `setFreeFall(idParent, pos)`. `idParent` ne sert qu'à hériter de la vitesse d'un objet existant.
- **`SetShape` avec un modèle NULL** : catégorie déduite du niveau 2 du `wsType` (3 → 10 pour les pilotes éjectés, 5 → 2 pour les bombes), puis recherche du modèle par (catégorie, niveau 4).
- **Physique (`Init`)** : chute **balistique** (−9,8 m/s², traînée simple), sans comportement parachute pour un type non pilote.

Test au-dessus de Batumi (module `parafreefall.dll`) à 600 m puis 1 500 m, avec un **témoin pilote** (`1.3.0.19`) et `PARA_T10` (`4.5.49.547`) :
- création sans erreur ;
- **aucun des deux objets n'est visible en jeu**, témoin compris (constat de l'auteur) ;
- objets invisibles pour `world.searchObjects` (aucune catégorie Lua), aucun event.

**Conclusion** : appeler `Create` seul ne suffit pas à obtenir un objet affiché (enregistrement visuel manquant, ou objet détruit aussitôt). Même rendu visible, l'objet resterait **invisible pour les scripts**, **balistique** (pas de voile), **probablement local** à la machine (pas de réplication réseau), et deviendrait un pilote au sol, pas un fantassin. Piste arrêtée au profit de ParaSimNative.

### T12 — Mod minimal ParaSimNative V1 + mission de test (validé en solo, DCS sanitisé)

Dossier `ParaSim_V01/ParaSimNative_V1` (installé à l'identique dans Saved Games) :
- `Mods/tech/ParaSimNative` : `entry.lua`, `bin/paranative.dll`, `Scripts/ParaSimNative.lua` ;
- `Scripts/Hooks/ParaSimNative_hook.lua` ;
- `Missions/ParaSimNative_Test.miz` ;
- `README.md`.

Mission `ParaSimNative_Test.miz` : 3 déclencheurs « une fois » (bleu à 10 s, rouge à 20 s, neutre à 30 s), un menu F10 « ParaSimNative », et deux TF-51D d'observation (Player et Client). Le menu de communication n'existe que pour un joueur aux commandes d'un appareil.

| Vérification | Résultat |
|---|---|
| Chargement après redémarrage | hook, DLL et API injectés automatiquement |
| Déclencheurs | 3 largages : Soldier M4 USA (bleu), Infantry AK Russie (rouge), Soldier M4 pays 69 (neutre) |
| Atterrissage | 177 s pour 800 m (≈ 4,5 m/s) ; `onLanded` appelé pour les 3 |
| Menu F10 | « Relancer les 3 parachutages » et les largages par coalition fonctionnent (6 largages supplémentaires) |

`net.load_mission` (API hook) ne fait rien en solo : réservé au serveur multijoueur, comme l'indique la documentation d'ED.

**Reste à faire** : le test multijoueur (serveur avec le mod, client sans mod) pour vérifier l'affichage de la voile et de la descente chez le client.

## 2ter-septies. Détecter les mods actifs depuis une mission (piste pour CTLD)

**Constat (testé en mission sanitisée)** : l'état Lua « gui » garde en mémoire la liste complète des plugins chargés, et une mission peut la lire par `net.dostring_in('gui', …)`, **en Lua pur, sans installation**.

| Table (état gui) | Contenu |
|---|---|
| `pluginsById[id]` | `id`, `version`, `type` (`aircraft`, `tech`…), `state` (`installed`, ou `sale` = module non acheté), `is_core`, `dirName`, `displayName`, `developerName`, `applied` |
| `pluginsEnabled[id]` | mod activé |
| `resource_by_unique_name` | toutes les armes par nom moteur (ex. `weapons.bombs.PARA_T10`) |
| `aircraftsFlyableByPluginId` | appareils pilotables par mod |
| `ModsWeaponNames` | armes des mods avec leur `wsType` |

- Relevé sur la machine de test : 141 plugins, dont 26 dans `Saved Games` (mods communautaires, repérables par `dirName`) et 115 dans l'installation DCS.
- Exemples : `ParaSim` (`type=tech`), `Ch47_Chinook` (`type=aircraft`, `version=DCS 2.7`), `F-16C bl.50` (`state=sale`).

**Limites** :
- La liste est celle de la **machine qui exécute la mission** (le serveur en multijoueur) ; les mods des clients restent invisibles.
- La méthode repose sur `net.dostring_in` (« obsolète » selon ED) et sur des tables internes non documentées : il faut `pcall` et un repli sur « liste inconnue ».
- Contrairement à l'API ParaSim injectée par le hook, cette liste est disponible **dès le début de la mission**.

**Point d'intégration CTLD** (à faire passer par le workflow grill/PRD/issue) :
- dépendance facultative à ParaSim, vérifiée au moment du largage, jamais à l'initialisation : le hook injecte l'API environ 2 s après le déclencheur de démarrage ;
- adaptateur unique `ctld.paradrop`, avec repli sur le comportement actuel ;
- contrat de version `ParaSim.apiLevel`.

## 2quater. Architecture compatible avec un DCS non désanitisé

- Le module natif **ne doit pas** être chargé par `require` depuis la mission : la sanitisation supprime `require`, `package` et `loadlib` de l'environnement de mission.
- Il est chargé par un **hook** (`Saved Games\...\Scripts\Hooks\`), qui s'exécute dans l'environnement « gui ». Là, `require` est toujours disponible, comme pour SRS ou Tacview.
- La mission appelle le module par **`net.dostring_in('gui', "...")`**.
  - Testé le 2026-11-27 par le pont : l'appel fonctionne depuis la mission vers `gui`, `mission`, `export`, `server` et `config`, et renvoie le résultat. Aucun `autoexec.cfg` n'est nécessaire.
  - La sanitisation ne touche pas la table `net`.
- **Reste à confirmer** :
  - un test réel avec le `MissionScripting.lua` d'origine ;
  - le comportement en multijoueur, où seul le serveur devrait avoir besoin du hook et de la DLL.
- **Risque** : la documentation d'ED qualifie `net.dostring_in` d'obsolète et de dangereux, et une mise à jour pourrait le restreindre.

## 3. Recommandation

| Besoin | Approche |
|---|---|
| Largage déclenché par CTLD au moment et au point exacts | **D** : module natif côté serveur appelant `wBomb::create` (piste prioritaire) |
| Paras IA largués n'importe où, **sans code natif** | **A1** : porteur fantôme et arme ballute. Déclenchement imprécis, constaté par l'auteur du mod |
| Même besoin avec une physique de traînée réaliste et sans porteur | **A3**, sous réserve de l'analyse de la liaison cargo/`drop_system` |
| Saut piloté par un joueur (HALO/HAHO) | **B2** (EFM) |
| Voile qui rejoint une zone d'atterrissage, sans exigence de réalisme | B1 |

**Plan d'analyse prioritaire**
1. Le handler de `illuminationBomb` dans le moteur de scripting : type d'arme et paramètres (A2).
2. Le chargement de `declare_drop_system` et son instanciation par un cargo ou un objet statique (A3).
3. La boucle de mise à jour de `wAmmunitionBallute` : prise en compte du vent, de `VyHold`, de `delay_par`, et l'événement émis à l'impact (A1).
4. Le traitement d'une arme `wsType_Bomb_Lighter` sans charge militaire à l'impact (événement émis ou non, bug d'objet fantôme).
