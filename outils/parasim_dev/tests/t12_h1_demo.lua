--[[
T12 — hypothèse H1 : le visuel de descente suit-il une modification Lua de visual.parachute ?

Embarqué dans ParaSim_T12_H1.miz, à la place de ParaSimNative_demo.lua (mêmes déclencheurs à 10, 20 et 30 s).
Au chargement : dans l'état « gui », 'Paratrooper RPG-16' passe de visual.parachute = 19 (pilote F-15)
à 261 (pilote WWII). Ce type n'a encore jamais été largué pendant cette session de DCS.

  10 s : Paratrooper RPG-16 MODIFIÉ   -> pilote WWII si H1 marche à chaud, pilote F-15 sinon
  20 s : Soldier M4 (témoin, 19)      -> pilote F-15 (moderne)
  30 s : soldier_wwii_us (témoin, 261) -> pilote WWII (gilet, casque en cuir)
Tous au-dessus de Batumi, pays USA, à 800 m. Menu F10 « ParaSim T12 » pour recommencer.
]]

ParaSimNativeDemo = {}

local TARGET, NEWVAL = 'Paratrooper RPG-16', 261
local ALT = 800

local function msg(text, d)
  trigger.action.outText('[T12] ' .. text, d or 15)
  env.info('[ParaSim T12] ' .. text)
end

-- code exécuté dans l'état « gui » : cherche la définition du type dans db.Units.Cars et modifie visual.parachute
local GUI_PATCH = [[
  local target, newval = %q, %s
  if not (db and db.Units and db.Units.Cars and db.Units.Cars.Car) then return 'ERR|db.Units.Cars.Car absent' end
  for _, u in ipairs(db.Units.Cars.Car) do
    if u.type == target then
      if type(u.visual) ~= 'table' then return 'ERR|visual absent pour ' .. target end
      local old = u.visual.parachute
      if newval ~= nil then u.visual.parachute = newval end
      return 'OK|' .. tostring(old) .. '->' .. tostring(u.visual.parachute)
    end
  end
  return 'ERR|type introuvable : ' .. target
]]

local function guiPatch(val)
  local ok, res = pcall(net.dostring_in, 'gui', string.format(GUI_PATCH, TARGET, tostring(val)))
  if not ok then return 'net.dostring_in KO : ' .. tostring(res) end
  return tostring(res)
end

local original = guiPatch('nil'):match('^OK|(%d+)')
msg('visual.parachute de ' .. TARGET .. ' : ' .. guiPatch(NEWVAL), 30)

local SIDES = {
  blue    = { label = 'RPG-16 MODIFIÉ (attendu WWII si H1 OK)', unitType = TARGET,            dz = -200 },
  red     = { label = 'témoin Soldier M4 (pilote F-15)',        unitType = 'Soldier M4',      dz = 0 },
  neutral = { label = 'témoin soldier_wwii_us (pilote WWII)',   unitType = 'soldier_wwii_us', dz = 200 },
}

function ParaSimNativeDemo.drop(side)
  local s = SIDES[side]
  if not (s and ParaSimNative and ParaSimNative.drop) then msg('API ParaSimNative absente', 20) return end
  local ab = Airbase.getByName('Batumi'):getPoint()
  local p = { x = ab.x, y = land.getHeight({ x = ab.x, y = ab.z + s.dz }) + ALT, z = ab.z + s.dz }
  local name, err = ParaSimNative.drop(s.unitType, country.id.USA, p, { x = 0, y = 0, z = 0 }, {
    onLanded = function(info) msg(string.format('%s posé après %.0f s', s.label, info.time)) end })
  msg(name and ('largage ' .. s.label .. ' : ' .. name) or ('largage refusé : ' .. tostring(err)), 30)
end

local root = missionCommands.addSubMenu('ParaSim T12')
missionCommands.addCommand('Largage RPG-16 modifié', root, ParaSimNativeDemo.drop, 'blue')
missionCommands.addCommand('Largage témoin Soldier M4', root, ParaSimNativeDemo.drop, 'red')
missionCommands.addCommand('Largage témoin WWII', root, ParaSimNativeDemo.drop, 'neutral')
missionCommands.addCommand('Restaurer la valeur d\'origine', root, function()
  msg('restauration : ' .. guiPatch(original or 19))
end)
