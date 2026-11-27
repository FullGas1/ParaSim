-- T07b : RÉFÉRENCE — que contiennent getCoalition()/getCountry() pour une arme tirée normalement ?
-- Deux mortiers 2B11 (pays 18 côté rouge, pays 80 côté bleu) tirent sur un point en mer au large
-- de Batumi ; on lit les valeurs sur chaque obus au moment de S_EVENT_SHOT. Diagnostic uniquement.
local ab = Airbase.getByName('Batumi'):getPoint()
local T = { shots = {} }
_G.PARASIM_T07B = T

local H = {}
function H:onEvent(e)
  if e.id == world.event.S_EVENT_SHOT and e.weapon and #T.shots < 8 then
    local w, ini = e.weapon, e.initiator
    T.shots[#T.shots + 1] = {
      unit = ini and ini:getName() or '?', unitCountry = ini and ini:getCountry(), unitCoal = ini and ini:getCoalition(),
      wType = w:getTypeName(), wCoal = w:getCoalition(), wCountry = w:getCountry(),
    }
  end
end
world.addEventHandler(H)
T.handler = H

local target = { x = ab.x, y = ab.z - 2500 }          -- en mer, à l'ouest de la piste
local function mortar(name, countryId, dz)
  coalition.addGroup(countryId, Group.Category.GROUND, {
    name = name, task = 'Ground Nothing',
    route = { points = { { x = ab.x + dz, y = ab.z + 2000, type = 'Turning Point', action = 'Off Road', speed = 0,
      task = { id = 'ComboTask', params = { tasks = {
        { number = 1, auto = false, id = 'FireAtPoint', enabled = true,
          params = { x = target.x, y = target.y, zoneRadius = 50, expendQty = 2, expendQtyEnabled = true } } } } } } } },
    units = { { name = name .. "_1", type = "2B11 mortar", x = ab.x + dz, y = ab.z + 2000, heading = 0, skill = 'Excellent' } },
  })
end
mortar('ParaSim_T07B_R', 18, -200)
mortar('ParaSim_T07B_B', 80, 200)

function T.report()
  local out = { 'unité | pays/coal unité | arme | arme getCoalition | arme getCountry' }
  for _, s in ipairs(T.shots) do
    out[#out + 1] = string.format('%s | %s/%s | %s | %s | %s', s.unit, tostring(s.unitCountry), tostring(s.unitCoal), s.wType, tostring(s.wCoal), tostring(s.wCountry))
  end
  return table.concat(out, '\n')
end
function T.cleanup()
  world.removeEventHandler(H)
  for _, n in ipairs({ 'ParaSim_T07B_R', 'ParaSim_T07B_B' }) do local g = Group.getByName(n) if g then g:destroy() end end
  return 'nettoyé'
end
return 'T07b STARTED'
