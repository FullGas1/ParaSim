-- ParaSim — hook, à placer dans Saved Games\<DCS>\Scripts\Hooks\
-- 1) charge le module natif Mods\tech\ParaSim\bin\paraspawn.dll dans l'état Lua « gui »
--    (require y est toujours disponible, même si MissionScripting.lua est sanitisé) ;
-- 2) injecte l'API de mission Mods\tech\ParaSim\Scripts\ParaSim.lua dans chaque mission chargée.
--
-- Constat (test du 2026-11-27) : les hooks tournent dans leur propre état Lua, distinct de l'état
-- « gui » joignable par net.dostring_in. Un require fait ici n'est donc pas visible de la mission :
-- on charge le module DANS l'état gui via net.dostring_in('gui', ...).

local MOD_DIR = lfs.writedir() .. 'Mods/tech/ParaSim/'

local function plog(msg) log.write('ParaSim', log.INFO, tostring(msg)) end

-- code exécuté dans l'état gui : charge la DLL et publie la globale « paraspawn »
local GUI_LOADER = [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSim/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paraspawn')
  if ok and m then paraspawn = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]]

local function load_native_in_gui()
  local ok, res = pcall(net.dostring_in, 'gui', GUI_LOADER)
  plog('module natif (état gui) : ' .. tostring(ok) .. ' ' .. tostring(res))
  return ok and tostring(res):find('^OK') ~= nil
end

local function read_file(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local s = f:read('*a')
  f:close()
  return s
end

local callbacks = {}

function callbacks.onMissionLoadEnd()
  -- 1) module natif (idempotent : un second require renvoie le module déjà chargé)
  load_native_in_gui()
  -- 2) API de mission
  local code = read_file(MOD_DIR .. 'Scripts/ParaSim.lua')
  if not code then plog('ERREUR : Scripts/ParaSim.lua introuvable') return end
  local okInj, res = pcall(net.dostring_in, 'mission', 'a_do_script(' .. string.format('%q', code) .. ')')
  plog('injection API mission : ' .. tostring(okInj) .. ' ' .. tostring(res))
end

-- la doc ED nomme la table « Sim », les hooks existants (PMH) utilisent « DCS » : on accepte les deux
local SimApi = Sim or DCS
SimApi.setUserCallbacks(callbacks)
plog('hook chargé (' .. MOD_DIR .. ')')
