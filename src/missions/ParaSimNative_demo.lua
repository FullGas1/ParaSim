--[[
ParaSimNative 0.2 — script de démonstration (embarqué dans ParaSimNative_Test.miz)

Chaque coalition fait passer un appareil IA dans l'axe de la piste 31 de Batumi (400 m sol, 70 m/s) ;
à l'approche du milieu de la piste, il largue son groupe de 10 parachutistes (ParaSimNative.dropGroup) :
  bleu   : C-130   (USA),            10 x 'Soldier M4'          sur l'axe
  rouge  : An-26B  (Russie),         10 x 'Paratrooper RPG-16'  300 m à gauche de l'axe
  neutre : C-130   (premier neutre), 10 x 'Soldier M4'          300 m à droite de l'axe
Tous descendent sous le modèle d'origine du pilote F-15. Les appareils disparaissent 90 s après le largage.
Déclenchés à 10, 20 et 30 s ; menu F10 « ParaSimNative » : relancer, larguer depuis son propre appareil, effacer.
Nécessite le mod ParaSimNative sur la machine qui exécute la mission (serveur).
]]

ParaSimNativeDemo = { drops = {} }

local COUNT, AGL, SPEED, RUN_IN = 10, 400, 70, 3000

local function msg(text, d) trigger.action.outText('[ParaSimNative] ' .. text, d or 10) end

local function neutralCountry()
  for _, id in pairs(country.id) do
    if coalition.getCountryCoalition(id) == coalition.side.NEUTRAL then return id end
  end
end

local SIDES = {
  blue    = { label = 'bleu',   aircraft = 'C-130',  country = function() return country.id.USA end,    offset = 0 },
  red     = { label = 'rouge',  aircraft = 'An-26B', country = function() return country.id.RUSSIA end, offset = -300 },
  neutral = { label = 'neutre', aircraft = 'C-130',  country = neutralCountry,                           offset = 300 },
}
local seq = 0

local function startDrop(transporterName, label)
  local landed = 0
  local d, err = ParaSimNative.dropGroup(transporterName, { count = COUNT }, {
    onGroupLanded = function(list)
      msg(string.format('groupe %s : %d parachutistes au sol', label, #list))
    end,
  })
  if not d then msg('largage ' .. label .. ' refusé : ' .. tostring(err), 20) return end
  table.insert(ParaSimNativeDemo.drops, d)
  msg(string.format('largage %s : %d parachutistes depuis %s', label, COUNT, transporterName))
  return d
end

-- appareil IA dans l'axe de la piste 31, largage à l'approche du milieu de la piste
function ParaSimNativeDemo.drop(side)
  local s = SIDES[side]
  if not s then msg('coalition inconnue : ' .. tostring(side)) return end
  if not (ParaSimNative and ParaSimNative.dropGroup) then
    msg('mod ParaSimNative 0.2 absent sur cette machine : largage ' .. s.label .. ' impossible', 20)
    return
  end
  local cid = s.country()
  if not cid then msg('aucun pays ' .. s.label .. ' dans la mission') return end
  local rw = Airbase.getByName('Batumi'):getRunways()[1]
  local h = -rw.course                                -- getRunways donne l'opposé du cap vrai
  local dx, dz, px, pz = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
  local cx, cz = rw.position.x + px * s.offset, rw.position.z + pz * s.offset   -- point visé
  local x0, z0 = cx - dx * RUN_IN, cz - dz * RUN_IN
  local x1, z1 = cx + dx * RUN_IN, cz + dz * RUN_IN
  local alt = land.getHeight({ x = cx, y = cz }) + AGL
  seq = seq + 1
  local gName = string.format('ParaSimNative_demo_%s_%d', side, seq)
  local wp = function(x, z) return { x = x, y = z, alt = alt, alt_type = 'BARO', speed = SPEED, type = 'Turning Point',
    action = 'Turning Point', task = { id = 'ComboTask', params = { tasks = {} } } } end
  local ok, err = pcall(coalition.addGroup, cid, Group.Category.AIRPLANE, {
    name = gName, task = 'Transport',
    route = { points = { wp(x0, z0), wp(x1, z1) } },
    units = { { name = gName .. '_1', type = s.aircraft, x = x0, y = z0, alt = alt, alt_type = 'BARO',
                speed = SPEED, heading = h, skill = 'High', payload = { pylons = {}, fuel = 5000, flare = 0, chaff = 0, gun = 0 } } },
  })
  if not ok then msg('appareil ' .. s.label .. ' impossible : ' .. tostring(err), 20) return end
  local uName = gName .. '_1'
  msg(string.format('%s %s en approche de Batumi (axe de piste 31, %d m sol)', s.aircraft, s.label, AGL))
  -- déclenche le largage quand l'appareil est à moins de 250 m du point visé (moitié du groupe avant, moitié après)
  timer.scheduleFunction(function(_, t)
    local u = Unit.getByName(uName)
    if not u or not u:isExist() then return nil end
    local p = u:getPoint()
    local along = (p.x - cx) * dx + (p.z - cz) * dz
    if along > -250 then
      startDrop(uName, s.label)
      timer.scheduleFunction(function() local g = Group.getByName(gName) if g then g:destroy() end end, nil, t + 90)
      return nil
    end
    return t + 0.2
  end, nil, timer.getTime() + 1)
end

function ParaSimNativeDemo.dropAll()
  ParaSimNativeDemo.drop('blue')
  ParaSimNativeDemo.drop('red')
  ParaSimNativeDemo.drop('neutral')
end

-- largage depuis l'appareil du joueur (menu F10 de son groupe)
function ParaSimNativeDemo.dropFromPlayer(unitName)
  if not (ParaSimNative and ParaSimNative.dropGroup) then msg('mod ParaSimNative 0.2 absent', 20) return end
  startDrop(unitName, 'joueur')
end

function ParaSimNativeDemo.clear()
  local n = 0
  for _, d in ipairs(ParaSimNativeDemo.drops) do n = n + #d.units d:destroy() end
  ParaSimNativeDemo.drops = {}
  msg(n .. ' parachutistes supprimés')
end

-- menu F10
local root = missionCommands.addSubMenu('ParaSimNative')
missionCommands.addCommand('Relancer les 3 largages IA', root, ParaSimNativeDemo.dropAll)
missionCommands.addCommand('Largage IA bleu', root, ParaSimNativeDemo.drop, 'blue')
missionCommands.addCommand('Largage IA rouge', root, ParaSimNativeDemo.drop, 'red')
missionCommands.addCommand('Largage IA neutre', root, ParaSimNativeDemo.drop, 'neutral')
missionCommands.addCommand('Effacer tous les parachutistes', root, ParaSimNativeDemo.clear)
for _, gName in ipairs({ 'Observateur', 'Observateur MP' }) do
  local g = Group.getByName(gName)
  if g then
    local sub = missionCommands.addSubMenuForGroup(g:getID(), 'ParaSimNative - mon appareil')
    missionCommands.addCommandForGroup(g:getID(), 'Larguer 10 parachutistes depuis mon appareil', sub,
      ParaSimNativeDemo.dropFromPlayer, gName .. '-1')
  end
end

msg('démo chargée : largages IA à 10, 20 et 30 s ; menu F10 > ParaSimNative', 15)
