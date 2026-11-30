# ParaSimNative — parachutage natif pour DCS World

*English version: [README.md](README.md).*

ParaSimNative largue **des groupes de vraies unités d'infanterie DCS en parachute depuis un appareil** (IA ou joueur), en utilisant uniquement le mécanisme de parachutage du moteur de DCS (la fonction exportée `woCar::initAirDropCar`) :

- la voile s'ouvre aussitôt ; la descente se fait à environ 4,3 m/s, avec dérive au vent ;
- pendant la descente, DCS affiche son **modèle d'origine « pilote F-15 sous voile »** (voile blanche et orange) ;
- au sol, le **groupe d'origine est reconstitué** sous son nom, avec ses types et ses noms d'unités, chaque unité à son point d'atterrissage ; un signal (callback et événement DCS) prévient le script appelant. Les ordres donnés ensuite au groupe (route, missions) reviennent au script appelant.

Pas de MIST, aucun modèle 3D ni définition d'unité ajoutés. `MissionScripting.lua` peut rester « sanitisé » (réglage par défaut).

## Quoi installer, et où

À installer sur la machine qui **exécute la mission** : le **serveur** en multijoueur, ou votre PC en solo. **Les clients n'installent rien** : le modèle de descente est celui d'origine de DCS, tous les joueurs voient donc la même chose.

Copiez **le contenu** de ce paquet dans votre dossier de sauvegarde DCS, `C:\Users\<vous>\Saved Games\DCS\` (ou `DCS.openbeta`), en fusionnant les dossiers :

| Chemin dans le paquet | Obligatoire | Rôle |
|---|---|---|
| `Mods\tech\ParaSimNative\entry.lua` | oui | déclaration du mod |
| `Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua` | oui | API de mission (`ParaSimNative.dropGroup`, `ParaSimNative.ready`) |
| `Mods\tech\ParaSimNative\bin\paranative.dll` | oui | module natif qui appelle la fonction de parachutage de DCS |
| `Scripts\Hooks\ParaSimNative_hook.lua` | oui | charge le module et injecte l'API dans chaque mission |
| `Missions\ParaSimNative_Test.miz` | facultatif | mission de démonstration (Caucase, Batumi) |
| `Examples\` | non | exemple de script appelant, à reprendre dans vos missions (ne se copie pas dans Saved Games) |

Puis **redémarrez DCS**. Après le chargement d'une mission, `Saved Games\DCS...\Logs\dcs.log` doit contenir :

```
ParaSimNative (Main): native module (gui state): true OK paranative 0.3 ...
SCRIPTING (Main): [ParaSimNative] mission API loaded, version 0.3.0
```

**Désinstallation** : supprimez `Mods\tech\ParaSimNative` et `Scripts\Hooks\ParaSimNative_hook.lua`.

## Utilisation dans un script de mission

Le contrat complet (garanties, comptes, signal, pièges) est décrit dans `docs/INTEGRATION.md` du dépôt source (en anglais).

```lua
-- vérifier la disponibilité au moment du largage (pas au démarrage de la mission)
if ParaSimNative and ParaSimNative.ready and ParaSimNative.ready() then
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {    -- nom de l'UNITÉ appareil (IA ou joueur)
      name  = 'Para_Group_1',                                -- nom du groupe, unique dans la mission
      units = {                                              -- liste ordonnée, noms d'unités définitifs
        { type = 'Soldier M4',   name = 'Para_Group_1_1' },
        { type = 'Soldier M249', name = 'Para_Group_1_2' },
        { type = '2B11 mortar',  name = 'Para_Group_1_3' },
        { type = 'Soldier M4',   name = 'Para_Group_1_4', besidePrevious = true },  -- servant : ne saute pas
      },
      -- countryId = country.id.USA,                         -- défaut : pays de l'appareil
  }, {
      onGroupLanded = function(result) end,   -- une seule fois, après la reconstitution du groupe
  })
  -- drop vaut nil (err donne la raison) si l'appel est invalide : rien n'a été largué
  -- drop:cancel()   les sorties pas encore faites sont comptées « refusées »
  -- drop:destroy()  supprime tout ce que ce largage a créé, sans signal
end
```

- Pendant la descente, chaque parachutiste porte **déjà son nom d'unité définitif**.
- Quand toutes les unités sont posées, perdues ou refusées, le groupe est recréé sous `name`, **chaque unité à son point d'atterrissage**, tâche `Ground Nothing`, **sans route**. Une unité perdue ou refusée est absente. Une unité `besidePrevious` est placée à 1 m de l'unité qui la précède.
- Champs de `result` : `groupName`, `group` (groupe DCS ou `nil`), `units` (noms), `points` (point d'atterrissage par nom), `landed`, `lost`, `refused`, `aircraftUnitName`, `dropId`, `duration`.
- Le même signal est envoyé comme événement DCS, d'identifiant `ParaSimNative.EVENT_GROUP_LANDED`, à tous les gestionnaires `world.addEventHandler`.
- Sans `name`, `dropGroup` garde le comportement 0.2 : chaque parachutiste reste au sol dans son propre groupe et `onGroupLanded(landed, n)` reçoit la liste des atterrissages.

La position, l'altitude et la vitesse sont relues sur l'appareil **à chaque sortie**. Chaque sortie reçoit ensuite des écarts aléatoires, pour que les voiles ne soient pas alignées (`ParaSimNative.GROUP_DEFAULTS`, modifiables à chaque appel) :

| Réglage | Défaut |
|---|---|
| Intervalle entre deux sorties | 0,55 à 1,0 s, tiré à chaque sortie |
| Portes | 2, en alternance gauche / droite |
| Écart à l'axe de l'appareil | 3 à 8 m, plus une impulsion de 1 à 2 m/s vers l'extérieur |
| Altitude de sortie | 0 à 15 m **sous** l'appareil |
| Vitesse dans l'axe | celle de l'appareil ± 5 m/s |
| Direction de la vitesse de sortie | cap de l'appareil ± 6° |
| Vitesse verticale | celle de l'appareil, plus 0 à -3 m/s |

Si l'appareil disparaît pendant le largage, les sorties restantes sont annulées et ces soldats sont comptés perdus.

### Types d'infanterie et modèle de descente

| Type | Modèle de descente | Défaut pour |
|---|---|---|
| `Soldier M4`, `JTAC`, `Paratrooper RPG-16` | pilote F-15 | `Soldier M4` : bleus et neutres ; `Paratrooper RPG-16` : rouges |
| `Infantry AK` (et ver2, ver3), `Paratrooper AKS-74` | pilote Su-27 | — |
| tout autre type (`Soldier M249`, `2B11 mortar`…) | non largable par DCS : descend sous un **porteur de voile** (`Soldier M4`, pilote F-15) | — |

Une unité descendue sous un porteur de voile retrouve son vrai type lors de la reconstitution du groupe.

## Exemple complet : embarquement, largage, route (`Examples/ParaSimNative_example_group.lua`)

Un script appelant qui fonctionne comme CTLD :
1. `ParaSimExample.embark('C-130 #1', 'Para_Group_1')` mémorise un groupe au sol dans le manifeste de l'appareil, puis le retire du sol. Un appareil peut transporter plusieurs groupes.
2. `ParaSimExample.dropFromManifest('C-130 #1', 'Para_Group_1', { destination = { x = ..., z = ... } })` largue ce groupe précis. Options : `destinationZone = 'nom de zone'`, `speed` (km/h, défaut 5), `action` (`'Off Road'` par défaut).
3. ParaSimNative reconstitue le groupe ; au signal, l'exemple lui donne une route vers la destination.
4. Le groupe reconstitué est comparé au groupe embarqué.

Les commentaires et les messages de l'exemple sont en anglais.

## Mission de démonstration `ParaSimNative_Test.miz`

- À 10, 20 et 30 s, un appareil IA par coalition vole dans l'axe de la piste 31 de Batumi à 400 m sol et largue un groupe de 10 parachutistes au-dessus de la piste : un C-130 bleu sur l'axe, un An-26B rouge 300 m à gauche et un C-130 neutre 300 m à droite. Chaque groupe est reconstitué au sol.
- Menu F10 « ParaSimNative » : relancer les largages IA, ou supprimer tous les parachutistes.
- Menu F10 « ParaSimNative - my aircraft » (TF-51D « Observer » / « Observer MP ») : larguer depuis son propre appareil un groupe mixte (2 `Soldier M4`, `Soldier M249`, `Soldier RPG`, `JTAC`, `2B11 mortar` et son servant).

## Limites

- La vitesse de descente (`ParaSimNative.DESCENT_RATE`, environ 4,3 m/s) est fixée par DCS et identique pour tous les parachutistes.
- `Unit:inAir()` renvoie `false` pendant la descente : utilisez le signal.
- Les unités reconstituées portent les mêmes noms mais sont de nouveaux objets DCS : relisez-les par leur nom (`Unit.getByName`) après le signal.
- Le module retrouve les fonctions du moteur par leur nom exporté. Une mise à jour de DCS qui les modifie fait échouer le module proprement : `ParaSimNative.ready()` renvoie `false` et la raison, et rien n'est largué, jusqu'à une nouvelle version.
- Les messages en jeu et les lignes du journal sont en anglais.
