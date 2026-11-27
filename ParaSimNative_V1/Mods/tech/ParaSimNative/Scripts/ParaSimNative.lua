--[[
ParaSimNative — API de mission (compatible DCS sanitisé)

Parachute une VRAIE unité d'infanterie DCS (ex. 'Soldier M4', 'Infantry AK', 'Paratrooper AKS-74')
grâce au mécanisme natif du moteur (woCar::initAirDropCar), sans porteur. À l'atterrissage, l'unité
reste une unité au sol normale : aucun remplacement n'est nécessaire.

Injecté dans chaque mission par Scripts\Hooks\ParaSimNative_hook.lua ; le module natif paranative.dll
est chargé dans l'état « gui » et appelé par net.dostring_in('gui', ...).

Utilisation :
  local unitName, err = ParaSimNative.drop('Soldier M4', country.id.USA, {x=..., y=..., z=...}, {x=vx, y=vy, z=vz}, {
      onLanded = function(info) end })   -- info.unitName, info.groupName, info.point, info.time, info.country
]]

ParaSimNative = ParaSimNative or {}
ParaSimNative.version = '0.1.0'
ParaSimNative.TRACK_STEP = 0.5
local counter = 0

local function log(msg) env.info('[ParaSimNative] ' .. tostring(msg)) end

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
    units = { { name = uName, type = unitType, x = point.x, y = point.z, heading = 0, skill = 'Average' } },
  })
  if not okAdd then return nil, 'création de l\'unité impossible : ' .. tostring(err) end
  local unit = Unit.getByName(uName)
  if not unit then return nil, 'unité introuvable après création' end

  local okDrop, msg = native_airdrop(objectId(unit), point, velocity)
  if not okDrop then
    log('drop KO : ' .. msg)
    return nil, msg
  end
  log(string.format('drop OK %s (%s, pays %s) : %s', uName, unitType, tostring(countryId), msg))

  -- suivi : atterri quand l'unité est au sol (moins de 1,5 m) et ne descend plus
  local t0 = timer.getTime()
  timer.scheduleFunction(function(_, t)
    local u = Unit.getByName(uName)
    if not u or not u:isExist() then log(uName .. ' : unité disparue pendant la descente') return nil end
    local p, v = u:getPoint(), u:getVelocity()
    local agl = p.y - land.getHeight({ x = p.x, y = p.z })
    if agl < 1.5 and math.abs(v.y) < 0.5 then
      local info = { unitName = uName, groupName = gName, point = p, time = timer.getTime() - t0, country = countryId }
      log(string.format('atterrissage %s après %.1f s', uName, info.time))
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

log('API de mission chargée, version ' .. ParaSimNative.version)
