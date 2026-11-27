# ParaSimNative V1 — parachutage natif d'infanterie DCS

ParaSimNative parachute de **vraies unités d'infanterie de DCS** (« Soldier M4 », « Infantry AK »…) **sans avion porteur**, au point, au moment et à la vitesse voulus. Il utilise le mécanisme de parachutage du moteur de DCS :
- la voile s'ouvre aussitôt ;
- la descente se fait à environ 4,3 m/s, avec dérive au vent ;
- une fois au sol, le parachutiste **est** une unité d'infanterie normale, avec son pays et sa coalition.

Aucune arme, aucun modèle 3D, aucune définition d'unité n'est ajoutée. `MissionScripting.lua` peut rester « sanitisé ».

Limite connue : pendant la descente, DCS affiche son modèle de **pilote éjecté** (américain ou russe selon le type d'infanterie). C'est un choix codé dans le moteur.

---

## Installation (sur la machine qui exécute la mission)

1. Ouvrez votre dossier de sauvegarde DCS : `C:\Users\<vous>\Saved Games\DCS.openbeta\` ou `...\Saved Games\DCS\`.
2. Copiez **le contenu** de ce dossier `ParaSimNative_V1` dans ce dossier, en fusionnant :
   ```
   Saved Games\DCS...\Mods\tech\ParaSimNative\                 (le mod)
   Saved Games\DCS...\Scripts\Hooks\ParaSimNative_hook.lua     (le hook qui le charge)
   Saved Games\DCS...\Missions\ParaSimNative_Test.miz          (mission de test, facultative)
   ```
3. Redémarrez DCS.

**Multijoueur** : installez le mod sur le **serveur**. En principe, les clients n'ont rien à installer, puisque ce sont des unités d'origine de DCS. **Ce point reste à vérifier** (voir plus bas).

**Vérifier l'installation** : après le chargement d'une mission, `Saved Games\DCS...\Logs\dcs.log` doit contenir :
```
ParaSimNative (Main): module natif (état gui) : true OK paranative 0.1 ...
SCRIPTING (Main): [ParaSimNative] API de mission chargée, version 0.1.0
```

**Désinstallation** : supprimez `Mods\tech\ParaSimNative` et `Scripts\Hooks\ParaSimNative_hook.lua`.

---

## Mission de test `ParaSimNative_Test.miz` (Caucase, Batumi)

- À **10, 20 et 30 s** : un parachutiste **bleu** (Soldier M4, USA), **rouge** (Infantry AK, Russie), puis **neutre** (Soldier M4, premier pays neutre de la mission), largués à 800 m au-dessus de l'aérodrome de Batumi.
- **Menu de communication (touche `\`) → F10 Autres → ParaSimNative** : « Relancer les 3 parachutages », ou un parachutage par coalition.
  - Ce menu n'existe que pour un joueur aux commandes d'un appareil.
  - La mission contient deux TF-51D (module gratuit) en vol, 3 km à l'est de Batumi : « Observateur » (Player, solo ou hôte) et « Observateur MP » (Client, pour un joueur connecté).
- Des messages à l'écran annoncent chaque largage et chaque atterrissage.
- Si le mod est absent, la mission l'indique à l'écran (« mod ParaSimNative absent sur cette machine »).

### Test multijoueur à faire

1. Hébergez la mission sur une machine où ParaSimNative est installé (serveur).
2. Connectez un client **sans** ParaSimNative.
3. Sur le client, observez un parachutage. Est-ce qu'on voit la voile et la descente ? Est-ce que le soldat est au sol à l'atterrissage ?

---

## Utilisation dans un script (ou depuis CTLD)

```lua
if ParaSimNative and ParaSimNative.drop then            -- vérifier au moment du largage, pas à l'initialisation
  local unitName, err = ParaSimNative.drop(
      'Soldier M4',                         -- type d'infanterie largable (voir ci-dessous)
      country.id.USA,                       -- pays de l'unité
      { x = x, y = altitude, z = z },       -- point de largage (coordonnées DCS)
      { x = vx, y = 0, z = vz },            -- vitesse de largage (m/s), par ex. celle de l'avion
      { onLanded = function(info) end })    -- info.unitName, info.groupName, info.point, info.time, info.country
end
```

Types largables d'origine (champ `visual.parachute` de DCS) : `Soldier M4`, `JTAC`, `Paratrooper RPG-16`, `Paratrooper AKS-74`, `Infantry AK`, `Infantry AK ver2`, `Infantry AK ver3`, `soldier_wwii_us`. Un autre type est simplement posé au sol.

`Unit:inAir()` renvoie `false` pendant la descente : pour savoir quand le parachutiste touche le sol, utilisez `onLanded`.

## Fonctionnement

- Le hook charge `bin\paranative.dll` dans l'environnement Lua « gui » de DCS et injecte l'API `ParaSimNative` dans chaque mission.
- L'API crée l'unité, puis demande à la DLL d'appeler la fonction interne de DCS `woCar::initAirDropCar`, sans porteur.
- La mission communique avec la DLL par `net.dostring_in('gui', ...)`. Eagle Dynamics qualifie ce canal d'« obsolète » : une future version de DCS pourrait le restreindre.
- Une mise à jour de DCS peut aussi rendre la DLL inopérante. Dans ce cas, `ParaSimNative.drop` renvoie une erreur sans planter le jeu.
