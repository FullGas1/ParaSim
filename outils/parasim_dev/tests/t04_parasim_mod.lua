-- T04 : chaîne complète du mod ParaSim (hook -> paraspawn.dll -> API injectée -> PARA_T10)
-- Aucun require dans la mission : tout passe par l'API ParaSim injectée par le hook.
-- Interroger ensuite : return PARASIM_T04.report()
local T = { t0 = timer.getTime(), checks = {}, status = 'RUNNING' }
_G.PARASIM_T04 = T
local function check(name, ok, detail) T.checks[#T.checks + 1] = (ok and 'OK  ' or 'KO  ') .. name .. (detail and (' : ' .. tostring(detail)) or '') end

-- 1) API injectée par le hook ?
check('API ParaSim injectée', type(ParaSim) == 'table' and ParaSim.drop ~= nil, ParaSim and ParaSim.version)
-- 2) module natif présent dans l'état gui ?
local okG, resG = pcall(net.dostring_in, 'gui', "return paraspawn and paraspawn.version() or 'ABSENT'")
check('module natif (gui)', okG and resG ~= 'ABSENT', resG)
-- 3) descripteur de notre arme
local okP, resP = pcall(net.dostring_in, 'gui', "local a,b = paraspawn.probe('weapons.bombs.PARA_T10') return tostring(a)..' | '..tostring(b)")
check('descripteur PARA_T10', okP and tostring(resP):find('^true') ~= nil, resP)

-- 4) largage sans porteur au-dessus de Batumi, 1 000 m sol, 40 m/s vers l'ouest
if ParaSim and ParaSim.drop then
  local ab = Airbase.getByName('Batumi'):getPoint()
  local p = { x = ab.x, y = land.getHeight({ x = ab.x, y = ab.z }) + 1000, z = ab.z }
  local id, err = ParaSim.drop('PARA_T10', p, { x = 0, y = 0, z = -40 }, {
    onLanded = function(info)
      T.landed = info
      T.status = 'DONE'
    end })
  check('ParaSim.drop', id ~= nil, id or err)
  T.id = id
  if not id then T.status = 'ECHEC' end
else
  T.status = 'ECHEC'
end

function T.report()
  local out = { 'status=' .. T.status .. string.format(' t=%.1f', timer.getTime() - T.t0) }
  for _, c in ipairs(T.checks) do out[#out + 1] = c end
  if T.id and ParaSim.active[T.id] and ParaSim.active[T.id].obj then
    local o = ParaSim.active[T.id].obj
    if o:isExist() then
      local q, v = o:getPoint(), o:getVelocity()
      out[#out + 1] = string.format('en vol : type=%s agl=%.0f v=(%.1f,%.1f,%.1f)', o:getTypeName(),
        q.y - land.getHeight({ x = q.x, y = q.z }), v.x, v.y, v.z)
    end
  end
  if T.landed then
    out[#out + 1] = string.format('atterri après %.1f s en x=%.0f z=%.0f', T.landed.time, T.landed.point.x, T.landed.point.z)
  end
  return table.concat(out, '\n')
end

return T.report()
