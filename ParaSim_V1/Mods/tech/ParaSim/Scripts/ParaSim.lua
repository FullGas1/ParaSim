--[[
ParaSim — API de mission (environnement de script de mission, compatible DCS sanitisé)

Injecté automatiquement dans chaque mission par Scripts\Hooks\ParaSim_hook.lua.
Le module natif paraspawn.dll vit dans l'environnement « gui » (chargé par le hook) ;
on l'appelle par net.dostring_in('gui', ...), disponible même quand MissionScripting est sanitisé.

Utilisation (depuis une mission ou CTLD) :
  local id, err = ParaSim.drop('PARA_T10', {x=..., y=..., z=...}, {x=vx, y=vy, z=vz}, {
      country = country.id.FRANCE,       -- code pays DCS (country.id.*), facultatif
      onLanded = function(info)          -- info.id, info.point, info.time, info.typeName, info.country
      end })
La conversion pays -> coalition, et la création du soldat au sol, restent à la charge du script appelant.

Note technique : Weapon:getCountry() ne peut pas être fixé sans porteur (renvoie 99) ; le pays est donc
conservé par l'API et rendu dans info.country. En interne, l'API écrit aussi dans le champ moteur lu par
Weapon:getCoalition() la coalition du pays dans la mission, pour que l'objet en vol reste cohérent.
]]

ParaSim = ParaSim or {}
ParaSim.version = '0.3.0'
ParaSim.active = ParaSim.active or {}       -- id -> suivi en cours
ParaSim.TRACK_STEP = 0.5                    -- s entre deux échantillons de suivi

local function log(msg) env.info('[ParaSim] ' .. tostring(msg)) end

-- appel du module natif dans l'environnement gui ; renvoie ok, id, message
-- coal : valeur écrite dans le champ moteur lu par Weapon:getCoalition() (-1 = défaut moteur, neutre)
local function native_spawn(resName, p, v, coal)
  local code = string.format(
    "if not paraspawn then return 'ERR|0|module paraspawn absent (hook ParaSim non chargé ?)' end " ..
    "local ok, m, id = paraspawn.spawn(%q, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f, %d) " ..
    "return (ok and 'OK' or 'ERR') .. '|' .. tostring(id or 0) .. '|' .. tostring(m)",
    resName, p.x, p.y, p.z, v.x, v.y, v.z, coal or -1)
  local okCall, res = pcall(net.dostring_in, 'gui', code)
  if not okCall then return false, 0, 'net.dostring_in indisponible : ' .. tostring(res) end
  local status, id, msg = tostring(res):match('^(%u+)|(%d+)|(.*)$')
  if not status then return false, 0, 'réponse inattendue : ' .. tostring(res) end
  return status == 'OK', tonumber(id), msg
end

-- retrouve l'objet arme créé à partir de son id natif
-- (constat T05 : juste après la création, l'objet n'est pas toujours encore indexé par searchObjects)
local function find_weapon(id, p, radius)
  local found
  world.searchObjects(Object.Category.WEAPON,
    { id = world.VolumeType.SPHERE, params = { point = p, radius = radius or 200 } },
    function(o) if o.id_ == id then found = o return false end return true end)
  return found
end
ParaSim.FIND_TIMEOUT = 3.0                  -- s pendant lesquels on recherche l'objet après création

-- largue un parachutiste ; weapon = nom court ('PARA_T10') ou complet ('weapons.bombs.PARA_T10')
function ParaSim.drop(weapon, point, velocity, opts)
  opts = opts or {}
  velocity = velocity or { x = 0, y = 0, z = 0 }
  local resName = weapon:find('%.') and weapon or ('weapons.bombs.' .. weapon)

  -- pays -> coalition interne (cohérence de l'objet en vol uniquement)
  local engineCoal = -1
  if opts.country ~= nil then
    -- coalition.getCountryCoalition ne signale pas un code inconnu (test T07c) : on vérifie dans country.id
    local known = false
    for _, v in pairs(country.id) do if v == opts.country then known = true break end end
    if not known then return nil, 'code pays inconnu : ' .. tostring(opts.country) end
    local okC, side = pcall(coalition.getCountryCoalition, opts.country)
    if not okC or side == nil then return nil, 'pays inconnu dans la mission : ' .. tostring(opts.country) end
    engineCoal = side
  end

  local ok, id, msg = native_spawn(resName, point, velocity, engineCoal)
  if not ok then log('drop KO : ' .. msg) return nil, msg end

  local obj = find_weapon(id, point)
  local rec = { id = id, typeName = resName, obj = obj, last = point, t0 = timer.getTime(), onLanded = opts.onLanded,
                country = opts.country }
  ParaSim.active[id] = rec
  log(string.format('drop OK id=%d pays=%s %s', id, tostring(opts.country), msg))

  -- suivi jusqu'à disparition (aucun event n'est émis à l'impact)
  timer.scheduleFunction(function(_, t)
    local o = rec.obj
    if not o then
      -- objet pas encore retrouvé : on le cherche autour de la position estimée
      local dt = timer.getTime() - rec.t0
      local est = { x = point.x + velocity.x * dt, y = point.y + velocity.y * dt - 10 * dt, z = point.z + velocity.z * dt }
      o = find_weapon(id, est, 300 + 50 * dt)
      rec.obj = o
      if not o then
        if dt < ParaSim.FIND_TIMEOUT then return t + ParaSim.TRACK_STEP end
        ParaSim.active[id] = nil
        log(string.format('id=%d : objet introuvable après %.1f s, suivi abandonné', id, dt))
        return nil
      end
    end
    if o:isExist() then
      rec.last = o:getPoint()
      return t + ParaSim.TRACK_STEP
    end
    ParaSim.active[id] = nil
    local info = { id = id, typeName = resName, point = rec.last, time = timer.getTime() - rec.t0,
                   country = rec.country }
    log(string.format('atterrissage id=%d pays=%s après %.1f s en x=%.0f z=%.0f', id, tostring(rec.country), info.time, rec.last.x, rec.last.z))
    if rec.onLanded then
      local okCb, err = pcall(rec.onLanded, info)
      if not okCb then log('onLanded : ' .. tostring(err)) end
    end
    return nil
  end, nil, timer.getTime() + ParaSim.TRACK_STEP)

  return id
end

log('API de mission chargée, version ' .. ParaSim.version)
