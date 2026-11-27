-- T07c : API ParaSim 0.3.0 avec code pays, au-dessus de Batumi (largage à 300 m sol pour aller vite)
-- Pays de la mission : 18 (rouge), 80 (bleu), 2 (bleu) ; + un pays absent de la mission (doit être refusé)
-- + un largage sans pays. Vérifie : info.country rendu par onLanded, getCoalition() en vol.
local ab = Airbase.getByName('Batumi'):getPoint()
local G = land.getHeight({ x = ab.x, y = ab.z })
local CASES = { 18, 80, 2, 'aucun' }
local T = { res = {}, status = 'RUNNING' }
_G.PARASIM_T07C = T
local nDone, nWait = 0, 0
for i, c in ipairs(CASES) do
  local p = { x = ab.x + i * 120, y = G + 300, z = ab.z + 500 }
  local r = { asked = c }
  T.res[i] = r
  local opts = { onLanded = function(info) r.landed = info nDone = nDone + 1 if nDone == nWait then T.status = 'DONE' end end }
  if c ~= 'aucun' then opts.country = c end
  r.id, r.err = ParaSim.drop('PARA_T10', p, { x = 0, y = 0, z = 0 }, opts)
  if r.id then nWait = nWait + 1 end
end
-- pays volontairement absent de la mission (valeur hors table)
T.bad_id, T.bad_err = ParaSim.drop('PARA_T10', { x = ab.x, y = G + 300, z = ab.z + 900 }, nil, { country = 250 })

timer.scheduleFunction(function()
  for _, r in ipairs(T.res) do
    local rec = r.id and ParaSim.active[r.id]
    if rec and rec.obj and rec.obj:isExist() then r.coalInFlight = rec.obj:getCoalition() r.countryInFlight = rec.obj:getCountry() end
  end
end, nil, timer.getTime() + 8)

function T.report()
  local out = { 'status=' .. T.status, 'pays demandé | id | getCoalition en vol | getCountry en vol | info.country (onLanded) | durée' }
  for _, r in ipairs(T.res) do
    out[#out + 1] = string.format('%s | %s | %s | %s | %s | %s', tostring(r.asked), tostring(r.id or r.err), tostring(r.coalInFlight),
      tostring(r.countryInFlight), r.landed and tostring(r.landed.country) or '-', r.landed and string.format('%.1f s', r.landed.time) or 'en vol')
  end
  out[#out + 1] = 'pays 250 (absent) -> id=' .. tostring(T.bad_id) .. ' err=' .. tostring(T.bad_err)
  return table.concat(out, '\n')
end
return 'T07c STARTED'
