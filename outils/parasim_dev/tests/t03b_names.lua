-- T03b : recherche de la forme de nom attendue par la base d'armes (aucun effet de bord)
local ok, ps = pcall(require, 'paraspawn')
if not ok then return 'require KO: ' .. tostring(ps) end
local r = {}
for _, base in ipairs({ 'CH47_Marines', 'LUU_2B' }) do
  for _, n in ipairs({ 'weapons.bombs.' .. base, 'weapons.bombs.' .. base:upper(), 'weapons.missiles.' .. base, 'bombs.' .. base }) do
    local a, b = ps.probe(n)
    r[#r + 1] = n .. ' -> ' .. tostring(a) .. ' | ' .. tostring(b):sub(1, 90)
  end
end
return table.concat(r, '\n')
