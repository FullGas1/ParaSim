# Session hand-over — ParaSim (state on 2026-11-30)

This file lets work resume on another PC, with or without Claude. With Claude: open this repository and ask it to read `CLAUDE.md`, `SUITE_SESSION.md` and `README.md`. The full research history (technical report, tests, trial DLLs, previous notes in French) is kept locally, outside the repository: `C:\Users\Moi\tools\parasim_recherche\`.

## 1. Product

**ParaSimNative 0.3.0**: drops groups of real DCS infantry units by parachute from an aircraft (AI or player), using only the exported engine function `woCar::initAirDropCar` (Transport.dll). No APIX, no MIST, no added 3D model. Install on the server only; clients install nothing.

- Mission API: `ParaSimNative.dropGroup(aircraftUnitName, group, opts)`, `ParaSimNative.ready()`, `ParaSimNative.drop(type, country, point, velocity, opts)`. Integration contract for callers (CTLD): `docs/INTEGRATION.md`.
- **Original group mode** (0.3, requested by CTLD, handover `C:	mp\passation-CTLD-vers-ParaSim.md`): when `group.name` is given, paratroopers carry their final unit names during the descent; when all have landed, been lost or been refused, the temporary units are removed and the group is rebuilt under its name, each unit at its own landing point, `Ground Nothing`, no route; `besidePrevious` units (mortar crew) do not jump and are placed 1 m from the previous unit; then `onGroupLanded(result)` and the DCS event `ParaSimNative.EVENT_GROUP_LANDED` (8800). `dropGroup` returns `nil, message` without dropping when not ready or invalid. `cancel()` counts pending jumps as refused; `destroy()` removes everything, no signal.
- Anonymous mode (no `group.name`) keeps the 0.2 behaviour.
- Random offsets at each jump (`ParaSimNative.GROUP_DEFAULTS`), validated by the user in game:

  | Setting | Default |
  |---|---|
  | Time between two jumps | 0.55 to 1.0 s, drawn at each jump |
  | Doors | 2, alternating left / right |
  | Offset from the aircraft axis | 3 to 8 m, 1 to 2 m/s outward push |
  | Exit altitude | 0 to 15 m below the aircraft |
  | Speed along the axis | aircraft speed ± 5 m/s |
  | Direction of the exit speed | aircraft heading ± 6° |
  | Vertical speed | aircraft's, plus 0 to -3 m/s |

- Descent model: DCS's stock **F-15 pilot under canopy** for `Soldier M4`, `JTAC`, `Paratrooper RPG-16` (stock `visual.parachute` = 19). Defaults: `Paratrooper RPG-16` for red, `Soldier M4` otherwise. `Infantry AK` and `Paratrooper AKS-74` (value 11) descend as a Su-27 pilot.
- Types the engine cannot drop (`visual.parachute` = 0, e.g. `Soldier M249`, `2B11 mortar`) descend as a **canopy carrier** (`Soldier M4`); `onGroupLanded(landed, n)` gives each unit's original type and landing point so the calling script respawns the real unit.
- Boarding, routes after landing and checks belong to the calling script: see `examples/ParaSimNative_example_group.lua` (`ParaSimExample.embark`, `dropFromManifest` with a destination, `verify`).

## 2. Validated in game (single player, over Batumi)

- 2026-11-29: multiplayer, a client without the mod sees the paratroopers (stock pilot model).
- 2026-11-30, target configuration without APIX: 3 AI aircraft (C-130, An-26B, C-130) dropped 3 × 10 paratroopers; a mixed group (4 Soldier M4, 2 Soldier M249, 1 JTAC, 2 × 2B11 mortar) dropped from an AI C-130 was regrouped at its landing points with a destination and checked as matching; F-15 pilot model confirmed.
- 2026-11-30, English build (local package `ParaSimNative-0.2.0-local.zip`, DCS 2.9.32.30490, second PC): `dcs.log` shows `native module (gui state): true OK paranative 0.2 (woCar::initAirDropCar)` and `mission API loaded, version 0.2.0`; `ParaSimNative_Test.miz` dropped 3 × 10 paratroopers (blue C-130, red An-26B, neutral C-130) over runway 31 at Batumi, all 30 landed (checked through dcs-bridge); F-15 pilot model confirmed; in-game messages in English (demo loaded, inbound, drop, group on the ground); English F10 menus ("ParaSimNative" and "ParaSimNative - my aircraft" in the TF-51D `Observer` groups); no ParaSimNative error in the log. The English translation of the deliverables is validated.
- 2026-11-30, version 0.3.0 (contract section 10, over Batumi, through dcs-bridge): `dcs.log` shows `paranative 0.3` and `version 0.3.0`; 3 demo AI groups of 10 rebuilt 10/10 under their names, temporary groups removed, group created without route; final unit names during the descent (carrier type for non-droppable types); CTLD-like mixed group (2 Soldier M4, Soldier M249, Soldier RPG, JTAC, 2B11 mortar, crew member `besidePrevious`) from an AI C-130 rebuilt with its real types, crew member 1.00 m from the mortar, signal received once by callback and once by event, result fields correct (twice, the second on a cleared field, confirmed visually by the user); `ready()` false with its reason when the native module is hidden, `dropGroup` refused without spawning anything.
- 2026-11-30, player aircraft: the same mixed group boarded into the player's UH-1H at Batumi (local test script `t17`, F10 menu) and dropped from 436 m AGL: paratroopers seen under canopy by the user, group rebuilt with its real types, crew member 0.99 m from the mortar, landed 6, lost 0, refused 0, descent 96 s.

## 3. Decisions

1. Native DCS only, without APIX (2026-11-30); APIX, the custom model (`FG_paratrooper`, `SetModelByName`) and the virtual-aircraft stick are set aside (the stick remains a local test tool).
2. The shipped API always drops from an aircraft; the engine drop itself has no carrier (`carrierId = 0`).
3. The paratrooper identity is the **country** id; the calling script maps country to coalition.
4. Only source code is on the remote; the CI builds the DLL and the package. Deliverables and commits are in English; shipped docs in English and French.
5. Decompilation output never goes to a remote; `tools/check_no_decompilation.ps1` runs in the CI.
6. 2026-11-30: ParaSim 0.3 follows the CTLD contract: original group mode, rebuild and signal by ParaSim, no route or task (`docs/INTEGRATION.md`).

## 4. Next steps

1. Publish the release `v0.3.0` (Actions > build > Run workflow, `release` ticked) (tested in game on 2026-11-30), and tell the CTLD session.
2. Optional: choose the infantry type per country (beyond the coalition default).
3. CTLD integration: only after discussing it with the user, through grill → PRD → issue.

## 5. Setup on a new PC

1. Install the mod: download the latest release (or the `rc` pre-release) and follow its README.
2. Build locally (optional): Visual Studio Build Tools (MSVC x64), then `tools\package.ps1 -Label local`.
3. Live tests (optional): dcs-bridge (VEAF) server, `Scripts\Hooks\DcsBridge_hook.lua` and `Scripts\dcs-bridge.lua` in Saved Games, and the local test client and scripts from `C:\Users\Moi\tools\parasim_recherche\outils\parasim_dev\` (`dcs_exec_veaf.py`, `tests\t13_stick_realiste.lua`, `tests\t14_groupe_compose.lua`). Copy that folder from the original PC: it is not in the repository.

## 6. Technical notes

- Lua states: the mission state can be sanitized; the "gui" state has `require` and is reached from the mission with `net.dostring_in('gui', code)`; hooks run in their own state.
- `woCar::initAirDropCar(uint carrierId, const wPosition3<float>&, const Vec3f&)` is called with `carrierId = 0`; `wPosition3<float>` is 0x40 bytes, position at +0x30. The engine object is found through `RegisterManager::instance` (edObjects.dll), vfunc +0x10(id), then +0x38.
- The descent rate (about 4.3 m/s) is set by the engine and is the same for every paratrooper; no exported function changes it.
- `Unit:inAir()` returns `false` during the native descent: use `onLanded`. The F10 menu only exists for a player flying an aircraft. `math.randomseed` does not exist in the DCS mission Lua. `Airbase:getRunways()[i].course` is minus the true heading.
