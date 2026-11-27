-- T06 : calibration de la descente sous voile + coalition, au-dessus de Batumi (DCS sanitisé)
-- 4 largages à 1 000 m sol, vitesse horizontale nulle, espacés de 150 m pour ne pas se gêner :
--   A PARA_T10     coalition 2 (bleu)    -> descente attendue ~5 m/s au niveau de la mer
--   B PARA_T10     coalition 1 (rouge)
--   C PARA_T10     coalition 0 (neutre)
--   D PARA_CAL_CX2 sans coalition (défaut moteur) -> contrôle : ~7,07 m/s attendus
-- Mesures : vitesse verticale établie par tranches d'altitude, comparée à la loi
-- V = sqrt(2 m g / (rho Cx A)) avec rho local (atmosphere.getTemperatureAndPressure) ;
-- délai et hauteur perdue à l'ouverture ; coalition et pays lus sur l'objet arme.
-- Interroger : return PARASIM_T06.report()
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local CASES = {
  { tag = 'A', w = 'PARA_T10', coal = 2, CxA = 1.89 * math.pi * 7.5 ^ 2 / 4 },
  { tag = 'B', w = 'PARA_T10', coal = 1, CxA = 1.89 * math.pi * 7.5 ^ 2 / 4 },
  { tag = 'C', w = 'PARA_T10', coal = 0, CxA = 1.89 * math.pi * 7.5 ^ 2 / 4 },
  { tag = 'D', w = 'PARA_CAL_CX2', coal = nil, CxA = 0.94 * math.pi * 7.5 ^ 2 / 4 },
}
local M, g = 130, 9.81

local T = { t0 = timer.getTime(), cases = CASES, status = 'RUNNING' }
_G.PARASIM_T06 = T

local function rho_at(p)
  local t, pr = atmosphere.getTemperatureAndPressure(p)
  return pr / (287.05 * t)
end

for i, c in ipairs(CASES) do
  local p = { x = ab.x + (i - 2.5) * 150, y = G + 1000, z = ab.z }
  c.p0 = p
  c.samples = {}
  c.id, c.err = ParaSim.drop(c.w, p, { x = 0, y = 0, z = 0 }, {
    coalition = c.coal,
    onLanded = function(info) c.landed = info end })
end

local function step()
  local all = true
  for _, c in ipairs(CASES) do
    local rec = c.id and ParaSim.active[c.id]
    local o = rec and rec.obj
    if o and o:isExist() then
      all = false
      if not c.coalRead then c.coalRead, c.country = o:getCoalition(), o:getCountry() end
      local p, v = o:getPoint(), o:getVelocity()
      c.samples[#c.samples + 1] = { t = timer.getTime() - T.t0, agl = p.y - land.getHeight({ x = p.x, y = p.z }), vy = v.y, rho = rho_at(p) }
    elseif c.id and not c.landed then
      all = false
    end
  end
  if all then T.status = 'DONE' return nil end
  if timer.getTime() - T.t0 > 400 then T.status = 'TIMEOUT' return nil end
  return timer.getTime() + 0.5
end
timer.scheduleFunction(step, nil, timer.getTime() + 0.2)

function T.report()
  local out = { string.format('status=%s t=%.1f', T.status, timer.getTime() - T.t0) }
  for _, c in ipairs(CASES) do
    out[#out + 1] = string.format('%s %-12s id=%s coal demandée=%s lue=%s pays=%s %s', c.tag, c.w, tostring(c.id or c.err),
      tostring(c.coal), tostring(c.coalRead), tostring(c.country), c.landed and string.format('sol en %.1f s', c.landed.time) or '')
    -- ouverture : premier échantillon où la vitesse verticale remonte au-dessus de -15 m/s après avoir dépassé
    local vmin, topen, hopen = 0, nil, nil
    for _, s in ipairs(c.samples) do
      if s.vy < vmin then vmin = s.vy end
      if not topen and vmin < -15 and s.vy > -15 then topen, hopen = s.t, 1000 - s.agl end
    end
    out[#out + 1] = string.format('   chute libre max %.1f m/s, voile stabilisée vers t=%s s après %s m', -vmin,
      topen and string.format('%.1f', topen) or '?', hopen and string.format('%.0f', hopen) or '?')
    for _, band in ipairs({ { 800, 600 }, { 500, 300 }, { 200, 50 } }) do
      local sv, sr, n = 0, 0, 0
      for _, s in ipairs(c.samples) do
        if s.agl <= band[1] and s.agl >= band[2] then sv, sr, n = sv + s.vy, sr + s.rho, n + 1 end
      end
      if n > 0 then
        local rho = sr / n
        local vth = math.sqrt(2 * M * g / (rho * c.CxA))
        out[#out + 1] = string.format('   %4d-%3d m : vy mesurée %.2f m/s | loi %.2f m/s (rho %.3f) | niveau mer %.2f m/s',
          band[1], band[2], -sv / n, vth, rho, math.sqrt(2 * M * g / (1.225 * c.CxA)))
      end
    end
  end
  return table.concat(out, '\n')
end

return 'T06 STARTED ' .. table.concat((function() local r = {} for _, c in ipairs(CASES) do r[#r + 1] = c.tag .. '=' .. tostring(c.id or c.err) end return r end)(), ' ')
