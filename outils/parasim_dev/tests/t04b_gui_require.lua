-- Charge paraspawn directement dans l'état « gui » (accessible par net.dostring_in), puis sonde PARA_T10
local code = [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSim/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paraspawn')
  if ok and m then paraspawn = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]]
local r1 = net.dostring_in('gui', code)
local r2 = net.dostring_in('gui', "local a,b = paraspawn.probe('weapons.bombs.PARA_T10') return tostring(a)..' | '..tostring(b)")
return 'chargement gui : ' .. tostring(r1) .. '\nPARA_T10 : ' .. tostring(r2)
