-- T03a : chargement du module natif paraspawn + sondage des descripteurs (aucun effet de bord)
local dir = 'C:/Users/aling/tools/parasim_dev/native/'
if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
local ok, ps = pcall(require, 'paraspawn')
if not ok then return 'require KO: ' .. tostring(ps) end
local r = { ps.version() }
for _, n in ipairs({ 'CH47_Marines', 'LUU_2B', 'NOM_INEXISTANT' }) do
  local a, b = ps.probe(n)
  r[#r + 1] = n .. ' -> ' .. tostring(a) .. ' | ' .. tostring(b)
end
return table.concat(r, '\n')
