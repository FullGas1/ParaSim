-- ParaSimMod : visuel « fantassin sous voile » pour le parachutage natif d'infanterie (ParaSimNative / APIX).
-- Dossier : Saved Games\<DCS>\Mods\tech\ParaSimMod
--   Shapes\FG_paratrooper.edm    soldat, voile et suspentes dans un seul modèle, Y vers le haut, séquence de
--                                parachutage sur l'argument 3 (même convention que Bazar\World\Shapes\pilot_f15_00.edm ;
--                                le moteur pose 0,261 pendant la descente)
--   Textures\FG_paratrooper.zip  textures du soldat ; la voile utilise la texture standard pilot_f15_parachute (f-15.zip)
--
-- Le mod ne fait que rendre le modèle disponible. Le module natif l'applique à l'unité parachutée
-- (viObjectShape::SetModelByName juste après woCar::initAirDropCar) : voir SUITE_SESSION.md, test H3.
-- Sans ce mod, un client voit le modèle « pilote » standard de DCS : aucune désynchronisation.
--
-- Environnement des mods : ni pcall ni print (constaté le 29/11/2026).

declare_plugin("ParaSimMod", {
    installed        = true,
    state            = "installed",
    developerName    = _("ParaSim"),
    load_immediately = true,
    version          = "0.2.0",
    dirName          = current_mod_path,
    shortName        = "ParaSimMod",
    displayName      = "ParaSimMod",
    info             = _("Visuel de fantassin sous voile pour le parachutage natif d'infanterie."),
})

mount_vfs_model_path   (current_mod_path .. "/Shapes")
mount_vfs_texture_path (current_mod_path .. "/Textures/FG_paratrooper.zip")

plugin_done()
