-- ParaSimDev_bridge — OUTIL DE DÉVELOPPEMENT (ne fait pas partie du mod ParaSim)
-- Pont vers dcs-serve (127.0.0.1:7777) exécuté dans l'environnement des hooks, où LuaSocket est
-- toujours disponible : permet de piloter les tests même quand MissionScripting.lua est sanitisé.
-- Les commandes « exec » sont exécutées dans le script de mission via
--   net.dostring_in('mission', 'return a_do_script(<code>)')
-- Retirer ce fichier une fois les tests terminés.

local HOST, PORT = '127.0.0.1', 7777
package.path  = package.path  .. ';.\\LuaSocket\\?.lua'
package.cpath = package.cpath .. ';.\\LuaSocket\\?.dll'
local okSock, socket = pcall(require, 'socket')

local function dlog(msg) log.write('ParaSimDev', log.INFO, tostring(msg)) end
if not okSock then dlog('LuaSocket indisponible : ' .. tostring(socket)) return end

local conn, rxbuf, txbuf = nil, '', ''
local lastTry, backoff = -1e9, 1

local function enqueue(t) txbuf = txbuf .. net.lua2json(t) .. '\n' end

local function exec_in_mission(code)
  -- Constat 2026-11-27 : a_do_script n'y renvoie pas la valeur du chunk (contrairement à la doc ED).
  -- Le code exécuté dans le script de mission dépose donc son résultat dans l'état « gui »
  -- (net.dostring_in('gui', ...), disponible même sanitisé), d'où on le relit ensuite.
  local inner = 'local f, e = loadstring(' .. string.format('%q', code) .. ') local res ' ..
                'if not f then res = "ERR|" .. tostring(e) else ' ..
                'local ok, r = pcall(f) res = (ok and "OK|" or "ERR|") .. tostring(r == nil and "" or r) end ' ..
                'net.dostring_in("gui", "ParaSimDev_last = " .. string.format("%q", res))'
  pcall(net.dostring_in, 'gui', 'ParaSimDev_last = "ERR|pas de réponse du script de mission"')
  local ok, err = pcall(net.dostring_in, 'mission', 'a_do_script(' .. string.format('%q', inner) .. ')')
  if not ok then return nil, tostring(err) end
  local okR, res = pcall(net.dostring_in, 'gui', 'return ParaSimDev_last')
  if not okR then return nil, tostring(res) end
  local st, body = tostring(res):match('^(%u+)|(.*)$')
  if st == 'OK' then return body, nil end
  return nil, body or tostring(res)
end

local function handle(line)
  local ok, msg = pcall(net.json2lua, line)
  if not ok or type(msg) ~= 'table' then return end
  if msg.action == 'exec' then
    local result, err = exec_in_mission(msg.payload and msg.payload.code or '')
    enqueue({ id = msg.id, result = result, error = err })
  elseif msg.id then
    enqueue({ id = msg.id, error = 'action non gérée par ParaSimDev_bridge : ' .. tostring(msg.action) })
  end
end

local function step()
  local now = os.clock()
  if not conn then
    if now - lastTry < backoff then return end
    lastTry = now
    local c = socket.tcp()
    c:settimeout(0.5)
    local ok = c:connect(HOST, PORT)
    if not ok then c:close() backoff = math.min(backoff * 2, 30) return end
    c:settimeout(0)
    conn, backoff = c, 1
    enqueue({ type = 'handshake', frameworks = { parasimdev = '1' } })
    enqueue({ type = 'full_refresh', units = {} })
    dlog('connecté à dcs-serve')
  end
  if txbuf ~= '' then
    local sent, err, partial = conn:send(txbuf)
    local n = sent or partial or 0
    txbuf = txbuf:sub(n + 1)
    if err == 'closed' then conn:close() conn = nil dlog('déconnecté') return end
  end
  local data, err, partial = conn:receive('*a')
  local chunk = data or partial
  if chunk and #chunk > 0 then rxbuf = rxbuf .. chunk end
  if err == 'closed' then conn:close() conn = nil dlog('déconnecté') return end
  while true do
    local line, rest = rxbuf:match('^(.-)\n(.*)$')
    if not line then break end
    rxbuf = rest
    handle(line)
  end
end

local lastRefresh = 0
local cb = {}
function cb.onSimulationFrame()
  local ok, e = pcall(step)
  if not ok then dlog('erreur : ' .. tostring(e)) conn = nil end
  if conn and os.clock() - lastRefresh > 5 then
    lastRefresh = os.clock()
    enqueue({ type = 'full_refresh', units = {} })   -- garde la connexion « fraîche » côté dcs-serve
  end
end
function cb.onSimulationStop() if conn then conn:close() conn = nil end end
local SimApi = Sim or DCS
SimApi.setUserCallbacks(cb)
dlog('chargé')
