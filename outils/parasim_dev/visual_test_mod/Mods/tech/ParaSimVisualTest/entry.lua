-- ParaSimVisualTest — OUTIL DE TEST (hypothèse H1') : modifier visual.parachute AU CHARGEMENT de DCS.
-- Passe 'JTAC' de 19 (pilote F-15) à 261 (pilote WWII) avant que le moteur ne lise les descripteurs d'unités.
-- Test : relancer DCS, larguer un JTAC ; pilote WWII = H1' validée. Retirer ce dossier après le test.

local TARGET, NEWVAL = 'JTAC', 261

local function tlog(msg)
  msg = '[ParaSimVisualTest] ' .. tostring(msg)
  if log and log.write then pcall(log.write, 'ParaSimVisualTest', log.INFO, msg) else print(msg) end
end

local function patch(u, origin)
  if type(u) == 'table' and u.type == TARGET and type(u.visual) == 'table' then
    local old = u.visual.parachute
    u.visual.parachute = NEWVAL
    tlog(string.format('%s : visual.parachute %s -> %s (%s)', TARGET, tostring(old), tostring(NEWVAL), origin))
    return true
  end
end

-- 1) type déjà enregistré dans la base ?
local done = false
if db and db.Units and db.Units.Cars and db.Units.Cars.Car then
  for _, u in ipairs(db.Units.Cars.Car) do
    if patch(u, 'db.Units.Cars.Car') then done = true end
  end
else
  tlog('db.Units.Cars.Car absent au chargement du mod')
end

-- 2) sinon, intercepter son enregistrement ultérieur
if not done then
  if type(add_surface_unit) == 'function' then
    local orig = add_surface_unit
    add_surface_unit = function(u, ...)
      patch(u, 'add_surface_unit')
      return orig(u, ...)
    end
    tlog(TARGET .. ' pas encore défini : add_surface_unit intercepté')
  else
    tlog('ÉCHEC : ' .. TARGET .. ' introuvable et add_surface_unit absent')
  end
end

declare_plugin("ParaSimVisualTest", {
    installed        = true,
    state            = "installed",
    developerName    = _("ParaSim"),
    load_immediately = true,
    version          = "0.0.1",
    dirName          = current_mod_path,
    shortName        = "ParaSimVisualTest",
    displayName      = "ParaSimVisualTest",
    info             = _("Test H1' : visual.parachute modifié au chargement."),
})

plugin_done()
