-- T03c : CH47_Marines créé SANS PORTEUR par paraspawn (spawnWeaponByUniqueResourceName)
-- 1 000 m au-dessus de Batumi, vitesse initiale 40 m/s vers l'ouest (vz = -40).
-- Journal de tous les events + suivi indépendant (world.searchObjects).
-- Interroger : return PARASIM_T03.report()
local ok, ps = pcall(require, 'paraspawn')
if not ok then return 'require KO: ' .. tostring(ps) end

local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local P = { x = ab.x, y = G + 1000, z = ab.z }
local V = { x = 0, y = 0, z = -40 }
local NAME = 'weapons.bombs.CH47_Marines'

local T = { t0 = timer.getTime(), events = {}, weapons = {}, order = {}, status = 'RUNNING' }
_G.PARASIM_T03 = T
local evName = {} for k, v in pairs(world.event) do evName[v] = k end
local function now() return timer.getTime() - T.t0 end
local function tname(o) local ok2, n = pcall(function() return o:getTypeName() end) return ok2 and n or '?' end
local function wid(o) local ok2, i = pcall(function() return o.id_ end) return ok2 and i or tostring(o) end

local function track(o, source)
  local id = wid(o)
  local w = T.weapons[id]
  if not w then
    w = { id = id, type = tname(o), obj = o, samples = {}, seen_by = {}, events = {}, first = now() }
    T.weapons[id] = w; T.order[#T.order + 1] = id
  end
  w.seen_by[source] = true
  return w
end

local H = {}
function H:onEvent(e)
  local rec = { t = now(), name = evName[e.id] or tostring(e.id) }
  if e.initiator then rec.ini = tname(e.initiator) end
  if e.weapon then rec.wpn = tname(e.weapon); local w = track(e.weapon, 'event'); w.events[#w.events + 1] = rec.name .. '@' .. string.format('%.1f', rec.t) end
  if e.weapon_name then rec.wname = e.weapon_name end
  T.events[#T.events + 1] = rec
end
world.addEventHandler(H)
T.handler = H

-- création sans porteur
local okS, msg, nid = ps.spawn(NAME, P.x, P.y, P.z, V.x, V.y, V.z)
T.spawn = tostring(okS) .. ' | ' .. tostring(msg) .. ' | id=' .. tostring(nid)
T.nid = nid

local function step()
  world.searchObjects(Object.Category.WEAPON,
    { id = world.VolumeType.SPHERE, params = { point = P, radius = 15000 } },
    function(o) if tname(o):find('Marines') then track(o, 'scan') end return true end)
  for _, id in ipairs(T.order) do
    local w = T.weapons[id]
    if not w.gone then
      local alive = pcall(function() return w.obj:isExist() end) and w.obj:isExist()
      if alive then
        local p, v = w.obj:getPoint(), w.obj:getVelocity()
        local wind = atmosphere.getWind(p)
        w.samples[#w.samples + 1] = { t = now(), dx = p.x - P.x, dz = p.z - P.z, agl = p.y - land.getHeight({ x = p.x, y = p.z }),
          vx = v.x, vy = v.y, vz = v.z, wx = wind.x, wz = wind.z }
      else
        w.gone = now()
      end
    end
  end
  local all_gone = #T.order > 0
  for _, id in ipairs(T.order) do if not T.weapons[id].gone then all_gone = false end end
  if all_gone or now() > 900 then
    T.status = all_gone and 'DONE' or 'TIMEOUT'
    timer.scheduleFunction(function() world.removeEventHandler(H) end, nil, timer.getTime() + 5)
    return nil
  end
  return timer.getTime() + 0.5
end
timer.scheduleFunction(step, nil, timer.getTime() + 0.1)

function T.report(every)
  every = every or 20
  local out = { string.format('status=%s t=%.1f spawn=[%s]', T.status, now(), T.spawn) }
  local cnt = {}
  for _, e in ipairs(T.events) do cnt[e.name] = (cnt[e.name] or 0) + 1 end
  local s = {} for k, v in pairs(cnt) do s[#s + 1] = k .. '=' .. v end
  out[#out + 1] = 'events: ' .. (#s > 0 and table.concat(s, ' ') or 'AUCUN')
  for i = 1, math.min(#T.events, 10) do
    local e = T.events[i]
    out[#out + 1] = string.format('  ev t=%.1f %s ini=%s wpn=%s wname=%s', e.t, e.name, tostring(e.ini), tostring(e.wpn), tostring(e.wname))
  end
  out[#out + 1] = 'armes suivies=' .. #T.order
  for i = 1, math.min(#T.order, 3) do
    local w = T.weapons[T.order[i]]
    local sb = {} for k in pairs(w.seen_by) do sb[#sb + 1] = k end
    out[#out + 1] = string.format('  arme id_=%s (id natif=%s) type=%s vue par=%s events=[%s] disparue=%s n=%d',
      tostring(w.id), tostring(T.nid), w.type, table.concat(sb, '+'), table.concat(w.events, ','), tostring(w.gone), #w.samples)
    for j = 1, #w.samples, every do
      local q = w.samples[j]
      out[#out + 1] = string.format('     t=%5.1f agl=%6.1f dx=%6.1f dz=%7.1f v=(%.1f,%.1f,%.1f) vent=(%.1f,%.1f)', q.t, q.agl, q.dx, q.dz, q.vx, q.vy, q.vz, q.wx, q.wz)
    end
    local b = w.samples[#w.samples]
    if b then out[#out + 1] = string.format('     DERNIER t=%.1f agl=%.1f dz=%.1f vy=%.2f', b.t, b.agl, b.dz, b.vy) end
  end
  return table.concat(out, '\n')
end

return 'T03c STARTED ' .. T.spawn
