-- ParaSimNative — hook, à placer dans Saved Games\<DCS>\Scripts\Hooks\
-- À chaque chargement de mission :
--   1) charge Mods\tech\ParaSimNative\bin\paranative.dll dans l'état Lua « gui »
--      (les hooks ont leur propre état Lua : on passe par net.dostring_in('gui', ...)) ;
--   2) injecte l'API Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua dans le script de mission.

local MOD_DIR = lfs.writedir() .. 'Mods/tech/ParaSimNative/'
local function plog(msg) log.write('ParaSimNative', log.INFO, tostring(msg)) end

local GUI_LOADER = [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSimNative/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paranative')
  if ok and m then paranative = m return 'OK ' .. m.version() end
  return 'KO ' .. tostring(m)
]]

local function read_file(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local s = f:read('*a')
  f:close()
  return s
end

local callbacks = {}
function callbacks.onMissionLoadEnd()
  local ok, res = pcall(net.dostring_in, 'gui', GUI_LOADER)
  plog('module natif (état gui) : ' .. tostring(ok) .. ' ' .. tostring(res))
  local code = read_file(MOD_DIR .. 'Scripts/ParaSimNative.lua')
  if not code then plog('ERREUR : Scripts/ParaSimNative.lua introuvable') return end
  local okInj, r2 = pcall(net.dostring_in, 'mission', 'a_do_script(' .. string.format('%q', code) .. ')')
  plog('injection API mission : ' .. tostring(okInj) .. ' ' .. tostring(r2))
end

local SimApi = Sim or DCS
SimApi.setUserCallbacks(callbacks)
plog('hook chargé (' .. MOD_DIR .. ')')
