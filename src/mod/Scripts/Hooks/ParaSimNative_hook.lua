-- ParaSimNative hook: copy into Saved Games\<DCS>\Scripts\Hooks\
-- On every mission load:
--   1) loads Mods\tech\ParaSimNative\bin\paranative.dll into the "gui" Lua state
--      (hooks have their own Lua state: the "gui" state is reached through net.dostring_in('gui', ...));
--   2) injects the API Mods\tech\ParaSimNative\Scripts\ParaSimNative.lua into the mission scripting environment.

local MOD_DIR = lfs.writedir() .. 'Mods/tech/ParaSimNative/'
local function plog(msg) log.write('ParaSimNative', log.INFO, tostring(msg)) end

local GUI_LOADER = [[
  local dir = lfs.writedir() .. 'Mods/tech/ParaSimNative/bin/'
  if not package.cpath:find(dir, 1, true) then package.cpath = package.cpath .. ';' .. dir .. '?.dll' end
  local ok, m = pcall(require, 'paranative')
  if ok and m then paranative = m return 'OK ' .. m.version() end
  return 'FAILED ' .. tostring(m)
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
  plog('native module (gui state): ' .. tostring(ok) .. ' ' .. tostring(res))
  local code = read_file(MOD_DIR .. 'Scripts/ParaSimNative.lua')
  if not code then plog('ERROR: Scripts/ParaSimNative.lua not found') return end
  local okInj, r2 = pcall(net.dostring_in, 'mission', 'a_do_script(' .. string.format('%q', code) .. ')')
  plog('mission API injection: ' .. tostring(okInj) .. ' ' .. tostring(r2))
end

local SimApi = Sim or DCS
SimApi.setUserCallbacks(callbacks)
plog('hook loaded (' .. MOD_DIR .. ')')
