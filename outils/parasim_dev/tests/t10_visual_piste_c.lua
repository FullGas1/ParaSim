-- T10 : piste C — remplacement en mémoire du modèle de descente, puis parachutage natif au-dessus de Batumi
local out = {}
out[#out + 1] = 'chargement : ' .. tostring(net.dostring_in('gui', [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSimNative/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paravisual')
  if ok and m then paravisual = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]]))
out[#out + 1] = 'avant : ' .. tostring(net.dostring_in('gui', 'return paravisual.status()'))
out[#out + 1] = 'remplacement : ' .. tostring(net.dostring_in('gui', "local a, b = paravisual.setDescentModel('PARA_T10') return tostring(a) .. ' | ' .. tostring(b)"))
out[#out + 1] = 'après : ' .. tostring(net.dostring_in('gui', 'return paravisual.status()'))

if not ParaSimNative then out[#out + 1] = 'API ParaSimNative absente' return table.concat(out, '\n') end
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local T = { t0 = timer.getTime() }
_G.PARASIM_T10 = T
T.m4, T.m4err = ParaSimNative.drop('Soldier M4', country.id.USA, { x = ab.x - 100, y = G + 600, z = ab.z + 200 }, { x = 0, y = 0, z = 0 },
  { onLanded = function(i) T.m4landed = i.time end })
T.ak, T.akerr = ParaSimNative.drop('Infantry AK', country.id.RUSSIA, { x = ab.x + 100, y = G + 600, z = ab.z + 200 }, { x = 0, y = 0, z = 0 },
  { onLanded = function(i) T.aklanded = i.time end })
out[#out + 1] = 'largage Soldier M4 : ' .. tostring(T.m4 or T.m4err) .. ' | Infantry AK : ' .. tostring(T.ak or T.akerr)
return table.concat(out, '\n')
