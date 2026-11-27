-- T02 : arme CH47_Marines larguée par un CH-47 IA (mod Ch47_Chinook) au-dessus de Batumi.
-- 1) journal de TOUS les events DCS ; 2) suivi indépendant (world.searchObjects) de chaque arme
--    CH47_Marines, pour savoir si les armes en vol sont bien signalées par des events.
-- Interroger : return PARASIM_T02.report()
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local ALT, SPEED = 1000, 40

local T = { t0 = timer.getTime(), events = {}, weapons = {}, order = {}, status = 'RUNNING' }
_G.PARASIM_T02 = T

-- noms des events (id -> nom)
local evName = {}
for k, v in pairs(world.event) do evName[v] = k end

local function wid(o) local ok, id = pcall(function() return o.id_ end) return ok and id or tostring(o) end
local function tname(o) local ok, n = pcall(function() return o:getTypeName() end) return ok and n or '?' end
local function now() return timer.getTime() - T.t0 end

local function track(o, source)
  local id = wid(o)
  local w = T.weapons[id]
  if not w then
    w = { id = id, type = tname(o), obj = o, samples = {}, seen_by = {}, events = {}, first = now() }
    T.weapons[id] = w
    T.order[#T.order + 1] = id
  end
  w.seen_by[source] = true
  return w
end

-- 1) journal des events
local H = {}
function H:onEvent(e)
  local rec = { t = now(), id = e.id, name = evName[e.id] or tostring(e.id) }
  if e.initiator then rec.ini = tname(e.initiator) end
  if e.weapon then
    rec.wpn = tname(e.weapon)
    local w = track(e.weapon, 'event')
    w.events[#w.events + 1] = rec.name .. '@' .. string.format('%.1f', rec.t)
  end
  if e.weapon_name then rec.wname = e.weapon_name end
  if e.target then rec.tgt = tname(e.target) end
  T.events[#T.events + 1] = rec
end
world.addEventHandler(H)
T.handler = H

-- 2) porteur : CH-47 IA en vol, 4 km à l'est de Batumi, cap ouest, tâche de bombardement sur Batumi
local start = { x = ab.x, y = ab.z + 4000 }
local grp = {
  name = 'ParaSim_T02_CH47', task = 'Ground Attack',
  route = { points = {
    { x = start.x, y = start.y, alt = G + ALT, alt_type = 'BARO', type = 'Turning Point', action = 'Turning Point',
      speed = SPEED, task = { id = 'ComboTask', params = { tasks = {
        { number = 1, auto = false, id = 'WrappedAction', enabled = true,
          params = { action = { id = 'Option', params = { name = 0, value = 0 } } } },   -- ROE : tir libre
        { number = 2, auto = false, id = 'Bombing', enabled = true, params = {
          point = { x = ab.x, y = ab.z }, weaponType = 1073741822, expend = 'All', attackQty = 1,
          groupAttack = false, altitudeEnabled = true, altitude = G + ALT, directionEnabled = false } },
      } } } },
    { x = ab.x, y = ab.z - 6000, alt = G + ALT, alt_type = 'BARO', type = 'Turning Point', action = 'Turning Point', speed = SPEED },
  } },
  units = { {
    name = 'ParaSim_T02_CH47_1', type = 'Ch47_Chinook', skill = 'Excellent',
    x = start.x, y = start.y, alt = G + ALT, alt_type = 'BARO', speed = SPEED, heading = math.rad(270),
    payload = { pylons = { [4] = { CLSID = '{CH47_Marines}' } }, fuel = 3000, flare = 0, chaff = 0, gun = 100 },
  } },
}
local ok, err = pcall(coalition.addGroup, country.id.USA, Group.Category.HELICOPTER, grp)
T.spawn = ok and 'OK' or ('ERREUR ' .. tostring(err))

-- 3) suivi indépendant de toutes les armes CH47_Marines (avec ou sans event)
local function step()
  world.searchObjects(Object.Category.WEAPON,
    { id = world.VolumeType.SPHERE, params = { point = { x = ab.x, y = G + ALT, z = ab.z }, radius = 20000 } },
    function(o) if tname(o):find('Marines') then track(o, 'scan') end return true end)
  for _, id in ipairs(T.order) do
    local w = T.weapons[id]
    if not w.gone then
      local alive = pcall(function() return w.obj:isExist() end) and w.obj:isExist()
      if alive then
        local p, v = w.obj:getPoint(), w.obj:getVelocity()
        local agl = p.y - land.getHeight({ x = p.x, y = p.z })
        local wind = atmosphere.getWind(p)
        w.samples[#w.samples + 1] = { t = now(), x = p.x, z = p.z, agl = agl, vx = v.x, vy = v.y, vz = v.z, wx = wind.x, wz = wind.z }
      else
        w.gone = now()
      end
    end
  end
  local u = Unit.getByName('ParaSim_T02_CH47_1')
  if u and u:isExist() then
    local p = u:getPoint()
    T.carrier = { t = now(), agl = p.y - land.getHeight({ x = p.x, y = p.z }), dz = p.z - ab.z, dx = p.x - ab.x,
                  ammo = (u:getAmmo() and #u:getAmmo() > 0) and u:getAmmo()[1].count or 0 }
  end
  if now() > 600 then T.status = 'TIMEOUT' world.removeEventHandler(H) return nil end
  return timer.getTime() + 0.5
end
timer.scheduleFunction(step, nil, timer.getTime() + 0.5)

function T.report()
  local out = { string.format('status=%s spawn=%s t=%.1f', T.status, T.spawn, now()) }
  if T.carrier then
    out[#out + 1] = string.format('porteur t=%.1f agl=%.0f dx=%.0f dz=%.0f munitions=%s', T.carrier.t, T.carrier.agl, T.carrier.dx, T.carrier.dz, tostring(T.carrier.ammo))
  end
  local cnt = {}
  for _, e in ipairs(T.events) do cnt[e.name] = (cnt[e.name] or 0) + 1 end
  local s = {} for k, v in pairs(cnt) do s[#s + 1] = k .. '=' .. v end
  out[#out + 1] = 'events: ' .. table.concat(s, ' ')
  for i = 1, math.min(#T.events, 12) do
    local e = T.events[i]
    out[#out + 1] = string.format('  ev t=%.1f %s ini=%s wpn=%s wname=%s tgt=%s', e.t, e.name, tostring(e.ini), tostring(e.wpn), tostring(e.wname), tostring(e.tgt))
  end
  local nEv, nScanOnly = 0, 0
  for _, id in ipairs(T.order) do
    local w = T.weapons[id]
    if w.seen_by.event then nEv = nEv + 1 elseif w.seen_by.scan then nScanOnly = nScanOnly + 1 end
  end
  out[#out + 1] = string.format('armes suivies=%d  (signalées par event=%d, vues seulement par scan=%d)', #T.order, nEv, nScanOnly)
  for i = 1, math.min(#T.order, 3) do
    local w = T.weapons[T.order[i]]
    local a, b = w.samples[1], w.samples[#w.samples]
    out[#out + 1] = string.format('  arme %s type=%s premier=%.1f disparue=%s events=[%s] n=%d', tostring(w.id), w.type, w.first, tostring(w.gone), table.concat(w.events, ','), #w.samples)
    for j = 1, #w.samples, 20 do
      local q = w.samples[j]
      out[#out + 1] = string.format('     t=%5.1f agl=%6.1f v=(%.1f,%.1f,%.1f) vent=(%.1f,%.1f)', q.t, q.agl, q.vx, q.vy, q.vz, q.wx, q.wz)
    end
    if b then out[#out + 1] = string.format('     DERNIER t=%.1f agl=%.1f vy=%.2f', b.t, b.agl, b.vy) end
  end
  return table.concat(out, '\n')
end

return 'T02 STARTED spawn=' .. T.spawn
