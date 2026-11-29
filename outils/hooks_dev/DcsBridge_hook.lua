-- DcsBridge_hook — OUTIL DE DÉVELOPPEMENT (ne fait partie d'aucun mod)
-- À placer dans Saved Games\<DCS>\Scripts\Hooks\ ; DCS doit être relancé une fois après l'installation.
--
-- À chaque chargement de mission, injecte dans le script de mission le pont Lua de dcs-bridge (version VEAF)
-- Saved Games\<DCS>\Scripts\dcs-bridge.lua, configuré sur dcs-serve (127.0.0.1:7777).
-- Plus besoin de déclencheur DO SCRIPT dans les missions (ne pas cumuler les deux : double connexion).
--
-- Prérequis : MissionScripting.lua désanitisé (le pont fait require('socket') dans le script de mission).
-- Retirer ce fichier une fois les tests terminés.

local HOST, PORT = '127.0.0.1', 7777
local BRIDGE = lfs.writedir() .. 'Scripts/dcs-bridge.lua'

local function blog(msg) log.write('DcsBridgeHook', log.INFO, tostring(msg)) end

local function read_file(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local s = f:read('*a')
  f:close()
  return s
end

local callbacks = {}
function callbacks.onMissionLoadEnd()
  local code = read_file(BRIDGE)
  if not code then blog('ERREUR : ' .. BRIDGE .. ' introuvable') return end
  local boot = string.format(
    'if dcsBridge and dcsBridge.__hookLoaded then return end ' ..
    'dcsBridge = { host = %q, port = %d, __hookLoaded = true } ', HOST, PORT) .. code
  local ok, res = pcall(net.dostring_in, 'mission', 'a_do_script(' .. string.format('%q', boot) .. ')')
  blog('injection du pont dans la mission : ' .. tostring(ok) .. ' ' .. tostring(res))
end

local SimApi = Sim or DCS
SimApi.setUserCallbacks(callbacks)
blog('hook chargé (' .. BRIDGE .. ' -> ' .. HOST .. ':' .. PORT .. ')')
