# ParaSimNative V2 — parachutage natif d'infanterie DCS depuis un appareil

ParaSimNative largue des **groupes de vraies unités d'infanterie DCS depuis un appareil** (IA ou joueur), en utilisant uniquement le mécanisme de parachutage du moteur de DCS (`woCar::initAirDropCar`, fonction exportée de `Transport.dll`) :
- la voile s'ouvre aussitôt, la descente se fait à environ 4,3 m/s avec dérive au vent ;
- pendant la descente, DCS affiche son **modèle d'origine du pilote F-15 sous voile** (voile blanche et orange) ;
- une fois au sol, chaque parachutiste **est** une unité d'infanterie normale, avec son pays et sa coalition. La suite au sol est gérée par le script appelant.

Pas d'APIX, pas de MIST, aucun modèle 3D ni définition d'unité ajoutés. `MissionScripting.lua` peut rester « sanitisé ».

## Le visuel « pilote F-15 », identique chez tous les joueurs

Le modèle de descente dépend du type d'infanterie (valeur d'origine `visual.parachute`). Les types suivants ont d'origine le modèle du **pilote F-15** :

| Type | Utilisé par défaut pour |
|---|---|
| `Soldier M4` | coalitions bleue et neutre |
| `Paratrooper RPG-16` | coalition rouge |
| `JTAC` | — |

Comme c'est le choix d'origine du moteur, **chaque client voit le même modèle sans rien installer** (vérifié en multijoueur avec la V1). Les autres types largables (`Infantry AK`, `Paratrooper AKS-74`…) restent possibles, mais descendent sous le modèle du pilote Su-27.

## Installation (sur la machine qui exécute la mission)

Copiez **le contenu** de ce dossier dans `Saved Games\DCS.openbeta\` (ou `Saved Games\DCS\`), en fusionnant :
```
Mods\tech\ParaSimNative\                 le mod (API Lua + bin\paranative.dll)
Scripts\Hooks\ParaSimNative_hook.lua     le hook qui le charge
Missions\ParaSimNative_Test.miz          mission de démonstration (facultative)
```
Redémarrez DCS. En multijoueur, installez-le sur le **serveur** seulement. Après le chargement d'une mission, `Logs\dcs.log` doit contenir :
```
ParaSimNative (Main): module natif (état gui) : true OK paranative 0.1 ...
SCRIPTING (Main): [ParaSimNative] API de mission chargée, version 0.2.0
```

## Utilisation dans un script

```lua
if ParaSimNative and ParaSimNative.dropGroup then        -- vérifier au moment du largage
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {   -- nom de l'unité appareil (IA ou joueur)
      count = 10,                                           -- ou : units = { 'Soldier M4', 'JTAC', ... }
      -- unitType = 'Soldier M4',                           -- défaut : type « F-15 » selon la coalition
      -- countryId = country.id.USA,                        -- défaut : pays de l'appareil
  }, {
      onLanded      = function(info) end,   -- chaque parachutiste posé : unitName, groupName, point, time, country, index
      onGroupLanded = function(list) end,   -- tout le groupe est au sol : liste des info
  })
  -- drop:cancel()  annule les sorties pas encore faites ; drop:destroy() supprime aussi les parachutistes largués
end
```

À **chaque sortie**, la position, l'altitude et la vitesse sont relues sur l'appareil, puis reçoivent des écarts aléatoires pour que les voiles ne soient pas alignées (`ParaSimNative.GROUP_DEFAULTS`, modifiables à l'appel) :

| Réglage | Défaut |
|---|---|
| Intervalle entre deux sorties | 0,55 à 1,0 s, tiré à chaque sortie |
| Portes | 2, en alternance gauche / droite |
| Écart à l'axe de l'appareil | 3 à 8 m, impulsion de 1 à 2 m/s vers l'extérieur |
| Altitude de sortie | 0 à 15 m **sous** l'appareil |
| Vitesse dans l'axe | celle de l'appareil ± 5 m/s |
| Orientation de la vitesse de sortie | cap de l'appareil ± 6° |
| Vitesse verticale | celle de l'appareil, 0 à -3 m/s en plus |

Si l'appareil disparaît pendant le largage, les sorties restantes sont annulées. `ParaSimNative.drop(type, pays, point, vitesse, opts)` reste disponible pour un parachutiste seul.

**Types que le moteur ne sait pas parachuter** (`Soldier M249`, `2B11 mortar`…) : ils descendent sous un **porteur de voile** (`GROUP_DEFAULTS.carrierType`, `Soldier M4`, donc sous le modèle du pilote F-15). `onGroupLanded(landed, n)` renvoie, pour chaque unité n° i de la liste, son point d'atterrissage et son type d'origine (`landed[i].point`, `landed[i].unitType`) : le script appelant recrée alors les vraies unités.

**Limite** : la vitesse de descente sous voile (environ 4,3 m/s) est fixée par le moteur et identique pour tous ; aucune fonction exportée de DCS ne permet de la faire varier.

## Exemple complet : embarquement, largage, recomposition (`Examples/ParaSimNative_example_group.lua` dans le paquet)

Exemple de **script appelant**, à la manière de CTLD (qui a déjà son propre manifeste) :
1. `ParaSimExemple.embark('C-130 #1', 'Groupe_Para_1')` : le groupe au sol est mémorisé dans le manifeste de l'appareil, puis retiré du sol. Un appareil peut transporter plusieurs groupes.
2. `ParaSimExemple.dropFromManifest('C-130 #1', 'Groupe_Para_1', { destination = {x=..., z=...} })` : largage de ce groupe précis. On peut passer `destinationZone = 'nom de zone'`, `speed` (km/h, défaut 5) et `action` (`'Off Road'` par défaut).
3. Une fois tout le groupe posé : le groupe d'origine est recréé (même nom, mêmes types, mêmes noms d'unités), **chaque unité à son point d'atterrissage**, avec une route vers la destination.
4. Contrôle automatique : le groupe recréé est comparé au groupe embarqué (« groupe … conforme »).

Validé en jeu le 30/11/2026 (`outils/parasim_dev/tests/t14_groupe_compose.lua`) : groupe de 4 Soldier M4, 2 Soldier M249, 1 JTAC et 2 mortiers 2B11 largué d'un C-130 IA au-dessus de Batumi, recomposé conforme, descente sous le modèle du pilote F-15.

## Mission de démonstration `ParaSimNative_Test.miz` (Caucase, Batumi)

- À 10, 20 et 30 s : un appareil IA par coalition passe dans l'axe de la piste 31 de Batumi (400 m sol) et largue un groupe de 10 parachutistes au-dessus de la piste. C-130 bleu sur l'axe, An-26B rouge 300 m à gauche, C-130 neutre 300 m à droite.
- Menu F10 « ParaSimNative » : relancer les largages IA, effacer tous les parachutistes.
- Menu F10 « ParaSimNative - mon appareil » (TF-51D « Observateur » / « Observateur MP ») : larguer 10 parachutistes depuis son propre appareil.

**Désinstallation** : supprimez `Mods\tech\ParaSimNative` et `Scripts\Hooks\ParaSimNative_hook.lua`.
