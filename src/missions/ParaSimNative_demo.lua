--[[
ParaSimNative 0.2: demo script (embedded in ParaSimNative_Test.miz)

Each coalition flies an AI aircraft along Batumi runway 31 (400 m AGL, 70 m/s); approaching the middle of
the runway, it drops its group of 10 paratroopers (ParaSimNative.dropGroup):
  blue    : C-130   (USA),             10 x 'Soldier M4'          on the axis
  red     : An-26B  (Russia),          10 x 'Paratrooper RPG-16'  300 m left of the axis
  neutral : C-130   (first neutral),   10 x 'Soldier M4'          300 m right of the axis
All descend under DCS's stock F-15 pilot model. The aircraft are removed 90 s after the drop.
Triggered at 10, 20 and 30 s; F10 menu "ParaSimNative": restart, drop from your own aircraft, remove all.
Requires the ParaSimNative mod on the machine running the mission (server).
]]

ParaSimNativeDemo = { drops = {} }

local COUNT, AGL, SPEED, RUN_IN = 10, 400, 70, 3000

local function msg(text, d) trigger.action.outText('[ParaSimNative] ' .. text, d or 10) end

local function neutralCountry()
  for _, id in pairs(country.id) do
    if coalition.getCountryCoalition(id) == coalition.side.NEUTRAL then return id end
  end
end

local SIDES = {
  blue    = { label = 'blue',    aircraft = 'C-130',  country = function() return country.id.USA end,    offset = 0 },
  red     = { label = 'red',     aircraft = 'An-26B', country = function() return country.id.RUSSIA end, offset = -300 },
  neutral = { label = 'neutral', aircraft = 'C-130',  country = neutralCountry,                           offset = 300 },
}
local seq = 0

local function startDrop(transporterName, label)
  local d, err = ParaSimNative.dropGroup(transporterName, { count = COUNT }, {
    onGroupLanded = function(landed, n)
      local down = 0
      for i = 1, n do if landed[i] then down = down + 1 end end
      msg(string.format('%s group: %d paratroopers on the ground', label, down))
    end,
  })
  if not d then msg(label .. ' drop refused: ' .. tostring(err), 20) return end
  table.insert(ParaSimNativeDemo.drops, d)
  msg(string.format('%s drop: %d paratroopers from %s', label, COUNT, transporterName))
  return d
end

-- AI aircraft along runway 31, drop when approaching the middle of the runway
function ParaSimNativeDemo.drop(side)
  local s = SIDES[side]
  if not s then msg('unknown coalition: ' .. tostring(side)) return end
  if not (ParaSimNative and ParaSimNative.dropGroup) then
    msg('ParaSimNative 0.2 mod missing on this machine: ' .. s.label .. ' drop not possible', 20)
    return
  end
  local cid = s.country()
  if not cid then msg('no ' .. s.label .. ' country in the mission') return end
  local rw = Airbase.getByName('Batumi'):getRunways()[1]
  local h = -rw.course                                -- getRunways returns minus the true heading
  local dx, dz, px, pz = math.cos(h), math.sin(h), -math.sin(h), math.cos(h)
  local cx, cz = rw.position.x + px * s.offset, rw.position.z + pz * s.offset   -- aim point
  local x0, z0 = cx - dx * RUN_IN, cz - dz * RUN_IN
  local x1, z1 = cx + dx * RUN_IN, cz + dz * RUN_IN
  local alt = land.getHeight({ x = cx, y = cz }) + AGL
  seq = seq + 1
  local gName = string.format('ParaSimNative_demo_%s_%d', side, seq)
  local wp = function(x, z) return { x = x, y = z, alt = alt, alt_type = 'BARO', speed = SPEED, type = 'Turning Point',
    action = 'Turning Point', task = { id = 'ComboTask', params = { tasks = {} } } } end
  local ok, err = pcall(coalition.addGroup, cid, Group.Category.AIRPLANE, {
    name = gName, task = 'Transport',
    route = { points = { wp(x0, z0), wp(x1, z1) } },
    units = { { name = gName .. '_1', type = s.aircraft, x = x0, y = z0, alt = alt, alt_type = 'BARO',
                speed = SPEED, heading = h, skill = 'High', payload = { pylons = {}, fuel = 5000, flare = 0, chaff = 0, gun = 0 } } },
  })
  if not ok then msg('cannot spawn the ' .. s.label .. ' aircraft: ' .. tostring(err), 20) return end
  local uName = gName .. '_1'
  msg(string.format('%s %s inbound to Batumi (runway 31 axis, %d m AGL)', s.label, s.aircraft, AGL))
  -- starts the drop 250 m before the aim point (half of the group before it, half after)
  timer.scheduleFunction(function(_, t)
    local u = Unit.getByName(uName)
    if not u or not u:isExist() then return nil end
    local p = u:getPoint()
    local along = (p.x - cx) * dx + (p.z - cz) * dz
    if along > -250 then
      startDrop(uName, s.label)
      timer.scheduleFunction(function() local g = Group.getByName(gName) if g then g:destroy() end end, nil, t + 90)
      return nil
    end
    return t + 0.2
  end, nil, timer.getTime() + 1)
end

function ParaSimNativeDemo.dropAll()
  ParaSimNativeDemo.drop('blue')
  ParaSimNativeDemo.drop('red')
  ParaSimNativeDemo.drop('neutral')
end

-- drop from the player's aircraft (F10 menu of the player's group)
function ParaSimNativeDemo.dropFromPlayer(unitName)
  if not (ParaSimNative and ParaSimNative.dropGroup) then msg('ParaSimNative 0.2 mod missing', 20) return end
  startDrop(unitName, 'player')
end

function ParaSimNativeDemo.clear()
  local n = 0
  for _, d in ipairs(ParaSimNativeDemo.drops) do n = n + #d.units d:destroy() end
  ParaSimNativeDemo.drops = {}
  msg(n .. ' paratroopers removed')
end

-- F10 menu
local root = missionCommands.addSubMenu('ParaSimNative')
missionCommands.addCommand('Restart the 3 AI drops', root, ParaSimNativeDemo.dropAll)
missionCommands.addCommand('Blue AI drop', root, ParaSimNativeDemo.drop, 'blue')
missionCommands.addCommand('Red AI drop', root, ParaSimNativeDemo.drop, 'red')
missionCommands.addCommand('Neutral AI drop', root, ParaSimNativeDemo.drop, 'neutral')
missionCommands.addCommand('Remove all paratroopers', root, ParaSimNativeDemo.clear)
for _, gName in ipairs({ 'Observer', 'Observer MP' }) do
  local g = Group.getByName(gName)
  if g then
    local sub = missionCommands.addSubMenuForGroup(g:getID(), 'ParaSimNative - my aircraft')
    missionCommands.addCommandForGroup(g:getID(), 'Drop 10 paratroopers from my aircraft', sub,
      ParaSimNativeDemo.dropFromPlayer, gName .. '-1')
  end
end

msg('demo loaded: AI drops at 10, 20 and 30 s; F10 menu > ParaSimNative', 15)
