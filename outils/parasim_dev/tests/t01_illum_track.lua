-- T01 : arme à parachute créée sans porteur (trigger.action.illuminationBomb) au-dessus de Batumi.
-- Retrouve l'objet arme créé, enregistre sa trajectoire, sa vitesse et le vent local.
-- Résultat dans _G.PARASIM_T01 (interroger avec : return PARASIM_T01.report())
local ab = Airbase.getByName('Batumi'):getPoint()
local H = 1000                                    -- hauteur de largage au-dessus du sol (m)
local g = land.getHeight({ x = ab.x, y = ab.z })
local drop = { x = ab.x, y = g + H, z = ab.z }

local T = { samples = {}, status = 'RUNNING', drop = drop, t0 = timer.getTime() }
_G.PARASIM_T01 = T

-- objets armes présents avant le largage (pour ne garder que le nouveau)
local before = {}
local function scan(cb)
  world.searchObjects(Object.Category.WEAPON,
    { id = world.VolumeType.SPHERE, params = { point = drop, radius = 3000 } },
    function(o) cb(o) return true end)
end
scan(function(o) before[o.id_ or tostring(o)] = true end)

trigger.action.illuminationBomb(drop, 1000)

local function sample()
  if not T.obj then
    scan(function(o)
      if not T.obj and not before[o.id_ or tostring(o)] then T.obj = o end
    end)
    if T.obj then
      local ok, d = pcall(function() return T.obj:getDesc() end)
      T.typeName = T.obj:getTypeName()
      T.category = ok and d and d.category
      T.desc = ok and d or nil
    end
  end
  local o = T.obj
  if o and o:isExist() then
    local p, v = o:getPoint(), o:getVelocity()
    local w = atmosphere.getWind(p)
    T.samples[#T.samples + 1] = {
      t = timer.getTime() - T.t0, x = p.x - drop.x, z = p.z - drop.z,
      agl = p.y - land.getHeight({ x = p.x, y = p.z }), vx = v.x, vy = v.y, vz = v.z, wx = w.x, wz = w.z,
    }
  elseif o then
    T.status = 'DONE'
    return nil
  end
  if timer.getTime() - T.t0 > 400 then T.status = 'TIMEOUT' return nil end
  return timer.getTime() + 0.5
end
timer.scheduleFunction(sample, nil, timer.getTime() + 0.1)

function T.report(step)
  step = step or 10
  local out = { string.format('status=%s type=%s cat=%s n=%d', T.status, tostring(T.typeName), tostring(T.category), #T.samples) }
  for i = 1, #T.samples, step do
    local s = T.samples[i]
    out[#out + 1] = string.format('t=%5.1f agl=%6.1f dx=%6.1f dz=%7.1f | v=(%.1f,%.1f,%.1f) | vent=(%.1f,%.1f)',
      s.t, s.agl, s.x, s.z, s.vx, s.vy, s.vz, s.wx, s.wz)
  end
  local last = T.samples[#T.samples]
  if last then out[#out + 1] = string.format('DERNIER t=%.1f agl=%.1f dx=%.1f dz=%.1f vy=%.2f', last.t, last.agl, last.x, last.z, last.vy) end
  return table.concat(out, '\n')
end

return 'T01 STARTED drop agl=' .. H .. ' at Batumi'
