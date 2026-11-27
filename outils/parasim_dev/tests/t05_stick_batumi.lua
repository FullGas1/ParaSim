-- T05 : stick de 10 parachutistes PARA_T10, un toutes les 3 s, dans l'axe de la piste de Batumi
-- Avion simulé (aucun porteur réel) : cap piste 31, 67 m/s (130 kt), 400 m sol.
-- Points de largage espacés de V*3 s le long de l'axe, stick centré sur le milieu de piste.
-- Interroger : return PARASIM_T05.report()
local N, DT, V, H = 10, 3.0, 67.0, 400.0

local rw = Airbase.getByName('Batumi'):getRunways()[1]
local hdg = (2 * math.pi - rw.course) % (2 * math.pi)        -- piste 31 (course DCS inversé)
local dir = { x = math.cos(hdg), z = math.sin(hdg) }        -- x = nord, z = est
local c = rw.position
local half = V * DT * (N - 1) / 2
local start = { x = c.x - dir.x * half, z = c.z - dir.z * half }

local T = { t0 = timer.getTime(), drops = {}, status = 'RUNNING', hdg = math.deg(hdg) }
_G.PARASIM_T05 = T

local function axis_offsets(p)            -- position relative au centre de piste : (le long, en travers)
  local dx, dz = p.x - c.x, p.z - c.z
  return dx * dir.x + dz * dir.z, -dx * dir.z + dz * dir.x
end

for i = 1, N do
  timer.scheduleFunction(function()
    local t = (i - 1) * DT
    local px, pz = start.x + dir.x * V * t, start.z + dir.z * V * t
    local p = { x = px, y = land.getHeight({ x = px, y = pz }) + H, z = pz }
    local rec = { i = i, tdrop = timer.getTime() - T.t0, p = p }
    T.drops[i] = rec
    local id, err = ParaSim.drop('PARA_T10', p, { x = dir.x * V, y = 0, z = dir.z * V }, {
      onLanded = function(info)
        rec.landed = info
        rec.along, rec.across = axis_offsets(info.point)
        local done = 0
        for j = 1, N do if T.drops[j] and T.drops[j].landed then done = done + 1 end end
        if done == N then T.status = 'DONE' end
      end })
    rec.id, rec.err = id, err
    rec.dalong, rec.dacross = axis_offsets(p)
  end, nil, timer.getTime() + 0.1 + (i - 1) * DT)
end

function T.report()
  local out = { string.format('status=%s t=%.1f cap=%.1f deg', T.status, timer.getTime() - T.t0, T.hdg),
    ' n  t_larg  id          largage(le long/travers)  ->  atterrissage(le long/travers)  durée' }
  for i = 1, N do
    local r = T.drops[i]
    if r then
      local land_s = r.landed and string.format('%7.0f / %5.0f   %5.1f s', r.along, r.across, r.landed.time) or 'en vol'
      out[#out + 1] = string.format('%2d  %5.1f  %-10s  %7.0f / %5.0f  ->  %s', i, r.tdrop, tostring(r.id or r.err),
        r.dalong, r.dacross, land_s)
    end
  end
  return table.concat(out, '\n')
end

return 'T05 STARTED cap=' .. string.format('%.1f', T.hdg)
