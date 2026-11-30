-- ParaSimNative: NATIVE paradrop of DCS infantry units (woCar::initAirDropCar), from an aircraft.
-- No weapon, no 3D model, no unit definition added: DCS's own infantry and stock descent model are used.
-- Required companion: Saved Games\<DCS>\Scripts\Hooks\ParaSimNative_hook.lua

declare_plugin("ParaSimNative", {
    installed        = true,
    state            = "installed",
    developerName    = _("ParaSim"),
    load_immediately = true,
    version          = "0.3.0",
    dirName          = current_mod_path,
    shortName        = "ParaSimNative",
    displayName      = "ParaSimNative",
    info             = _("Native paradrop of DCS infantry from an aircraft."),
})

plugin_done()
