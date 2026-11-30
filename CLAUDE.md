# Instructions for Claude — ParaSim project (DCS World paratroopers)

## Standing user instructions (mandatory)

- **Always talk to the user in French**, without exception: messages, summaries, buttons, questions.
- **Deliverables in English**: code, comments, in-game and `dcs.log` messages, menus, names visible in missions, build scripts, CI, and **commit titles and messages**. Only the shipped documentation is in **English and French** (`README.md` / `README_fr.md`, `dist/README.md` / `dist/README_fr.md`).
- **Only the product is on the remote**: source code, examples, shipped docs, build tools, CI, and these two working files. Research material (tests, trial DLLs, report, notes) stays local, outside the repository: `C:\Users\Moi\tools\parasim_recherche\`.
- **Decompilation output is never committed or pushed** (see the global CLAUDE.md); `tools/check_no_decompilation.ps1` and the CI enforce it.
- **No MIST**: test missions and mods use the native DCS API only.
- **All test drops happen over Batumi** (Caucasus map).
- **Carrier**: the engine drop itself has no carrier (`carrierId = 0`). Since 2026-11-30, the shipped API always drops from an aircraft (AI or player), which only provides position, heading and speed. Drops without an aircraft (virtual aircraft) exist only in the local test tools.
- **Ground**: since 0.3 (CTLD contract, 2026-11-30), in original group mode ParaSim simulates the whole drop as if the original group always existed: final unit names during the descent, group rebuilt under its name with each unit at its own landing point, then a signal (callback and DCS event). ParaSim gives the rebuilt group no route and no task: orders after landing are up to the calling script. The contract is `docs/INTEGRATION.md`.
- **CTLD**: any CTLD work goes through the grill → PRD → issue workflow, and is discussed with the user **before** starting.
- Dev tools stay installed in DCS until the user asks to remove them: `Scripts\Hooks\DcsBridge_hook.lua` and `Scripts\dcs-bridge.lua` (dcs-bridge).

## To resume

Read, in order:
1. `SUITE_SESSION.md`: state, decisions, next steps;
2. `README.md`: repository layout, build, CI and releases;
3. if needed, the local research material: `C:\Users\Moi\tools\parasim_recherche\` (full technical report, tests, previous session notes) and the analysis method `C:\Users\Moi\tools\analyse\`.
