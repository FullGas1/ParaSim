-- ParaSim : simulation de parachutistes pour DCS World (mod gratuit)
-- Dossier : Saved Games\<DCS>\Mods\tech\ParaSim
-- Complément obligatoire : Saved Games\<DCS>\Scripts\Hooks\ParaSim_hook.lua (charge bin\paraspawn.dll)

declare_plugin("ParaSim", {
    installed        = true,
    state            = "installed",
    developerName    = _("ParaSim"),
    load_immediately = true,
    version          = "1.0.0",
    dirName          = current_mod_path,
    shortName        = "ParaSim",
    displayName      = "ParaSim",
    info             = _("Parachutistes largables n'importe où, avec ou sans porteur."),
})

-- modèles et textures
mount_vfs_model_path   (current_mod_path .. "/Shapes")
mount_vfs_texture_path (current_mod_path .. "/Textures/PARA_T10.zip")

-- armes « parachutiste »
dofile(current_mod_path .. "/Database/para_weapons.lua")

plugin_done()
