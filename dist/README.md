# ParaSimNative — native paratrooper drops for DCS World

ParaSimNative drops **groups of real DCS infantry units by parachute from an aircraft** (AI or player), using only DCS's own built-in paradrop mechanism (the exported engine function `woCar::initAirDropCar`):

- the canopy opens at once; descent is about 4.3 m/s with wind drift;
- during the descent, DCS shows its **stock "F-15 pilot under canopy" model** (white and orange canopy);
- once on the ground, every paratrooper **is** a normal infantry unit with its country and coalition. What happens on the ground (regrouping, tasks) is up to the calling script.

No MIST, no extra 3D model, no new unit definition. `MissionScripting.lua` can stay sanitized (default).

## What to install, and where

Install on the machine that **runs the mission**: the **server** in multiplayer, or your own PC in single player. **Clients install nothing**: the descent model is DCS's stock one, so every player sees the same thing.

Copy the **contents** of this package into your DCS Saved Games folder, `C:\Users\<you>\Saved Games\DCS\` (or `DCS.openbeta`), merging folders:

| Package path | Required | Purpose |
|---|---|---|
| `Mods\tech\ParaSimNative\entry.lua` | yes | mod declaration |
| `Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua` | yes | mission scripting API (`ParaSimNative.dropGroup`, `ParaSimNative.drop`) |
| `Mods\tech\ParaSimNative\bin\paranative.dll` | yes | native module calling the DCS paradrop function |
| `Scripts\Hooks\ParaSimNative_hook.lua` | yes | loads the module and injects the API into every mission |
| `Missions\ParaSimNative_Test.miz` | optional | demo mission (Caucasus, Batumi) |
| `Examples\` | no | example calling script, to reuse in your own missions (not copied to Saved Games) |

Then **restart DCS**. After loading a mission, `Saved Games\DCS...\Logs\dcs.log` must contain:

```
ParaSimNative (Main): module natif (état gui) : true OK paranative 0.1 ...
SCRIPTING (Main): [ParaSimNative] API de mission chargée, version 0.2.0
```

**Uninstall**: delete `Mods\tech\ParaSimNative` and `Scripts\Hooks\ParaSimNative_hook.lua`.

## Usage from a mission script

```lua
-- check availability at drop time (not at mission start)
if ParaSimNative and ParaSimNative.dropGroup then
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {     -- name of the transport UNIT (AI or player)
      units = { 'Soldier M4', 'Soldier M4', 'Soldier M249', 'JTAC', '2B11 mortar' },
      -- or: unitType = 'Soldier M4', count = 10
      -- countryId = country.id.USA,                         -- default: the aircraft's country
  }, {
      onLanded      = function(info) end,        -- each paratrooper on the ground
      onGroupLanded = function(landed, n) end,   -- whole group down: landed[i] = info for unit #i (nil if lost)
  })
  -- drop:cancel()   cancels the jumps not done yet
  -- drop:destroy()  also removes the paratroopers already dropped
end
```

`info` fields: `index` (position in `units`), `unitType` (requested type), `droppedType` (type actually dropped), `troop` (original entry), `unitName`, `groupName`, `point` (landing point), `time`, `country`.

Position, altitude and speed are read from the aircraft **at each jump**. Each jump then gets random offsets so that the canopies are not lined up (`ParaSimNative.GROUP_DEFAULTS`, overridable per call):

| Setting | Default |
|---|---|
| Time between two jumps | 0.55 to 1.0 s, drawn at each jump |
| Doors | 2, alternating left / right |
| Offset from the aircraft axis | 3 to 8 m, plus a 1 to 2 m/s outward push |
| Exit altitude | 0 to 15 m **below** the aircraft |
| Speed along the axis | aircraft speed ± 5 m/s |
| Direction of the exit speed | aircraft heading ± 6° |
| Vertical speed | aircraft's, plus 0 to -3 m/s |

If the aircraft disappears during the drop, the remaining jumps are cancelled.

### Infantry types and descent model

| Type | Descent model | Default for |
|---|---|---|
| `Soldier M4`, `JTAC`, `Paratrooper RPG-16` | F-15 pilot | `Soldier M4`: blue and neutral; `Paratrooper RPG-16`: red |
| `Infantry AK` (and ver2, ver3), `Paratrooper AKS-74` | Su-27 pilot | — |
| any other type (`Soldier M249`, `2B11 mortar`…) | not droppable by DCS: dropped as a **canopy carrier** (`Soldier M4`, F-15 pilot) | — |

For canopy carriers, `onGroupLanded` gives the original type and the landing point of each unit, so the calling script can respawn the real units.

## Full example: boarding, drop, regrouping (`Examples/ParaSimNative_example_group.lua`)

A calling script that works like CTLD:
1. `ParaSimExemple.embark('C-130 #1', 'Groupe_Para_1')` stores a ground group in the aircraft's manifest and removes it from the ground. An aircraft can carry several groups.
2. `ParaSimExemple.dropFromManifest('C-130 #1', 'Groupe_Para_1', { destination = { x = ..., z = ... } })` drops that specific group. Options: `destinationZone = 'zone name'`, `speed` (km/h, default 5), `action` (`'Off Road'` by default).
3. When the whole group is down, the original group is respawned (same name, unit types and unit names), **each unit at its own landing point**, with a route to the destination.
4. The respawned group is checked against the boarded group.

Comments in the example are in French.

## Demo mission `ParaSimNative_Test.miz`

- At 10, 20 and 30 s, one AI aircraft per coalition flies along Batumi runway 31 at 400 m AGL and drops 10 paratroopers over the runway: a blue C-130 on the axis, a red An-26B 300 m left, and a neutral C-130 300 m right.
- F10 menu "ParaSimNative": restart the AI drops, or remove all paratroopers.
- F10 menu "ParaSimNative - mon appareil" (TF-51D "Observateur" / "Observateur MP"): drop 10 paratroopers from your own aircraft.

## Limits

- The descent rate (about 4.3 m/s) is set by DCS and is the same for every paratrooper.
- `Unit:inAir()` returns `false` during the descent: use `onLanded` / `onGroupLanded`.
- The module finds the engine functions by their exported names. A DCS update that changes them makes the module fail cleanly (error in `dcs.log`, no drop) until a new release.
- In-game messages and log lines are in French.
