# ParaSim V1 — parachutistes pour DCS World

ParaSim fait apparaître des parachutistes **n'importe où dans le ciel, sans avion porteur** : au point, au moment et avec la vitesse que vous choisissez. La voile s'ouvre après environ 4 s, puis le parachutiste descend à **5 m/s** en dérivant avec le vent réel de la mission.

Le mod fonctionne **sans modifier `MissionScripting.lua`** : DCS peut rester « sanitisé ».

---

## Installation

1. Ouvrez votre dossier de sauvegarde DCS :
   - `C:\Users\<vous>\Saved Games\DCS.openbeta\` ou `C:\Users\<vous>\Saved Games\DCS\`, selon votre installation.
2. Copiez **le contenu** du dossier `ParaSim_V1` dans ce dossier, en fusionnant avec les dossiers existants. Vous devez obtenir :
   ```
   Saved Games\DCS...\Mods\tech\ParaSim\              (le mod)
   Saved Games\DCS...\Scripts\Hooks\ParaSim_hook.lua  (le hook qui charge le mod)
   ```
3. Redémarrez DCS.

Les deux éléments sont indispensables : le dossier `Mods\tech\ParaSim` et le fichier `Scripts\Hooks\ParaSim_hook.lua`.

**Vérifier l'installation** : après le lancement d'une mission, le fichier `Saved Games\DCS...\Logs\dcs.log` doit contenir :
```
ParaSim (Main): module natif (état gui) : true OK paraspawn 0.2 ...
SCRIPTING (Main): [ParaSim] API de mission chargée, version 0.3.0
```

**Multijoueur** : installez le mod sur la machine qui héberge la mission (le serveur).

## Désinstallation

Supprimez `Mods\tech\ParaSim` et `Scripts\Hooks\ParaSim_hook.lua`, puis redémarrez DCS.

---

## Utilisation dans une mission (ou depuis CTLD)

L'API `ParaSim` est ajoutée automatiquement à chaque mission. Il n'y a rien à charger dans l'éditeur.

```lua
local id, err = ParaSim.drop(
    'PARA_T10',                                  -- arme parachutiste
    { x = 0, y = 1000, z = 0 },                  -- point de largage (coordonnées DCS, y = altitude en m)
    { x = 0, y = 0, z = -40 },                   -- vitesse de largage en m/s (par ex. celle de l'avion)
    {
        country  = country.id.FRANCE,            -- facultatif : pays du parachutiste
        onLanded = function(info)                -- appelé à l'atterrissage
            -- info.point   : position d'atterrissage
            -- info.country : pays transmis à ParaSim.drop
            -- info.time    : durée de la descente (s)
            -- info.id      : identifiant de l'objet
        end,
    })
if not id then env.info('ParaSim : ' .. err) end
```

À la charge du script appelant :
- **le soldat au sol** : `ParaSim` ne fait que la descente. Dans `onLanded`, créez l'unité au sol (CTLD le fait déjà) ;
- **la coalition** : convertissez `info.country` si besoin, par exemple avec `coalition.getCountryCoalition(info.country)`. `coalition.addGroup` prend directement un pays.

Un code pays inconnu est refusé (`err = 'code pays inconnu : …'`).

### Exemple : un stick de 10 parachutistes, un toutes les 3 s

```lua
local dir = { x = 0.58, z = -0.81 }   -- direction de vol (vecteur unitaire)
local V   = 67                        -- 130 kt
for i = 0, 9 do
  timer.scheduleFunction(function()
    local t = i * 3
    local p = { x = x0 + dir.x * V * t, y = sol + 400, z = z0 + dir.z * V * t }
    ParaSim.drop('PARA_T10', p, { x = dir.x * V, y = 0, z = dir.z * V }, { country = country.id.FRANCE })
  end, nil, timer.getTime() + i * 3)
end
```

---

## Caractéristiques de PARA_T10 (V1)

| | |
|---|---|
| Masse suspendue | 130 kg |
| Ouverture | automatique, environ 4 s et 80 m après le largage |
| Descente sous voile | 5 m/s au niveau de la mer (environ 5,2 m/s vers 1 000 m, où l'air est moins dense) |
| Vent | dérive avec le vent réel de la mission, sans dispersion aléatoire |
| Voile | ne se détache jamais avant le sol |

## Limites connues (V1)

- Le modèle 3D est une **version de travail**.
- Aucun event DCS n'est émis à l'atterrissage : utilisez `onLanded`.
- `Weapon:getCountry()` renvoie 99 sur le parachutiste en vol : le pays est disponible dans `info.country`.
- Le module natif (`bin\paraspawn.dll`) appelle des fonctions internes de DCS. Une mise à jour de DCS peut le rendre inopérant. Dans ce cas, `ParaSim.drop` renvoie une erreur sans planter le jeu.
- Le canal `net.dostring_in` utilisé entre la mission et le module est qualifié d'« obsolète » par Eagle Dynamics : une future version de DCS pourrait le restreindre.

---

## Contenu de ce dossier

| Élément | Rôle |
|---|---|
| `ParaSim_V1\` | le mod à installer (voir plus haut) |
| `ParaSim_V1.zip` | la même chose, en archive |
| `sources\native\` | code source C++ de `paraspawn.dll` et script de compilation (Visual Studio 2022 Build Tools, x64) |
| `rapport_parachutiste_DCS.md` | rapport technique : analyse du moteur, tests et mesures |
