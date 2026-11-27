-- ParaSim : armes « parachutiste »
-- Nom moteur (spawnWeaponByUniqueResourceName) : "weapons.bombs.<name>" (sensible à la casse)
--
-- V0.2 (2026-11-27, validé en jeu test T06 : 4,99 m/s équivalent niveau de la mer) : modèle physique de parachute de la classe wAmmunition_viHeavyObject
-- (schéma bomb-light-2), le même que la fusée LUU-2B de DCS.
-- Loi vérifiée sur la LUU-2B (test T01) : traînée voile = 1/2 rho V^2 * chute_Cx * pi * chute_diam^2 / 4
--   LUU-2B : 13,6 kg, diam 1,31, Cx 26  -> 2,60 m/s calculés, 2,6 m/s mesurés (~900 m d'altitude).
--
-- Calibration parachutiste (voile ronde type T-10, ouverture automatique) :
--   masse suspendue 130 kg, cible 5 m/s au niveau de la mer (consigne auteur du 2026-11-27)
--   Cx*A = 2 m g / (rho V^2) = 2*130*9,81 / (1,225*5^2) = 83,3 m^2
--   diam 7,5 m -> A = 44,2 m^2 -> chute_Cx = 1,89
-- chute_cut_time très grand : la voile ne se détache jamais avant le sol (la LUU-2B la coupe à 243 s).
-- wind_sigma = 0 : pas de rafales aléatoires (dispersion constatée au test T05 avec wind_sigma = 50).

local function parachutist(t)
    local m = t.mass
    return {
        category       = CAT_BOMBS,
        name           = t.name,
        model          = "PARA_T10",
        user_name      = t.user_name,
        display_name_short = _("para"),
        wsTypeOfWeapon = { wsType_Weapon, wsType_Bomb, wsType_Bomb_Lighter, WSTYPE_PLACEHOLDER },
        class_name     = "wAmmunition_viHeavyObject",
        scheme         = "bomb-light-2",
        type           = 2,
        mass           = m,
        hMin           = 100,
        hMax           = 7000,
        VyHold         = -10,
        Ag             = -5,
        Reflection     = 0.05,

        fm = {
            mass            = m,
            caliber         = 0.5,              -- corps en chute libre avant ouverture
            cx_coeff        = { 1, 0.39, 0.38, 0.236, 1.31 },
            L               = 1.8,
            I               = 1 / 12 * m * 1.8 ^ 2,
            Ma              = 0.68,
            Mw              = 5.60,
            chute_diam      = t.chute_diam,
            chute_Cx        = t.chute_Cx,
            chute_open_time = 4,                -- ouverture automatique (s)
            chute_cut_time  = 3600,             -- jamais de largage de voile en vol
            chute_Ma        = 5,
            chute_Mw        = 20,
            chute_Kmx       = 1,
            wind_sigma      = 0,
        },

        light = {                               -- obligatoire pour le schéma ; jamais allumé
            start_time         = 7200,
            duration           = 1,
            light_position     = { 0, 0, 0 },
            light_color        = { 0, 0, 0 },
            light_attenuation  = 1,
            smoke_position     = { 0, 0, 0 },
            smoke_color        = { 1, 1, 1 },
            smoke_transparency = 0,
            smoke_width        = 0,
        },

        anim_constraints = {
            main_chute_min_arg_val = 0.4,
            lead_chute_min_arg_val = 0,
        },
        anim_constraints_check_delay = { delay_par = 4 },
        lead_chute_draw_arg_anim = { K_t = 1 },

        shape_table_data = {
            {
                file     = "PARA_T10",
                username = t.user_name,
                index    = WSTYPE_PLACEHOLDER,
            },
        },

        targeting_data = { char_time = 30 },
    }
end

-- arme de production
PARA_T10 = parachutist({
    name = "PARA_T10", user_name = _("ParaSim - parachutiste T-10"),
    mass = 130, chute_diam = 7.5, chute_Cx = 1.89,          -- 5 m/s au niveau de la mer
})
declare_weapon(PARA_T10)


-- chargement pour un éventuel porteur (non requis pour le largage sans porteur)
declare_loadout({
    category    = CAT_BOMBS,
    CLSID       = "{PARASIM_PARA_T10}",
    attribute   = PARA_T10.wsTypeOfWeapon,
    Count       = 1,
    Cx_pil      = 0.0001,
    Picture     = "mk82.png",
    displayName = PARA_T10.user_name,
    Weight      = PARA_T10.mass,
    Elements    = { { ShapeName = PARA_T10.model } },
})
