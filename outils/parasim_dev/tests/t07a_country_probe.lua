-- T07a : la valeur passée à wAmmunition::setCoalition est-elle un PAYS ou une COALITION ?
-- On passe des codes pays de la mission (rouge : 18, 47 ; bleu : 80, 2) et on relit
-- getCoalition() / getCountry() sur l'arme créée. Résultat attendu dans PARASIM_T07A.
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local VALUES = { 18, 47, 80, 2, 0 }
local T = { res = {} }
_G.PARASIM_T07A = T
for i, v in ipairs(VALUES) do
  local p = { x = ab.x + i * 100, y = G + 800, z = ab.z + 300 }
  local id = ParaSim.drop('PARA_T10', p, { x = 0, y = 0, z = 0 }, { coalition = v })
  T.res[i] = { v = v, id = id }
end
timer.scheduleFunction(function()
  for _, r in ipairs(T.res) do
    local rec = r.id and ParaSim.active[r.id]
    local o = rec and rec.obj
    if o and o:isExist() then
      r.coal, r.country = o:getCoalition(), o:getCountry()
      local okN, cn = pcall(coalition.getCountryCoalition, r.v)
      r.mission_coal_of_v = okN and cn or '?'
    end
  end
  T.done = true
end, nil, timer.getTime() + 2)
function T.report()
  local out = { 'valeur passée | getCoalition | getCountry | coalition du pays dans la mission' }
  for _, r in ipairs(T.res) do
    out[#out + 1] = string.format('%5s | %s | %s | %s', tostring(r.v), tostring(r.coal), tostring(r.country), tostring(r.mission_coal_of_v))
  end
  return table.concat(out, '\n')
end
return 'T07a STARTED'
