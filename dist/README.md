# ParaSimNative — native paratrooper drops for DCS World

*Version française : [README_fr.md](README_fr.md).*

ParaSimNative drops **groups of real DCS infantry units by parachute from an aircraft** (AI or player), using only DCS's own built-in paradrop mechanism (the exported engine function `woCar::initAirDropCar`):

- the canopy opens at once; descent is about 4.3 m/s with wind drift;
- during the descent, DCS shows its **stock "F-15 pilot under canopy" model** (white and orange canopy);
- on the ground, the **original group is rebuilt** under its name, with its unit types and unit names, each unit at its own landing point; a signal (callback and DCS event) tells the calling script. Orders given to the group afterwards (route, tasks) are up to the calling script.

No MIST, no extra 3D model, no new unit definition. `MissionScripting.lua` can stay sanitized (default).

## What to install, and where

Install on the machine that **runs the mission**: the **server** in multiplayer, or your own PC in single player. **Clients install nothing**: the descent model is DCS's stock one, so every player sees the same thing.

Copy the **contents** of this package into your DCS Saved Games folder, `C:\Users\<you>\Saved Games\DCS\` (or `DCS.openbeta`), merging folders:

| Package path | Required | Purpose |
|---|---|---|
| `Mods\tech\ParaSimNative\entry.lua` | yes | mod declaration |
| `Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua` | yes | mission scripting API (`ParaSimNative.dropGroup`, `ParaSimNative.ready`) |
| `Mods\tech\ParaSimNative\bin\paranative.dll` | yes | native module calling the DCS paradrop function |
| `Scripts\Hooks\ParaSimNative_hook.lua` | yes | loads the module and injects the API into every mission |
| `Missions\ParaSimNative_Test.miz` | optional | demo mission (Caucasus, Batumi) |
| `Examples\` | no | example calling script, to reuse in your own missions (not copied to Saved Games) |

Then **restart DCS**. After loading a mission, `Saved Games\DCS...\Logs\dcs.log` must contain:

```
ParaSimNative (Main): native module (gui state): true OK paranative 0.3 ...
SCRIPTING (Main): [ParaSimNative] mission API loaded, version 0.3.0
```

**Uninstall**: delete `Mods\tech\ParaSimNative` and `Scripts\Hooks\ParaSimNative_hook.lua`.

## Usage from a mission script

The full contract (guarantees, counts, signal, pitfalls) is in `docs/INTEGRATION.md` of the source repository.

```lua
-- check availability at drop time (not at mission start)
if ParaSimNative and ParaSimNative.ready and ParaSimNative.ready() then
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {    -- name of the aircraft UNIT (AI or player)
      name  = 'Para_Group_1',                                -- group name, unique in the mission
      units = {                                              -- ordered list, final unit names
        { type = 'Soldier M4',   name = 'Para_Group_1_1' },
        { type = 'Soldier M249', name = 'Para_Group_1_2' },
        { type = '2B11 mortar',  name = 'Para_Group_1_3' },
        { type = 'Soldier M4',   name = 'Para_Group_1_4', besidePrevious = true },  -- crew member: does not jump
      },
      -- countryId = country.id.USA,                         -- default: the aircraft's country
  }, {
      onGroupLanded = function(result) end,   -- once, after the group is rebuilt
  })
  -- drop is nil (err gives the reason) when the call is invalid: nothing was dropped
  -- drop:cancel()   the jumps not done yet are counted as refused
  -- drop:destroy()  removes everything this drop created, no signal
end
```

- During the descent, each paratrooper **already carries its final unit name**.
- When every unit has landed, been lost or been refused, the group is created again under `name`, **each unit at its own landing point**, task `Ground Nothing`, **no route**. A lost or refused unit is absent. A `besidePrevious` unit is placed 1 m from the unit before it.
- `result` fields: `groupName`, `group` (DCS group or `nil`), `units` (names), `points` (landing point by name), `landed`, `lost`, `refused`, `aircraftUnitName`, `dropId`, `duration`.
- The same signal is sent as a DCS event, id `ParaSimNative.EVENT_GROUP_LANDED`, to every `world.addEventHandler` handler.
- Without `name`, `dropGroup` keeps the 0.2 behaviour: each paratrooper stays on the ground in its own group and `onGroupLanded(landed, n)` receives the list of landings.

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

If the aircraft disappears during the drop, the remaining jumps are cancelled and those soldiers are counted as lost.

### Infantry types and descent model

| Type | Descent model | Default for |
|---|---|---|
| `Soldier M4`, `JTAC`, `Paratrooper RPG-16` | F-15 pilot | `Soldier M4`: blue and neutral; `Paratrooper RPG-16`: red |
| `Infantry AK` (and ver2, ver3), `Paratrooper AKS-74` | Su-27 pilot | — |
| any other type (`Soldier M249`, `2B11 mortar`…) | not droppable by DCS: descends as a **canopy carrier** (`Soldier M4`, F-15 pilot) | — |

A unit that descended as a canopy carrier gets its real type back when the group is rebuilt.

## Full example: boarding, drop, route (`Examples/ParaSimNative_example_group.lua`)

A calling script that works like CTLD:
1. `ParaSimExample.embark('C-130 #1', 'Para_Group_1')` stores a ground group in the aircraft's manifest and removes it from the ground. An aircraft can carry several groups.
2. `ParaSimExample.dropFromManifest('C-130 #1', 'Para_Group_1', { destination = { x = ..., z = ... } })` drops that specific group. Options: `destinationZone = 'zone name'`, `speed` (km/h, default 5), `action` (`'Off Road'` by default).
3. ParaSimNative rebuilds the group; on the signal, the example gives it a route to the destination.
4. The rebuilt group is checked against the boarded group.

## Demo mission `ParaSimNative_Test.miz`

- At 10, 20 and 30 s, one AI aircraft per coalition flies along Batumi runway 31 at 400 m AGL and drops a group of 10 paratroopers over the runway: a blue C-130 on the axis, a red An-26B 300 m left, and a neutral C-130 300 m right. Each group is rebuilt on the ground.
- F10 menu "ParaSimNative": restart the AI drops, or remove all paratroopers.
- F10 menu "ParaSimNative - my aircraft" (TF-51D "Observer" / "Observer MP"): drop a mixed group (2 `Soldier M4`, `Soldier M249`, `Soldier RPG`, `JTAC`, `2B11 mortar` and its crew member) from your own aircraft.

## Limits

- The descent rate (`ParaSimNative.DESCENT_RATE`, about 4.3 m/s) is set by DCS and is the same for every paratrooper.
- `Unit:inAir()` returns `false` during the descent: use the signal.
- Rebuilt units have the same names but are new DCS objects: look them up by name (`Unit.getByName`) after the signal.
- The module finds the engine functions by their exported names. A DCS update that changes them makes the module fail cleanly: `ParaSimNative.ready()` returns `false` with the reason, and nothing is dropped, until a new release.
