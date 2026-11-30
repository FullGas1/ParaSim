--[[
ParaSimNative 0.3: demo script (embedded in ParaSimNative_Test.miz)

Each coalition flies an AI aircraft along Batumi runway 31 (400 m AGL, 70 m/s); approaching the middle of
the runway, it drops a group of 10 paratroopers in ORIGINAL GROUP mode (ParaSimNative.dropGroup with a group
name): the group is rebuilt under its name on the ground, each unit at its own landing point.
  blue    : C-130   (USA),             10 x 'Soldier M4'          on the axis
  red     : An-26B  (Russia),          10 x 'Paratrooper RPG-16'  300 m left of the axis
  neutral : C-130   (first neutral),   10 x 'Soldier M4'          300 m right of the axis
All descend under DCS's stock F-15 pilot model. The aircraft are removed 90 s after the drop.
Triggered at 10, 20 and 30 s; F10 menu "ParaSimNative": restart, remove all.
F10 menu "ParaSimNative - my aircraft": drop a mixed group (2 Soldier M4, Soldier M249, Soldier RPG, JTAC,
2B11 mortar and its crew member placed beside it) from your own aircraft.
Requires the ParaSimNative mod (0.3 or later) on the machine running the mission (server).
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
local seq, dropSeq = 0, 0

local MIXED = { 'Soldier M4', 'Soldier M4', 'Soldier M249', 'Soldier RPG', 'JTAC', '2B11 mortar' }

local function available()
  if not (ParaSimNative and ParaSimNative.ready and ParaSimNative.version >= '0.3') then
    return false, 'ParaSimNative 0.3 mod missing on this machine'
  end
  return ParaSimNative.ready()
end

-- units: list of types; withCrew: adds a crew member beside each mortar
local function startDrop(transporterName, label, types, withCrew)
  dropSeq = dropSeq + 1
  local gName = string.format('Para_%s_%d', label, dropSeq)
  local units = {}
  for _, t in ipairs(types) do
    units[#units + 1] = { type = t, name = string.format('%s_%d', gName, #units + 1) }
    if withCrew and t == '2B11 mortar' then
      units[#units + 1] = { type = 'Soldier M4', name = string.format('%s_%d', gName, #units + 1), besidePrevious = true }
    end
  end
  local d, err = ParaSimNative.dropGroup(transporterName, { name = gName, units = units }, {
    onGroupLanded = function(r)
      msg(string.format('%s: group %s rebuilt with %d units (landed %d, lost %d, refused %d) in %.0f s',
        label, r.groupName, #r.units, r.landed, r.lost, r.refused, r.duration), 20)
    end,
  })
  if not d then msg(label .. ' drop refused: ' .. tostring(err), 20) return end
  table.insert(ParaSimNativeDemo.drops, d)
  msg(string.format('%s drop: group %s (%d units) from %s', label, gName, #units, transporterName))
  return d
end

-- other scripts can listen to the signal as a DCS event
world.addEventHandler({ onEvent = function(_, e)
  if ParaSimNative and e.id == ParaSimNative.EVENT_GROUP_LANDED then
    env.info(string.format('[ParaSimNativeDemo] event: group %s down, %d units', e.groupName, #e.units))
  end
end })

-- AI aircraft along runway 31, drop when approaching the middle of the runway
function ParaSimNativeDemo.drop(side)
  local s = SIDES[side]
  if not s then msg('unknown coalition: ' .. tostring(side)) return end
  local ok, why = available()
  if not ok then msg(s.label .. ' drop not possible: ' .. tostring(why), 20) return end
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
      local types = {}
      for i = 1, COUNT do types[i] = ParaSimNative.defaultType(cid) end
      startDrop(uName, s.label, types)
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
  local ok, why = available()
  if not ok then msg('drop not possible: ' .. tostring(why), 20) return end
  startDrop(unitName, 'player', MIXED, true)
end

function ParaSimNativeDemo.clear()
  local n = 0
  for _, d in ipairs(ParaSimNativeDemo.drops) do d:destroy() n = n + 1 end
  ParaSimNativeDemo.drops = {}
  msg(n .. ' drops removed')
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
    missionCommands.addCommandForGroup(g:getID(), 'Drop a mixed group from my aircraft', sub,
      ParaSimNativeDemo.dropFromPlayer, gName .. '-1')
  end
end

msg('demo loaded: AI drops at 10, 20 and 30 s; F10 menu > ParaSimNative', 15)
