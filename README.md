> **⚠️ ParaSimNative has moved.** This repository is archived and receives no more versions.
> The mod is now maintained in the maintainer's workshop and published, with its installation steps, its latest download
> and its integration contract, on its own page: **<https://github.com/FullGas1/DCS-mods/tree/main/ParaSimNative>**.
> Older releases stay readable here.

# ParaSim — native paratrooper drops for DCS World

*Version française : [README_fr.md](README_fr.md).*

This repository holds the **source code** of **ParaSimNative**, a DCS World mod that drops groups of real DCS infantry units by parachute from an aircraft (AI or player), using only DCS's built-in paradrop mechanism. During the descent, DCS shows its stock F-15 pilot under canopy model; once on the ground, each paratrooper is a normal infantry unit.

**To install and use the mod**, download the latest release from the [Releases](../../releases) page and follow its `README.md` (English) or `README_fr.md` (French): the same files as [dist/README.md](dist/README.md) and [dist/README_fr.md](dist/README_fr.md).

## Repository layout

| Path | Content |
|---|---|
| `src/native/paranative.cpp` | native Lua module (`paranative.dll`) calling the DCS function `woCar::initAirDropCar` |
| `src/mod/` | files installed into `Saved Games\DCS...\`: `Mods\tech\ParaSimNative\` (mod declaration, mission API) and `Scripts\Hooks\ParaSimNative_hook.lua` |
| `src/missions/` | demo script and demo mission template |
| `examples/` | example calling script (boarding, drop, regrouping, check) |
| `dist/` | README files shipped in the package |
| `docs/INTEGRATION.md` | integration contract for calling scripts (CTLD, other frameworks) |
| `tools/package.ps1` | builds `paranative.dll` and the distribution zip |
| `tools/check_no_decompilation.ps1` | fails if a tracked file contains decompiler output |
| `.github/workflows/build.yml` | CI |

Only source code is tracked: the DLL and the zip are built by the CI.

## Build locally

Requires Visual Studio Build Tools (MSVC x64) on Windows:

```powershell
powershell -ExecutionPolicy Bypass -File tools\package.ps1 -Label local
```

The package is written to `build\ParaSimNative-<version>-local.zip`. The version is read from `ParaSimNative.version` in `src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua`.

## CI and releases

- **Every push and pull request**: decompilation check, build, package uploaded as a build artifact.
- **Every push to `main`**: the rolling pre-release **`rc`** is replaced with the new build.
- **Manual release**: Actions > build > Run workflow with `release` ticked publishes **`v<version>`**. It is refused if that version already exists: bump `ParaSimNative.version` first.

## Rules

- All deliverables (code, comments, in-game and log messages, commit messages) are in English; the shipped documentation is in English and French.
- Decompilation output is never committed: only original code and conclusions written in our own words. The CI enforces it.
