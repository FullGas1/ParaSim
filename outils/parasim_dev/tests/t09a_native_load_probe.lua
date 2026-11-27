-- T09a : chargement à chaud de paranative dans l'état gui + sondage d'une unité au sol (aucun largage)
local load = net.dostring_in('gui', [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSimNative/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paranative')
  if ok and m then paranative = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]])
local ab = Airbase.getByName('Batumi'):getPoint()
local name = 'ParaSimNative_T09a'
local g = Group.getByName(name) if g then g:destroy() end
coalition.addGroup(country.id.USA, Group.Category.GROUND, {
  name = name, task = 'Ground Nothing',
  route = { points = { { x = ab.x + 300, y = ab.z + 600, type = 'Turning Point', action = 'Off Road', speed = 0 } } },
  units = { { name = name .. '_1', type = 'Soldier M4', x = ab.x + 300, y = ab.z + 600, heading = 0, skill = 'Average' } },
})
local u = Unit.getByName(name .. '_1')
local oid = u and (u.getObjectID and u:getObjectID() or u.id_)
local probe = net.dostring_in('gui', string.format("local a, b = paranative.probe(%d) return tostring(a) .. ' | ' .. tostring(b)", oid or 0))
return 'chargement gui : ' .. tostring(load) .. '\nunité : ' .. tostring(u and u:getTypeName()) .. ' id_=' .. tostring(u and u.id_) ..
  ' getObjectID=' .. tostring(u and u.getObjectID and u:getObjectID()) .. ' getID=' .. tostring(u and u:getID()) .. '\nsonde : ' .. tostring(probe)
