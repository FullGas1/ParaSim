# ParaSimNative — integration contract for calling scripts

This document is for authors of mission scripts and frameworks (for example CTLD) that drop infantry with ParaSimNative. It describes what the API guarantees, what it leaves to the caller, and the pitfalls found in testing. It applies to **ParaSimNative 0.3.0**.

Sources of truth, in this repository:

| File | Use |
|---|---|
| `src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua` | the API itself (when this document and the code disagree, the code wins and this document is fixed) |
| `examples/ParaSimNative_example_group.lua` | reference calling pattern: boarding, drop of one group, route after landing, check |
| `src/missions/ParaSimNative_demo.lua` | demo: AI and player drops, event listener |
| `dist/README.md` | installation, defaults table, infantry types, limits |

## 1. Principle

In **original group mode** (a group name is given), ParaSimNative simulates the whole drop **as if the original group existed before, during and after the jump**. For the rest of the mission, the drop is only a passage in the life of the same group: same group name, same unit names, same unit types. ParaSimNative drops, tracks the landings, **rebuilds the group** and **sends a signal**. It gives the rebuilt group **no route and no task** and does not gather it.

The 0.2 behaviour (no group name: each paratrooper stays on the ground as its own one-unit group) remains available as **anonymous mode** (section 8).

## 2. Division of responsibilities

| ParaSimNative does | The calling script does |
|---|---|
| the jumps from the aircraft, with random exit offsets | boarding, the manifest, the decision to drop and its conditions (minimum altitude, aircraft rights) |
| the descent, with the final unit names, and the landing tracking | the choice of the group name (unique) and of the unit names |
| the **rebuild of the group** under its original identity | after the signal: registering the group, JTAC laser, movement orders, its own events |
| the **signal** (callback and DCS event) | its own fallback (for example a virtual drop) when ParaSimNative is not usable |

ParaSimNative never removes or modifies units it did not create, and never touches the aircraft.

## 3. Availability and version

- The mod is installed on the machine that runs the mission (server or single-player PC). Clients install nothing.
- The API is injected by the hook at `onMissionLoadEnd`. A script loaded at mission start may run **before** the injection: **check availability at drop time**, never once at load time.
- `ParaSimNative.version`: string, semantic versioning, `'0.3.0'`. Original group mode requires **0.3 or later**.
- `ParaSimNative.ready()` → `true`, or `false, reason`: the native module is loaded in the `gui` state and the engine function is found. A positive answer is cached for the mission.
- `ParaSimNative.dropGroup` returns `nil, message` **without dropping anything** when ParaSimNative is not ready or the call is invalid. The caller can then fall back before removing the group from its manifest.

Recommended check (from the example):

```lua
local function paraSimUsable()
  if not (ParaSimNative and ParaSimNative.ready and ParaSimNative.dropGroup) then return false, 'ParaSimNative mod missing' end
  local major, minor = tostring(ParaSimNative.version):match('^(%d+)%.(%d+)')
  if not major or tonumber(major) * 1000 + tonumber(minor) < 3 then return false, 'ParaSimNative 0.3 or later required' end
  return ParaSimNative.ready()
end
```

## 4. The call

### `ParaSimNative.dropGroup(aircraftUnitName, group, opts)` → `GroupDrop` | `nil, message`

| Argument | Content |
|---|---|
| `aircraftUnitName` | **unit** name of the aircraft (not its group name), player or AI. For a player, the unit name of the slot (`Unit:getName()`). |
| `group.name` | original group name, chosen by the caller, **unique in the mission**. Its presence selects original group mode. |
| `group.countryId` | country of the group (the identity; DCS derives the coalition from it). Default: the aircraft's country. |
| `group.units` | **ordered** list, one entry per unit: `type` (real DCS type), `name` (final unit name), `skill` (optional, `'Average'` by default), `besidePrevious` (optional, section 6). Other fields are ignored and given back as `info.troop`. |
| `opts` | `onGroupLanded(result)` (section 7), `onLanded(info)`, `onExit(index, unitName)`, `groupPrefix`, and any key of `ParaSimNative.GROUP_DEFAULTS` (for this call only). |

The call is refused (`nil, message`, nothing dropped) when:
- ParaSimNative is not ready (`ParaSimNative not ready: <reason>`);
- the aircraft unit does not exist;
- `group.name` is empty, or a group with this name already exists;
- `group.units` is empty, an entry has no `type` or `name`, two entries share a name, or a unit with that name already exists;
- the first unit is `besidePrevious`, or no unit jumps.

### `GroupDrop`

- `drop:cancel()`: the jumps not done yet are counted as **refused**. Paratroopers already in the air keep descending; the group is still rebuilt and the signal still sent.
- `drop:destroy()`: cancels, then removes every unit this drop created (temporary units and rebuilt group). **No signal is sent** after `destroy()`.
- Readable fields: `drop.id` (= `result.dropId`), `drop.prefix`, `drop.count` (number of jumpers), `drop.result` (once the signal is sent).

## 5. Guarantees

**Before the jump.** ParaSimNative creates nothing. The jumps start after `delay` (0.5 s), then every 0.55 to 1.0 s, in the order of `group.units` (units marked `besidePrevious` do not jump). Position, altitude, speed and heading are read from the aircraft at each jump.

**During the descent.**
- Each paratrooper **already carries its final unit name** (`group.units[i].name`): a shot, a death or a count sees it as the original unit. Only its temporary one-unit group has a ParaSimNative name (`<prefix>_<NN>`).
- Its type is the real type if DCS can drop it, otherwise the canopy carrier (`GROUP_DEFAULTS.carrierType`, `Soldier M4`).
- A paratrooper killed or removed during the descent is a **lost** original unit.
- If the aircraft disappears, the remaining jumps are cancelled and those soldiers are **lost**.
- A jump refused by the native module (or by `coalition.addGroup`) is counted **refused**, distinct from a loss.

**After.** When every unit that had to jump has landed, been lost or been refused:
1. a landed unit that no longer exists (killed on the ground meanwhile) is counted **lost**;
2. the temporary units are **removed** first (two units cannot carry the same name);
3. after `ParaSimNative.REBUILD_DELAY` (0.1 s), the group is **created again under `group.name`**, with the original types, names and skills, each unit **at its own landing point**, random heading, task `Ground Nothing`, **no route**;
4. a lost or refused unit is **absent** from the group; if no unit landed, there is **no group**;
5. then the **signal** is sent (section 7).

Identity note: the rebuilt units have the **same names** but are **new DCS objects** (new object ids). A script that kept a `Unit` object taken during the descent must look it up again by name (`Unit.getByName`) after the signal.

## 6. "Placed beside the previous unit" (`besidePrevious = true`)

For a cosmetic crew member, for example the servant of a mortar. A unit marked `besidePrevious` **does not jump**: it does not exist during the descent; at the rebuild it is created **`ParaSimNative.BESIDE_DISTANCE` (1 m) from the unit before it** in `group.units`, if that one is present. If the previous unit is lost or refused, the marked unit is absent too. Marked units are not counted in `landed`, `lost` or `refused`.

## 7. The signal

Two forms, with the **same fields**:
- the callback `opts.onGroupLanded(result)`, called **exactly once**; an error inside it is caught and logged;
- a DCS event, sent to every handler registered with `world.addEventHandler`, with `id = ParaSimNative.EVENT_GROUP_LANDED` (`8800`) and `time` (mission time). Each handler is called separately and protected: an error in one handler is logged and does not stop the others.

| Field of `result` | Content |
|---|---|
| `groupName` | `group.name` |
| `group` | the rebuilt DCS `Group`, or `nil` if there is none |
| `units` | names of the units of the rebuilt group (`besidePrevious` units included) |
| `points` | landing point of each rebuilt unit, by unit name (`Vec3`, `y` = ground height) |
| `landed`, `lost`, `refused` | numbers of units landed, lost, refused (among the units that had to jump) |
| `aircraftUnitName` | the aircraft |
| `dropId` | drop identifier (number, unique in the mission) |
| `duration` | seconds from the first jump to the rebuild |

Listening to the event:

```lua
world.addEventHandler({ onEvent = function(_, e)
  if ParaSimNative and e.id == ParaSimNative.EVENT_GROUP_LANDED then
    env.info('group ' .. e.groupName .. ' down with ' .. #e.units .. ' units')
  end
end })
```

Event handlers of other scripts that assume every event has an `initiator` will raise an error on this event; that error is logged by ParaSimNative and has no other effect.

### Other per-unit information

`opts.onLanded(info)` is called for each paratrooper on the ground, before the rebuild: `index` (position in `group.units`), `unitType` (requested type), `droppedType` (type actually dropped), `troop` (original entry), `unitName`, `groupName` (temporary group), `point`, `time` (descent duration), `country`.

## 8. Anonymous mode (0.2 behaviour)

Without `group.name`, `dropGroup(aircraftUnitName, { units = {...} | unitType = ..., count = ..., countryId = ... }, opts)` drops one-unit groups named `<prefix>_<NN>` (unit `<prefix>_<NN>_1`) that stay on the ground as they landed; there is no rebuild and no DCS event, and `onGroupLanded(landed, n)` gives `landed[i]` = `info` for jumper `i` (`nil` if lost or refused; iterate with `for i = 1, n`). Since 0.3, it is also called after `cancel()`. Use it for scenery drops; use original group mode for anything a framework tracks.

## 9. Other functions and constants

- `ParaSimNative.isDroppable(unitType)` → boolean: can DCS drop this type itself (non-zero stock `visual.parachute`)? Cached.
- `ParaSimNative.defaultType(countryId)` → `'Paratrooper RPG-16'` for a red country, `'Soldier M4'` otherwise.
- `ParaSimNative.DESCENT_RATE` (4.3 m/s): the vertical speed under canopy set by DCS, the same for every paratrooper; useful to announce the descent time (`AGL / DESCENT_RATE`).
- `ParaSimNative.drop(unitType, countryId, point, velocity, opts)` → `unitName` | `nil, message`: low-level drop of a single paratrooper at a given point and velocity. Prefer `dropGroup`.
- `ParaSimNative.GROUP_DEFAULTS`, `F15_TYPES`, `TRACK_STEP`, `BESIDE_DISTANCE`, `REBUILD_DELAY`: changing them changes every later drop in the mission.

## 10. Pitfalls

- `Unit:inAir()` returns `false` during the descent: use the signal, not `inAir()`.
- During the descent the paratrooper is already a ground unit, with its final name: scripts that scan ground units (zones, counts) see it.
- A unit of a type DCS cannot drop (`Soldier M249`, `Soldier RPG`, `2B11 mortar`…) has the carrier type (`Soldier M4`) during the descent, and its real type only after the rebuild.
- `Infantry AK` variants and `Paratrooper AKS-74` descend under the Su-27 pilot model; `Soldier M4`, `JTAC`, `Paratrooper RPG-16` and the canopy carrier under the F-15 pilot model.
- Landing is detected below 1.5 m above the ground with a vertical speed under 0.5 m/s, checked every 0.5 s; tracking gives up after 30 minutes.
- The DCS mission scripting API does not expose a unit's skill: keep it in the manifest.
- `math.randomseed` does not exist in the DCS mission Lua.
- `Airbase:getRunways()[i].course` is **minus** the true heading.

## 11. Testing

All test drops are done over Batumi (Caucasus). The demo mission `ParaSimNative_Test.miz` (built from `src/missions/`) drops three AI groups and, from the F10 menu of the `Observer` slots, a mixed group (`Soldier M4` ×2, `Soldier M249`, `Soldier RPG`, `JTAC`, `2B11 mortar` and its crew member `besidePrevious`) from the player's aircraft. Expected `dcs.log` lines after loading a mission:

```
ParaSimNative (Main): native module (gui state): true OK paranative 0.3 ...
SCRIPTING (Main): [ParaSimNative] mission API loaded, version 0.3.0
```
