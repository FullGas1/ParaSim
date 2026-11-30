-- ParaSimNative : parachutage NATIF d'unitÃ©s d'infanterie DCS (woCar::initAirDropCar), sans porteur.
-- Mod indÃ©pendant de ParaSim : aucune arme, aucun modÃ¨le 3D (on utilise l'infanterie d'origine de DCS).
-- ComplÃ©ment obligatoire : Saved Games\<DCS>\Scripts\Hooks\ParaSimNative_hook.lua

declare_plugin("ParaSimNative", {
    installed        = true,
    state            = "installed",
    developerName    = _("ParaSim"),
    load_immediately = true,
    version          = "0.2.0",
    dirName          = current_mod_path,
    shortName        = "ParaSimNative",
    displayName      = "ParaSimNative",
    info             = _("Parachutage natif d'infanterie DCS, sans porteur."),
})

plugin_done()
