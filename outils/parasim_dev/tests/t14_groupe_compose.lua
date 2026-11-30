-- T14 : groupe composite embarqué dans un C-130 IA, largué au-dessus de Batumi, recomposé et contrôlé.
-- Groupe « Groupe_Para_1 » (USA) : 4 Soldier M4, 2 Soldier M249, 1 JTAC, 2 mortiers 2B11.
-- Le C-130 vole dans l'axe de la piste 31 (400 m sol, 70 m/s) et largue à l'approche du milieu de la piste ;
-- destination du groupe recomposé : 800 m au nord-est du milieu de la piste.
-- Charge depuis le dépôt l'API ParaSimNative et l'exemple (et build/obj/paranative.dll si le hook ne l'a pas chargée).
local REPO = 'C:/Users/Moi/Documents/GitHub/ParaSim/'
local out = {}
local function load(path)
  local f = assert(io.open(REPO .. path, 'rb')) local code = f:read('*a') f:close()
  local fn, e = loadstring(code, path) if not fn then return 'ERREUR ' .. path .. ' : ' .. tostring(e) end
  local ok, e2 = pcall(fn) return ok and ('OK ' .. path) or ('ERREUR ' .. path .. ' : ' .. tostring(e2))
end
out[#out + 1] = 'dll : ' .. tostring(net.dostring_in('gui', [[
  if paranative then return 'déjà chargée ' .. paranative.version() end
  local dir = 'C:/Users/Moi/Documents/GitHub/ParaSim/build/obj/'   -- DLL construite par tools/package.ps1
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paranative') if ok and m then paranative = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]]))
out[#out + 1] = load('src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua')
out[#out + 1] = load('examples/ParaSimNative_example_group.lua')

-- nettoyage des essais précédents
for _, s in pairs(coalition.side) do
  for _, cat in ipairs({ Group.Category.GROUND, Group.Category.AIRPLANE }) do
    for _, g in ipairs(coalition.getGroups(s, cat) or {}) do
      local n = g:getName()
      if n:find('^ParaSimNative_') or n:find('^Groupe_Para_') or n:find('^T14_') then g:destroy() end
    end
  end
end

local rw = Airbase.getByName('Batumi'):getRunways()[1]
local h = -rw.course                                  -- getRunways donne l'opposé du cap vrai
local dx, dz, px, pz = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
local cx, cz = rw.position.x, rw.position.z

-- 1) le groupe au sol, à 150 m à droite du milieu de la piste
local comp = { 'Soldier M4', 'Soldier M4', 'Soldier M4', 'Soldier M4', 'Soldier M249', 'Soldier M249', 'JTAC',
               '2B11 mortar', '2B11 mortar' }
local units = {}
for i, t in ipairs(comp) do
  units[i] = { type = t, name = string.format('Groupe_Para_1_%02d', i), skill = 'Average',
               x = cx + px * 150 + dx * i * 4, y = cz + pz * 150 + dz * i * 4, heading = h }
end
coalition.addGroup(country.id.USA, Group.Category.GROUND, { name = 'Groupe_Para_1', task = 'Ground Nothing',
  route = { points = { { x = units[1].x, y = units[1].y, type = 'Turning Point', action = 'Off Road', speed = 0 } } },
  units = units })

-- 2) le C-130 IA, 3 km avant le milieu de la piste, dans l'axe
local AGL, SPEED, RUN_IN = 400, 70, 3000
local alt = land.getHeight({ x = cx, y = cz }) + AGL
local wp = function(x, z) return { x = x, y = z, alt = alt, alt_type = 'BARO', speed = SPEED, type = 'Turning Point',
  action = 'Turning Point', task = { id = 'ComboTask', params = { tasks = {} } } } end
local x0, z0, x1, z1 = cx - dx * RUN_IN, cz - dz * RUN_IN, cx + dx * RUN_IN, cz + dz * RUN_IN
coalition.addGroup(country.id.USA, Group.Category.AIRPLANE, { name = 'T14_C130', task = 'Transport',
  route = { points = { wp(x0, z0), wp(x1, z1) } },
  units = { { name = 'T14_C130_1', type = 'C-130', x = x0, y = z0, alt = alt, alt_type = 'BARO', speed = SPEED,
              heading = h, skill = 'High', payload = { pylons = {}, fuel = 5000, flare = 0, chaff = 0, gun = 0 } } } })

-- 3) embarquement (manifeste de l'appareil)
local okE, errE = ParaSimExemple.embark('T14_C130_1', 'Groupe_Para_1')
out[#out + 1] = 'embarquement : ' .. tostring(okE) .. ' ' .. tostring(errE or '')

-- 4) largage à l'approche du milieu de la piste, destination 800 m au nord-est
_G.PARASIM_T14 = { state = 'en approche' }
local dest = { x = cx + 800 * math.cos(math.rad(45)), z = cz + 800 * math.sin(math.rad(45)) }
timer.scheduleFunction(function(_, t)
  local u = Unit.getByName('T14_C130_1')
  if not u then _G.PARASIM_T14.state = 'C-130 disparu' return nil end
  local p = u:getPoint()
  if (p.x - cx) * dx + (p.z - cz) * dz > -300 then
    local d, err = ParaSimExemple.dropFromManifest('T14_C130_1', 'Groupe_Para_1', {
      destination = dest,
      onRecomposed = function(name, ok, report)
        _G.PARASIM_T14 = { state = 'recomposé', ok = ok, report = report }
      end,
    })
    _G.PARASIM_T14.state = d and 'largage en cours' or ('largage refusé : ' .. tostring(err))
    timer.scheduleFunction(function() local g = Group.getByName('T14_C130') if g then g:destroy() end end, nil, t + 90)
    return nil
  end
  return t + 0.2
end, nil, timer.getTime() + 1)
trigger.action.outText('[T14] Groupe_Para_1 (4 M4, 2 M249, 1 JTAC, 2 mortiers) embarqué dans un C-130 en approche de Batumi', 30)
return table.concat(out, ' | ')
