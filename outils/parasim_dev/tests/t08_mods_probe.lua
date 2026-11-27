-- T08 : l'état Lua « gui » de DCS garde-t-il la liste des mods/plugins chargés ?
-- Exécuté dans la mission (sanitisée) ; tout passe par net.dostring_in('gui', ...).
local probe = [[
  local out = {}
  -- 1) globales de type table qui mentionnent un plugin connu (ParaSim, CH47, F-16C...)
  local hits = {}
  for k, v in pairs(_G) do
    if type(v) == 'table' then
      local n, sample = 0, {}
      for kk, vv in pairs(v) do
        n = n + 1
        local s = (type(kk) == 'string' and kk or '') .. ' ' .. (type(vv) == 'table' and tostring(vv.id or vv.name or vv.shortName or '') or tostring(vv))
        if s:find('ParaSim') or s:find('Ch47') or s:find('F%-16') or s:find('CH47') then sample[#sample + 1] = s:sub(1, 60) end
        if n > 3000 then break end
      end
      if #sample > 0 then hits[#hits + 1] = tostring(k) .. ' (' .. n .. ') : ' .. table.concat(sample, ' ; ', 1, math.min(#sample, 4)) end
    end
  end
  out[#out + 1] = 'globales contenant un plugin : ' .. (#hits > 0 and table.concat(hits, ' || ') or 'aucune')
  -- 2) fonctions candidates connues de l'API GUI
  local cands = {}
  for _, path in ipairs({ 'DCS', 'Sim', 'net', 'Export' }) do
    local t = _G[path]
    if type(t) == 'table' then
      for k, v in pairs(t) do
        if type(v) == 'function' and (k:lower():find('plugin') or k:lower():find('mod') or k:lower():find('module') or k:lower():find('install')) then
          cands[#cands + 1] = path .. '.' .. k
        end
      end
    end
  end
  out[#out + 1] = 'fonctions candidates : ' .. (#cands > 0 and table.concat(cands, ', ') or 'aucune')
  return table.concat(out, '\n')
]]
local ok, res = pcall(net.dostring_in, 'gui', probe)
return tostring(ok) .. '\n' .. tostring(res)
