-- H11 : stick de 20 parachutistes bleus (Soldier M4, USA), modèle FG_paratrooper, axe de la piste 31 de Batumi.
-- Objectif : de l'aléatoire dans la descente et le point d'atterrissage.
--   appareil virtuel : 400 m sol ±8 m, 60 m/s ; deux portes en alternance (3 à 8 m de l'axe, impulsion 1 à 2 m/s)
--   intervalle entre sorties : 0,55 à 1,0 s
--   vitesse de largage propre à chaque para : 60 m/s ±5 m/s dans l'axe, composante verticale 0 à -3 m/s
-- Les sorties encore en attente d'un stick précédent sont annulées avant l'effacement.
net.dostring_in('gui', [[
  local dir = 'C:/Users/Moi/Documents/GitHub/ParaSim/outils/parasim_dev/native_parachute/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  if not paratest3 then local ok, t = pcall(require, 'paratest3') if ok then paratest3 = t end end
]])
-- 0) annuler les sorties en attente du stick précédent
local cancelled = 0
for _, id in ipairs(_G.PARASIM_STICK_TIMERS or {}) do
  if pcall(timer.removeFunction, id) then cancelled = cancelled + 1 end
end
_G.PARASIM_STICK_TIMERS = {}
-- 1) effacer tous les parachutistes de test ou de mission
local removed = 0
for _, s in pairs(coalition.side) do
  for _, g in ipairs(coalition.getGroups(s, Group.Category.GROUND) or {}) do
    local n = g:getName()
    if n:find('^ParaSimNative_') or n:find('^H%d') or n:find('^C2') then g:destroy() removed = removed + 1 end
  end
end
-- 2) stick
local N, AGL, SPEED = 20, 400, 60
local GAP_MIN, GAP_MAX = 0.55, 1.0
local LAT_MIN, LAT_MAX = 3, 8
local VLAT_MIN, VLAT_MAX = 1, 2
local ALT_JIT = 8                                   -- hauteur de sortie ±8 m
local VLON_JIT = 5                                  -- vitesse dans l'axe ±5 m/s
local VY_MIN, VY_MAX = -3, 0                        -- vitesse verticale de sortie (m/s)
local RW = Airbase.getByName('Batumi'):getRunways()[1]
local HEADING = -RW.course                          -- cap vrai de la piste 31 (getRunways donne -cap)
local dirx, dirz = math.cos(HEADING), math.sin(HEADING)
local px, pz = -dirz, dirx                          -- vecteur latéral (droite)
local function rnd(a, b) return a + math.random() * (b - a) end

local times, t = {}, 0
for i = 1, N do times[i] = t t = t + rnd(GAP_MIN, GAP_MAX) end
local half = times[N] * SPEED / 2
local x0, z0 = RW.position.x - dirx * half, RW.position.z - dirz * half
local t0 = timer.getTime() + 1

for i = 1, N do
  local tExit = times[i]
  local id = timer.scheduleFunction(function()
    local side = (i % 2 == 1) and -1 or 1           -- porte gauche / porte droite
    local lat = side * rnd(LAT_MIN, LAT_MAX)
    local d = SPEED * tExit
    local x, z = x0 + dirx * d + px * lat, z0 + dirz * d + pz * lat
    local p = { x = x, y = land.getHeight({ x = x, y = z }) + AGL + rnd(-ALT_JIT, ALT_JIT), z = z }
    local vlat, vlon = side * rnd(VLAT_MIN, VLAT_MAX), SPEED + rnd(-VLON_JIT, VLON_JIT)
    local v = { x = dirx * vlon + px * vlat, y = rnd(VY_MIN, VY_MAX), z = dirz * vlon + pz * vlat }
    local n, e = ParaSimNative.drop('Soldier M4', country.id.USA, p, v, { groupName = string.format('H11_BLUE_%02d', i) })
    local u = n and Unit.getByName(n)
    if u then
      local oid = u.getObjectID and u:getObjectID() or u.id_
      net.dostring_in('gui', string.format("paratest3.setmodel(%d, 'FG_paratrooper')", oid))
    else
      env.info('[H11] largage ' .. i .. ' refusé : ' .. tostring(e))
    end
    return nil
  end, nil, t0 + tExit)
  table.insert(_G.PARASIM_STICK_TIMERS, id)
end
trigger.action.outText(string.format('[H11] %d groupes supprimés ; stick de %d paras, vitesses et hauteurs variables, sorties sur %.1f s', removed, N, times[N]), 60)
return string.format('sorties annulées : %d | supprimés : %d | %d paras sur %.1f s', cancelled, removed, N, times[N])
