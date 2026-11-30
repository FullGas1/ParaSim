--[[
ParaSimNative 0.2 — API de mission (compatible DCS sanitisé, sans MIST, sans APIX)

Parachute de VRAIES unités d'infanterie DCS grâce au mécanisme natif du moteur (woCar::initAirDropCar,
Transport.dll). Le moteur largue sans porteur : l'appareil ne sert qu'à fournir la position, le cap et la vitesse.
Pendant la descente, DCS affiche son modèle d'origine de pilote sous voile ; à l'atterrissage, l'unité redevient
une unité au sol normale (pays et coalition corrects). La suite au sol est gérée par le script appelant.

Visuel : les types dont la valeur d'origine visual.parachute vaut 19 descendent sous le modèle du PILOTE F-15
(voile blanche et orange) sur toutes les machines, sans rien installer chez les clients :
    'Soldier M4', 'JTAC', 'Paratrooper RPG-16'   (ParaSimNative.F15_TYPES)
Les autres types largables ('Infantry AK', 'Paratrooper AKS-74'…) descendent sous le modèle du pilote Su-27.

Injecté dans chaque mission par Scripts\Hooks\ParaSimNative_hook.lua ; le module natif paranative.dll
est chargé dans l'état « gui » et appelé par net.dostring_in('gui', ...).

Utilisation :
  -- largage d'un groupe d'infanterie depuis un appareil (IA ou joueur)
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {
      units     = { 'Soldier M4', 'Soldier M249', { type = '2B11 mortar', name = 'Mortier 1' } },
                                                         -- noms de types ou tables { type = ... } (champs libres
                                                         -- conservés) ; ou : unitType = 'Soldier M4', count = 10
      countryId = country.id.USA,                        -- facultatif : pays de l'appareil par défaut
  }, {
      onLanded      = function(info) end,       -- chaque parachutiste posé (voir ci-dessous)
      onGroupLanded = function(landed, n) end,  -- tous posés ou perdus : landed[i] = info de l'unité n° i (nil si perdue)
      -- tout réglage de ParaSimNative.GROUP_DEFAULTS peut être passé ici
  })
  -- info : index (n° dans units), unitType (type demandé), droppedType (type réellement parachuté),
  --        troop (entrée d'origine de units), unitName, groupName, point (point d'atterrissage), time, country
  -- Un type que le moteur ne sait pas parachuter (ex. 'Soldier M249', '2B11 mortar') descend sous un porteur de
  -- voile (GROUP_DEFAULTS.carrierType, 'Soldier M4') ; le script appelant recrée ensuite l'unité réelle.
  drop:cancel()    -- annule les sorties pas encore faites
  drop:destroy()   -- annule et supprime les parachutistes déjà largués

  -- un parachutiste seul, au point et à la vitesse voulus (sans appareil)
  local unitName, err = ParaSimNative.drop('Soldier M4', country.id.USA, {x=..., y=..., z=...}, {x=vx, y=vy, z=vz},
      { onLanded = function(info) end, heading = 0 })
]]

ParaSimNative = ParaSimNative or {}
ParaSimNative.version = '0.2.0'
ParaSimNative.TRACK_STEP = 0.5
local counter = 0

-- types dont le modèle d'origine de descente est le pilote F-15 (visual.parachute = 19)
ParaSimNative.F15_TYPES = { ['Soldier M4'] = true, ['JTAC'] = true, ['Paratrooper RPG-16'] = true }

-- écarts aléatoires appliqués à chaque sortie, par rapport à l'état de l'appareil à cet instant
ParaSimNative.GROUP_DEFAULTS = {
  count       = 10,    -- si troops.units n'est pas fourni
  delay       = 0.5,   -- délai avant la première sortie (s)
  gapMin      = 0.55,  -- intervalle entre deux sorties (s), tiré à chaque sortie
  gapMax      = 1.0,
  doors       = 2,     -- 1 ou 2 portes (alternance gauche / droite)
  latMin      = 3,     -- écart à l'axe de l'appareil (m)
  latMax      = 8,
  vlatMin     = 1,     -- impulsion de sortie vers l'extérieur (m/s)
  vlatMax     = 2,
  dropMax     = 15,    -- altitude de sortie : de 0 à 15 m SOUS l'appareil
  speedJitter = 5,     -- ± m/s sur la vitesse dans l'axe
  headingJitter = 6,   -- ± degrés sur la direction de la vitesse de sortie
  vyMin       = -3,    -- vitesse verticale ajoutée à celle de l'appareil (m/s)
  vyMax       = 0,
  carrierType = 'Soldier M4',  -- porteur de voile pour les types que le moteur ne sait pas parachuter
}

local function log(msg) env.info('[ParaSimNative] ' .. tostring(msg)) end
local function rnd(a, b) return a + math.random() * (b - a) end

local function native_airdrop(objId, p, v)
  local code = string.format(
    "if not paranative then return 'ERR|module paranative absent (hook ParaSimNative non chargé ?)' end " ..
    "local ok, m = paranative.airdrop(%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f) " ..
    "return (ok and 'OK' or 'ERR') .. '|' .. tostring(m)", objId, p.x, p.y, p.z, v.x, v.y, v.z)
  local okCall, res = pcall(net.dostring_in, 'gui', code)
  if not okCall then return false, 'net.dostring_in indisponible : ' .. tostring(res) end
  local st, msg = tostring(res):match('^(%u+)|(.*)$')
  return st == 'OK', msg or tostring(res)
end

local function objectId(unit)
  if unit.getObjectID then local ok, id = pcall(unit.getObjectID, unit) if ok and id then return id end end
  return unit.id_
end

-- le moteur sait-il parachuter ce type ? (valeur visual.parachute non nulle dans la base d'unités)
local droppableCache = {}
function ParaSimNative.isDroppable(unitType)
  if droppableCache[unitType] == nil then
    local ok, r = pcall(net.dostring_in, 'gui', string.format(
      "for _, u in ipairs(db.Units.Cars.Car) do if u.type == %q then " ..
      "return tostring(u.visual and u.visual.parachute or 0) end end return '0'", unitType))
    droppableCache[unitType] = ok and (tonumber(r) or 0) ~= 0
  end
  return droppableCache[unitType]
end

-- type d'infanterie par défaut : un type « pilote F-15 », russe pour la coalition rouge
function ParaSimNative.defaultType(countryId)
  if coalition.getCountryCoalition(countryId) == coalition.side.RED then return 'Paratrooper RPG-16' end
  return 'Soldier M4'
end

-- crée l'unité au sol sous le point de largage, puis la parachute nativement
function ParaSimNative.drop(unitType, countryId, point, velocity, opts)
  opts = opts or {}
  velocity = velocity or { x = 0, y = 0, z = 0 }
  counter = counter + 1
  local gName = opts.groupName or string.format('ParaSimNative_%d_%d', math.floor(timer.getTime()), counter)
  local uName = gName .. '_1'
  local okAdd, err = pcall(coalition.addGroup, countryId, Group.Category.GROUND, {
    name = gName, task = 'Ground Nothing',
    route = { points = { { x = point.x, y = point.z, type = 'Turning Point', action = 'Off Road', speed = 0 } } },
    units = { { name = uName, type = unitType, x = point.x, y = point.z, heading = opts.heading or 0, skill = 'Average' } },
  })
  if not okAdd then return nil, 'création de l\'unité impossible : ' .. tostring(err) end
  local unit = Unit.getByName(uName)
  if not unit then return nil, 'unité introuvable après création' end

  local okDrop, msg = native_airdrop(objectId(unit), point, velocity)
  if not okDrop then
    log('drop KO : ' .. msg)
    pcall(function() Group.getByName(gName):destroy() end)
    return nil, msg
  end

  -- suivi : atterri quand l'unité est au sol (moins de 1,5 m) et ne descend plus
  local t0 = timer.getTime()
  timer.scheduleFunction(function(_, t)
    local u = Unit.getByName(uName)
    if not u or not u:isExist() then
      if opts.onLost then pcall(opts.onLost, uName) end
      return nil
    end
    local p, v = u:getPoint(), u:getVelocity()
    local agl = p.y - land.getHeight({ x = p.x, y = p.z })
    if agl < 1.5 and math.abs(v.y) < 0.5 then
      local info = { unitName = uName, groupName = gName, point = p, time = timer.getTime() - t0, country = countryId }
      if opts.onLanded then
        local okCb, e = pcall(opts.onLanded, info)
        if not okCb then log('onLanded : ' .. tostring(e)) end
      end
      return nil
    end
    if timer.getTime() - t0 > 1800 then log(uName .. ' : suivi abandonné (30 min)') return nil end
    return t + ParaSimNative.TRACK_STEP
  end, nil, timer.getTime() + ParaSimNative.TRACK_STEP)
  return uName
end

-- ---------------------------------------------------------------------------------------------------------
-- Largage d'un groupe depuis un appareil
-- ---------------------------------------------------------------------------------------------------------
local GroupDrop = {}
GroupDrop.__index = GroupDrop

function GroupDrop:cancel()
  for _, id in pairs(self.timers) do pcall(timer.removeFunction, id) end
  self.timers = {}
  self.cancelled = true
end

function GroupDrop:destroy()
  self:cancel()
  for _, uName in ipairs(self.units) do
    local g = Group.getByName((uName:gsub('_1$', '')))
    if g then pcall(g.destroy, g) end
  end
end

-- position, vitesse et direction de vol de l'appareil au moment de la sortie
local function transporterState(name)
  local obj = Unit.getByName(name)
  if not obj or not obj:isExist() then return nil end
  local p, v = obj:getPoint(), obj:getVelocity()
  local hv = math.sqrt(v.x * v.x + v.z * v.z)
  local dirx, dirz
  if hv > 1 then dirx, dirz = v.x / hv, v.z / hv
  else local pos = obj:getPosition() dirx, dirz = pos.x.x, pos.x.z end
  return obj, p, v, dirx, dirz
end

function ParaSimNative.dropGroup(transporterObjectName, troops, opts)
  troops, opts = troops or {}, opts or {}
  local s = {}
  for k, v in pairs(ParaSimNative.GROUP_DEFAULTS) do s[k] = v end
  for k, v in pairs(opts) do s[k] = v end

  local obj = transporterState(transporterObjectName)
  if not obj then return nil, 'appareil introuvable : ' .. tostring(transporterObjectName) end
  local countryId = troops.countryId or obj:getCountry()
  local list = troops.units
  if not list then
    list = {}
    for i = 1, troops.count or s.count do list[i] = troops.unitType or ParaSimNative.defaultType(countryId) end
  end
  local n = #list
  if n == 0 then return nil, 'aucun parachutiste' end

  counter = counter + 1
  local prefix = opts.groupPrefix or string.format('ParaSimNative_G%d_%d', math.floor(timer.getTime()), counter)
  local drop = setmetatable({ units = {}, timers = {}, cancelled = false, prefix = prefix, landed = {}, count = n }, GroupDrop)
  local finished = 0
  local function oneFinished()
    finished = finished + 1
    if finished == n and s.onGroupLanded then
      local okCb, e = pcall(s.onGroupLanded, drop.landed, n)
      if not okCb then log('onGroupLanded : ' .. tostring(e)) end
    end
  end

  local t = s.delay
  for i = 1, n do
    local id = timer.scheduleFunction(function()
      drop.timers[i] = nil
      if drop.cancelled then return nil end
      local tr, tp, tv, dirx, dirz = transporterState(transporterObjectName)
      if not tr then
        log(prefix .. ' : appareil ' .. tostring(transporterObjectName) .. ' disparu, sorties restantes annulées')
        drop:cancel()
        for _ = i, n do oneFinished() end
        return nil
      end
      -- porte (gauche / droite en alternance), écart à l'axe, altitude vers le bas uniquement
      local side = (s.doors >= 2) and ((i % 2 == 1) and -1 or 1) or 1
      local px, pz = -dirz, dirx
      local lat = side * rnd(s.latMin, s.latMax)
      local p = { x = tp.x + px * lat, y = tp.y - rnd(0, s.dropMax), z = tp.z + pz * lat }
      -- vitesse de l'appareil, tournée de ±headingJitter, ± speedJitter dans l'axe, impulsion latérale et verticale
      local hv = math.sqrt(tv.x * tv.x + tv.z * tv.z) + rnd(-s.speedJitter, s.speedJitter)
      local a = math.atan2(dirz, dirx) + math.rad(rnd(-s.headingJitter, s.headingJitter))
      local vlat = side * rnd(s.vlatMin, s.vlatMax)
      local v = { x = math.cos(a) * hv + px * vlat, y = tv.y + rnd(s.vyMin, s.vyMax), z = math.sin(a) * hv + pz * vlat }

      -- type de l'unité ; un type que le moteur ne sait pas parachuter descend sous un porteur de voile
      local entry = list[i]
      local unitType = type(entry) == 'table' and entry.type or entry
      local dropType = ParaSimNative.isDroppable(unitType) and unitType or s.carrierType

      local uName, err = ParaSimNative.drop(dropType, countryId, p, v, {
        groupName = string.format('%s_%02d', prefix, i), heading = a,
        onLanded = function(info)
          info.index, info.unitType, info.droppedType, info.troop = i, unitType, dropType, entry
          drop.landed[i] = info
          if s.onLanded then pcall(s.onLanded, info) end
          oneFinished()
        end,
        onLost = function() oneFinished() end,
      })
      if uName then
        drop.units[#drop.units + 1] = uName
        if s.onExit then pcall(s.onExit, i, uName) end
      else
        log(string.format('%s : sortie %d refusée : %s', prefix, i, tostring(err)))
        oneFinished()
      end
      return nil
    end, nil, timer.getTime() + t)
    drop.timers[i] = id
    t = t + rnd(s.gapMin, s.gapMax)
  end
  log(string.format('groupe %s : %d parachutistes depuis %s', prefix, n, tostring(transporterObjectName)))
  return drop
end

log('API de mission chargée, version ' .. ParaSimNative.version)
