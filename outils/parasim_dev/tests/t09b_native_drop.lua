-- T09b : parachutage NATIF (woCar::initAirDropCar) de 2 unités d'infanterie d'origine au-dessus de Batumi
-- 1 000 m sol, vitesse nulle. Suivi hauteur/vitesse ; l'API ParaSimNative doit avoir été injectée.
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local T = { t0 = timer.getTime(), cases = {
  { type = 'Soldier M4', country = country.id.USA, p = { x = ab.x - 150, y = G + 1000, z = ab.z } },
  { type = 'Infantry AK', country = country.id.RUSSIA, p = { x = ab.x + 150, y = G + 1000, z = ab.z } },
}, status = 'RUNNING' }
_G.PARASIM_T09B = T
for _, c in ipairs(T.cases) do
  c.samples = {}
  c.unit, c.err = ParaSimNative.drop(c.type, c.country, c.p, { x = 0, y = 0, z = 0 },
    { onLanded = function(info) c.landed = info end })
end
local function step()
  local all = true
  for _, c in ipairs(T.cases) do
    local u = c.unit and Unit.getByName(c.unit)
    if u and u:isExist() and not c.landed then
      all = false
      local p, v = u:getPoint(), u:getVelocity()
      c.samples[#c.samples + 1] = { t = timer.getTime() - T.t0, agl = p.y - land.getHeight({ x = p.x, y = p.z }),
        vy = v.y, vh = math.sqrt(v.x ^ 2 + v.z ^ 2), dx = p.x - c.p.x, dz = p.z - c.p.z, inAir = u:inAir() }
    end
  end
  if all then T.status = 'DONE' return nil end
  if timer.getTime() - T.t0 > 600 then T.status = 'TIMEOUT' return nil end
  return timer.getTime() + 0.5
end
timer.scheduleFunction(step, nil, timer.getTime() + 0.3)
function T.report(every)
  every = every or 20
  local out = { string.format('status=%s t=%.1f', T.status, timer.getTime() - T.t0) }
  for _, c in ipairs(T.cases) do
    local u = c.unit and Unit.getByName(c.unit)
    out[#out + 1] = string.format('%s pays=%s unité=%s err=%s coalition=%s %s', c.type, tostring(c.country), tostring(c.unit), tostring(c.err),
      tostring(u and u:isExist() and u:getCoalition()), c.landed and string.format('ATTERRI en %.1f s', c.landed.time) or '')
    for j = 1, #c.samples, every do
      local s = c.samples[j]
      out[#out + 1] = string.format('   t=%5.1f agl=%7.1f vy=%6.2f vh=%5.2f dx=%6.1f dz=%7.1f inAir=%s', s.t, s.agl, s.vy, s.vh, s.dx, s.dz, tostring(s.inAir))
    end
    local b = c.samples[#c.samples]
    if b then out[#out + 1] = string.format('   DERNIER t=%.1f agl=%.1f vy=%.2f', b.t, b.agl, b.vy) end
  end
  return table.concat(out, '\n')
end
return 'T09b STARTED ' .. tostring(T.cases[1].unit or T.cases[1].err) .. ' / ' .. tostring(T.cases[2].unit or T.cases[2].err)
