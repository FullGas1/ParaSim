# ParaSimNative — parachutage natif pour DCS World

*English version: [README.md](README.md).*

ParaSimNative largue **des groupes de vraies unités d'infanterie DCS en parachute depuis un appareil** (IA ou joueur), en utilisant uniquement le mécanisme de parachutage du moteur de DCS (la fonction exportée `woCar::initAirDropCar`) :

- la voile s'ouvre aussitôt ; la descente se fait à environ 4,3 m/s, avec dérive au vent ;
- pendant la descente, DCS affiche son **modèle d'origine « pilote F-15 sous voile »** (voile blanche et orange) ;
- une fois au sol, chaque parachutiste **est** une unité d'infanterie normale, avec son pays et sa coalition. La suite au sol (regroupement, missions) revient au script appelant.

Pas de MIST, aucun modèle 3D ni définition d'unité ajoutés. `MissionScripting.lua` peut rester « sanitisé » (réglage par défaut).

## Quoi installer, et où

À installer sur la machine qui **exécute la mission** : le **serveur** en multijoueur, ou votre PC en solo. **Les clients n'installent rien** : le modèle de descente est celui d'origine de DCS, tous les joueurs voient donc la même chose.

Copiez **le contenu** de ce paquet dans votre dossier de sauvegarde DCS, `C:\Users\<vous>\Saved Games\DCS\` (ou `DCS.openbeta`), en fusionnant les dossiers :

| Chemin dans le paquet | Obligatoire | Rôle |
|---|---|---|
| `Mods\tech\ParaSimNative\entry.lua` | oui | déclaration du mod |
| `Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua` | oui | API de mission (`ParaSimNative.dropGroup`, `ParaSimNative.drop`) |
| `Mods\tech\ParaSimNative\bin\paranative.dll` | oui | module natif qui appelle la fonction de parachutage de DCS |
| `Scripts\Hooks\ParaSimNative_hook.lua` | oui | charge le module et injecte l'API dans chaque mission |
| `Missions\ParaSimNative_Test.miz` | facultatif | mission de démonstration (Caucase, Batumi) |
| `Examples\` | non | exemple de script appelant, à reprendre dans vos missions (ne se copie pas dans Saved Games) |

Puis **redémarrez DCS**. Après le chargement d'une mission, `Saved Games\DCS...\Logs\dcs.log` doit contenir :

```
ParaSimNative (Main): native module (gui state): true OK paranative 0.2 ...
SCRIPTING (Main): [ParaSimNative] mission API loaded, version 0.2.0
```

**Désinstallation** : supprimez `Mods\tech\ParaSimNative` et `Scripts\Hooks\ParaSimNative_hook.lua`.

## Utilisation dans un script de mission

```lua
-- vérifier la disponibilité au moment du largage (pas au démarrage de la mission)
if ParaSimNative and ParaSimNative.dropGroup then
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {     -- nom de l'UNITÉ appareil (IA ou joueur)
      units = { 'Soldier M4', 'Soldier M4', 'Soldier M249', 'JTAC', '2B11 mortar' },
      -- ou : unitType = 'Soldier M4', count = 10
      -- countryId = country.id.USA,                         -- défaut : pays de l'appareil
  }, {
      onLanded      = function(info) end,        -- chaque parachutiste au sol
      onGroupLanded = function(landed, n) end,   -- tout le groupe au sol : landed[i] = info de l'unité n° i (nil si perdue)
  })
  -- drop:cancel()   annule les sorties pas encore faites
  -- drop:destroy()  supprime aussi les parachutistes déjà largués
end
```

Champs de `info` : `index` (position dans `units`), `unitType` (type demandé), `droppedType` (type réellement largué), `troop` (entrée d'origine), `unitName`, `groupName`, `point` (point d'atterrissage), `time`, `country`.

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

Si l'appareil disparaît pendant le largage, les sorties restantes sont annulées.

### Types d'infanterie et modèle de descente

| Type | Modèle de descente | Défaut pour |
|---|---|---|
| `Soldier M4`, `JTAC`, `Paratrooper RPG-16` | pilote F-15 | `Soldier M4` : bleus et neutres ; `Paratrooper RPG-16` : rouges |
| `Infantry AK` (et ver2, ver3), `Paratrooper AKS-74` | pilote Su-27 | — |
| tout autre type (`Soldier M249`, `2B11 mortar`…) | non largable par DCS : largué sous un **porteur de voile** (`Soldier M4`, pilote F-15) | — |

Pour les porteurs de voile, `onGroupLanded` donne le type d'origine et le point d'atterrissage de chaque unité : le script appelant peut alors recréer les vraies unités.

## Exemple complet : embarquement, largage, regroupement (`Examples/ParaSimNative_example_group.lua`)

Un script appelant qui fonctionne comme CTLD :
1. `ParaSimExample.embark('C-130 #1', 'Para_Group_1')` mémorise un groupe au sol dans le manifeste de l'appareil, puis le retire du sol. Un appareil peut transporter plusieurs groupes.
2. `ParaSimExample.dropFromManifest('C-130 #1', 'Para_Group_1', { destination = { x = ..., z = ... } })` largue ce groupe précis. Options : `destinationZone = 'nom de zone'`, `speed` (km/h, défaut 5), `action` (`'Off Road'` par défaut).
3. Quand tout le groupe est au sol, le groupe d'origine est recréé (même nom, mêmes types et mêmes noms d'unités), **chaque unité à son propre point d'atterrissage**, avec une route vers la destination.
4. Le groupe recréé est comparé au groupe embarqué.

Les commentaires et les messages de l'exemple sont en anglais.

## Mission de démonstration `ParaSimNative_Test.miz`

- À 10, 20 et 30 s, un appareil IA par coalition vole dans l'axe de la piste 31 de Batumi à 400 m sol et largue 10 parachutistes au-dessus de la piste : un C-130 bleu sur l'axe, un An-26B rouge 300 m à gauche et un C-130 neutre 300 m à droite.
- Menu F10 « ParaSimNative » : relancer les largages IA, ou supprimer tous les parachutistes.
- Menu F10 « ParaSimNative - my aircraft » (TF-51D « Observer » / « Observer MP ») : larguer 10 parachutistes depuis son propre appareil.

## Limites

- La vitesse de descente (environ 4,3 m/s) est fixée par DCS et identique pour tous les parachutistes.
- `Unit:inAir()` renvoie `false` pendant la descente : utilisez `onLanded` / `onGroupLanded`.
- Le module retrouve les fonctions du moteur par leur nom exporté. Une mise à jour de DCS qui les modifie fait échouer le module proprement (erreur dans `dcs.log`, aucun largage) jusqu'à une nouvelle version.
- Les messages en jeu et les lignes du journal sont en anglais.
