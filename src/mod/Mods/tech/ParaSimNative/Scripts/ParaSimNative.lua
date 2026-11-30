--[[
ParaSimNative 0.3: mission scripting API (works with a sanitized DCS, no MIST, no APIX)

Drops REAL DCS infantry units by parachute using the engine's own mechanism (woCar::initAirDropCar,
Transport.dll). The engine drops without a carrier: the aircraft only provides position, heading and speed.
During the descent, DCS shows its stock "pilot under canopy" model; on landing, the unit is a normal ground
unit again (correct country and coalition).

Visual: types whose stock visual.parachute value is 19 descend under the F-15 PILOT model (white and orange
canopy) on every machine, with nothing installed on the clients:
    'Soldier M4', 'JTAC', 'Paratrooper RPG-16'   (ParaSimNative.F15_TYPES)
Other droppable types ('Infantry AK', 'Paratrooper AKS-74'...) descend under the Su-27 pilot model. Types the
engine cannot drop ('Soldier M249', '2B11 mortar'...) descend as a canopy carrier (GROUP_DEFAULTS.carrierType).

Injected into every mission by Scripts\Hooks\ParaSimNative_hook.lua; the native module paranative.dll
is loaded into the "gui" Lua state and called through net.dostring_in('gui', ...).

Two modes of ParaSimNative.dropGroup (full contract: docs/INTEGRATION.md in the source repository):

  ORIGINAL GROUP mode (troops.name given), since 0.3: the drop is a passage in the life of one group.
    local drop, err = ParaSimNative.dropGroup('C-130 #1', {
        name      = 'Para_Group_1',                  -- unique group name, chosen by the caller
        countryId = country.id.USA,                  -- optional: the aircraft's country by default
        units     = {                                -- ordered; final unit names
          { type = 'Soldier M4',  name = 'Para_Group_1_1' },
          { type = '2B11 mortar', name = 'Para_Group_1_2' },
          { type = 'Soldier M4',  name = 'Para_Group_1_3', besidePrevious = true },  -- does not jump
        },
    }, {
        onGroupLanded = function(result) end,        -- once, after the group is rebuilt (see below)
    })
    -- During the descent each paratrooper already carries its final unit name. When every jumper has
    -- landed, been lost or been refused, the temporary units are removed and the group is rebuilt under
    -- troops.name, each unit at its own landing point, task 'Ground Nothing', no route. Then the signal is
    -- sent: opts.onGroupLanded(result) and the DCS event ParaSimNative.EVENT_GROUP_LANDED.
    -- result: groupName, group (or nil), units (names), points (by unit name), landed, lost, refused,
    --         aircraftUnitName, dropId, duration

  ANONYMOUS mode (0.2 behaviour, no troops.name): one-unit groups stay on the ground as they landed.
    ParaSimNative.dropGroup('C-130 #1', { unitType = 'Soldier M4', count = 10 },
        { onGroupLanded = function(landed, n) end })    -- landed[i] = info for jumper #i (nil if lost)

  drop:cancel()    -- the jumps not done yet are counted as refused
  drop:destroy()   -- cancels and removes everything this drop created; no signal afterwards

  ParaSimNative.ready()  -> true | false, reason
]]

ParaSimNative = ParaSimNative or {}
ParaSimNative.version = '0.3.0'
ParaSimNative.TRACK_STEP = 0.5           -- landing check period (s)
ParaSimNative.DESCENT_RATE = 4.3         -- vertical speed under canopy set by DCS (m/s), for information only
ParaSimNative.EVENT_GROUP_LANDED = 8800  -- id of the DCS event sent when an original group is rebuilt
ParaSimNative.BESIDE_DISTANCE = 1        -- distance of a besidePrevious unit from the unit before it (m)
ParaSimNative.REBUILD_DELAY = 0.1        -- delay between removing the temporary units and rebuilding (s)
local counter, dropCounter = 0, 0

-- types whose stock descent model is the F-15 pilot (visual.parachute = 19)
ParaSimNative.F15_TYPES = { ['Soldier M4'] = true, ['JTAC'] = true, ['Paratrooper RPG-16'] = true }

-- random offsets applied at each jump, relative to the aircraft's state at that moment
ParaSimNative.GROUP_DEFAULTS = {
  count         = 10,    -- anonymous mode, when troops.units is not given
  delay         = 0.5,   -- delay before the first jump (s)
  gapMin        = 0.55,  -- time between two jumps (s), drawn at each jump
  gapMax        = 1.0,
  doors         = 2,     -- 1 or 2 doors (alternating left / right)
  latMin        = 3,     -- offset from the aircraft axis (m)
  latMax        = 8,
  vlatMin       = 1,     -- outward push at the jump (m/s)
  vlatMax       = 2,
  dropMax       = 15,    -- exit altitude: 0 to 15 m BELOW the aircraft
  speedJitter   = 5,     -- +/- m/s on the speed along the axis
  headingJitter = 6,     -- +/- degrees on the direction of the exit speed
  vyMin         = -3,    -- vertical speed added to the aircraft's (m/s)
  vyMax         = 0,
  carrierType   = 'Soldier M4',  -- canopy carrier for the types the engine cannot drop
}

local function log(msg) env.info('[ParaSimNative] ' .. tostring(msg)) end
local function rnd(a, b) return a + math.random() * (b - a) end

local function native_call(code)
  local okCall, res = pcall(net.dostring_in, 'gui', code)
  if not okCall then return false, 'net.dostring_in unavailable: ' .. tostring(res) end
  local st, msg = tostring(res):match('^(%u+)|(.*)$')
  return st == 'OK', msg or tostring(res)
end

local function native_airdrop(objId, p, v)
  return native_call(string.format(
    "if not paranative then return 'ERR|paranative module missing (ParaSimNative hook not loaded?)' end " ..
    "local ok, m = paranative.airdrop(%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f) " ..
    "return (ok and 'OK' or 'ERR') .. '|' .. tostring(m)", objId, p.x, p.y, p.z, v.x, v.y, v.z))
end

-- is the native module loaded and the engine function found? (a positive answer is cached)
local isReady = false
function ParaSimNative.ready()
  if isReady then return true end
  local ok, msg = native_call(
    "if not paranative then return 'ERR|native module not loaded (ParaSimNative hook missing?)' end " ..
    "if not paranative.ready then return 'ERR|native module too old (no paranative.ready)' end " ..
    "local ok, m = paranative.ready() return (ok and 'OK' or 'ERR') .. '|' .. tostring(m)")
  if ok then isReady = true return true end
  return false, msg
end

local function objectId(unit)
  if unit.getObjectID then local ok, id = pcall(unit.getObjectID, unit) if ok and id then return id end end
  return unit.id_
end

-- can the engine drop this type? (non-zero visual.parachute value in the unit database)
local droppableCache = {}
function ParaSimNative.isDroppable(unitType)
  if droppableCache[unitType] == nil then
    local ok, r = pcall(net.dostring_in, 'gui', string.format(
      "for _, u in ipairs(db.Units.Cars.Car) do if u.type == %q then " ..
      "return tostring(u.visual and u.visual.parachute or 0) end end return '0'", unitType))
    droppableCache[unitType] = ok and (tonumber(r) or 0) ~= 0
  end
  return droppableCache[unitType]
end

-- default infantry type: an "F-15 pilot" type, Russian for the red coalition
function ParaSimNative.defaultType(countryId)
  if coalition.getCountryCoalition(countryId) == coalition.side.RED then return 'Paratrooper RPG-16' end
  return 'Soldier M4'
end

-- spawns the unit on the ground below the drop point, then drops it natively
-- opts: groupName, unitName, heading, onLanded(info), onLost(unitName)
function ParaSimNative.drop(unitType, countryId, point, velocity, opts)
  opts = opts or {}
  velocity = velocity or { x = 0, y = 0, z = 0 }
  counter = counter + 1
  local gName = opts.groupName or string.format('ParaSimNative_%d_%d', math.floor(timer.getTime()), counter)
  local uName = opts.unitName or (gName .. '_1')
  local okAdd, err = pcall(coalition.addGroup, countryId, Group.Category.GROUND, {
    name = gName, task = 'Ground Nothing',
    route = { points = { { x = point.x, y = point.z, type = 'Turning Point', action = 'Off Road', speed = 0 } } },
    units = { { name = uName, type = unitType, x = point.x, y = point.z, heading = opts.heading or 0, skill = 'Average' } },
  })
  if not okAdd then return nil, 'cannot spawn the unit: ' .. tostring(err) end
  local unit = Unit.getByName(uName)
  if not unit then return nil, 'unit not found after spawn' end

  local okDrop, msg = native_airdrop(objectId(unit), point, velocity)
  if not okDrop then
    log('drop failed: ' .. msg)
    pcall(function() Group.getByName(gName):destroy() end)
    return nil, msg
  end

  -- tracking: landed when the unit is on the ground (less than 1.5 m) and no longer descending
  local t0 = timer.getTime()
  timer.scheduleFunction(function(_, t)
    local u = Unit.getByName(uName)
    if not u or not u:isExist() then
      if opts.onLost then pcall(opts.onLost, uName) end
      return nil
    end
    local p, v = u:getPoint(), u:getVelocity()
    local agl = p.y - land.getHeight({ x = p.x, y = p.z })
    if agl < 1.5 and math.abs(v.y) < 0.5 then
      local info = { unitName = uName, groupName = gName, point = p, time = timer.getTime() - t0, country = countryId }
      if opts.onLanded then
        local okCb, e = pcall(opts.onLanded, info)
        if not okCb then log('onLanded: ' .. tostring(e)) end
      end
      return nil
    end
    if timer.getTime() - t0 > 1800 then log(uName .. ': tracking given up (30 min)') return nil end
    return t + ParaSimNative.TRACK_STEP
  end, nil, timer.getTime() + ParaSimNative.TRACK_STEP)
  return uName
end

-- ---------------------------------------------------------------------------------------------------------
-- Group drop from an aircraft
-- ---------------------------------------------------------------------------------------------------------
local GroupDrop = {}
GroupDrop.__index = GroupDrop

-- cancels the jumps not done yet; they are reported with the given status ('refused' by default)
function GroupDrop:cancel(status)
  local pending = {}
  for k, id in pairs(self.timers) do pcall(timer.removeFunction, id) pending[#pending + 1] = k end
  self.timers = {}
  self.cancelled = true
  table.sort(pending)
  for _, k in ipairs(pending) do self:report(k, status or 'refused') end
end

-- cancels, then removes every unit this drop created (temporary units and rebuilt group); no signal afterwards
function GroupDrop:destroy()
  self.destroyed = true
  self:cancel()
  for _, gName in ipairs(self.groups) do
    local g = Group.getByName(gName)
    if g then pcall(g.destroy, g) end
  end
  if self.rebuiltGroup then
    local g = Group.getByName(self.rebuiltGroup)
    if g then pcall(g.destroy, g) end
  end
end

-- records the final status of jumper k ('landed', 'lost' or 'refused'), once
function GroupDrop:report(k, status, info)
  if self.status[k] then return end
  self.status[k] = status
  if info then self.landed[k] = info end
  self.finished = self.finished + 1
  if self.finished == self.jumperCount and not self.destroyed then self:onAllDone() end
end

-- position, speed and flight direction of the aircraft at the time of the jump
local function transporterState(name)
  local obj = Unit.getByName(name)
  if not obj or not obj:isExist() then return nil end
  local p, v = obj:getPoint(), obj:getVelocity()
  local hv = math.sqrt(v.x * v.x + v.z * v.z)
  local dirx, dirz
  if hv > 1 then dirx, dirz = v.x / hv, v.z / hv
  else local pos = obj:getPosition() dirx, dirz = pos.x.x, pos.x.z end
  return obj, p, v, dirx, dirz
end

-- schedules the jumps; jumpers[k] = { index, unitType, unitName (or nil), entry }
local function scheduleJumps(drop, s, aircraftName, countryId, jumpers)
  local t = s.delay
  for k, j in ipairs(jumpers) do
    local id = timer.scheduleFunction(function()
      drop.timers[k] = nil
      if drop.cancelled then return nil end
      local tr, tp, tv, dirx, dirz = transporterState(aircraftName)
      if not tr then
        log(drop.prefix .. ': aircraft ' .. tostring(aircraftName) .. ' gone, remaining jumpers lost')
        drop.timers[k] = 0   -- so that cancel() reports this jumper too
        drop:cancel('lost')
        return nil
      end
      drop.firstJump = drop.firstJump or timer.getTime()
      -- door (alternating left / right), offset from the axis, altitude only downwards
      local side = (s.doors >= 2) and ((k % 2 == 1) and -1 or 1) or 1
      local px, pz = -dirz, dirx
      local lat = side * rnd(s.latMin, s.latMax)
      local p = { x = tp.x + px * lat, y = tp.y - rnd(0, s.dropMax), z = tp.z + pz * lat }
      -- aircraft speed, turned by +/- headingJitter, +/- speedJitter along the axis, lateral and vertical push
      local hv = math.sqrt(tv.x * tv.x + tv.z * tv.z) + rnd(-s.speedJitter, s.speedJitter)
      local a = math.atan2(dirz, dirx) + math.rad(rnd(-s.headingJitter, s.headingJitter))
      local vlat = side * rnd(s.vlatMin, s.vlatMax)
      local v = { x = math.cos(a) * hv + px * vlat, y = tv.y + rnd(s.vyMin, s.vyMax), z = math.sin(a) * hv + pz * vlat }

      -- a type the engine cannot drop descends as a canopy carrier
      local dropType = ParaSimNative.isDroppable(j.unitType) and j.unitType or s.carrierType
      local gName = string.format('%s_%02d', drop.prefix, k)
      local uName, err = ParaSimNative.drop(dropType, countryId, p, v, {
        groupName = gName, unitName = j.unitName, heading = a,
        onLanded = function(info)
          info.index, info.unitType, info.droppedType, info.troop = j.index, j.unitType, dropType, j.entry
          if s.onLanded then
            local okCb, e = pcall(s.onLanded, info)
            if not okCb then log('onLanded: ' .. tostring(e)) end
          end
          drop:report(k, 'landed', info)
        end,
        onLost = function() drop:report(k, 'lost') end,
      })
      if uName then
        drop.units[#drop.units + 1] = uName
        drop.groups[#drop.groups + 1] = gName
        if s.onExit then pcall(s.onExit, j.index, uName) end
      else
        log(string.format('%s: jump %d refused: %s', drop.prefix, k, tostring(err)))
        drop:report(k, 'refused')
      end
      return nil
    end, nil, timer.getTime() + t)
    drop.timers[k] = id
    t = t + rnd(s.gapMin, s.gapMax)
  end
end

-- sends the DCS event to every registered handler, each one protected
local function sendEvent(result)
  local ev = { id = ParaSimNative.EVENT_GROUP_LANDED, time = timer.getTime() }
  for k, v in pairs(result) do ev[k] = v end
  if type(world.eventHandlers) == 'table' then
    for _, h in pairs(world.eventHandlers) do
      local ok, e = pcall(function() h:onEvent(ev) end)
      if not ok then log('event handler error: ' .. tostring(e)) end
    end
  else
    local ok, e = pcall(world.onEvent, ev)
    if not ok then log('world.onEvent: ' .. tostring(e)) end
  end
end

-- ORIGINAL GROUP mode: removes the temporary units, rebuilds the group, sends the signal
local function rebuildOriginal(drop, g, countryId, s, aircraftName)
  -- a unit killed on the ground before the rebuild is lost
  local landedAt = {}   -- group.units index -> landing point
  for k, j in ipairs(drop.jumpers) do
    if drop.status[k] == 'landed' then
      local u = Unit.getByName(j.unitName)
      if u and u:isExist() then landedAt[j.index] = drop.landed[k].point
      else drop.status[k] = 'lost' end
    end
  end
  local counts = { landed = 0, lost = 0, refused = 0 }
  for k = 1, drop.jumperCount do counts[drop.status[k]] = counts[drop.status[k]] + 1 end

  -- 1) remove the temporary units: two units cannot carry the same name
  for _, gName in ipairs(drop.groups) do
    local tg = Group.getByName(gName)
    if tg then pcall(tg.destroy, tg) end
  end

  timer.scheduleFunction(function()
    if drop.destroyed then return nil end
    -- 2) rebuild under the original name, each unit at its own landing point, no route
    local units, names, points, placed = {}, {}, {}, {}
    for i, e in ipairs(g.units) do
      local pt
      if e.besidePrevious then
        local prev = placed[i - 1]
        if prev then
          local a = rnd(0, 2 * math.pi)
          local x, z = prev.x + math.cos(a) * ParaSimNative.BESIDE_DISTANCE, prev.z + math.sin(a) * ParaSimNative.BESIDE_DISTANCE
          pt = { x = x, y = land.getHeight({ x = x, y = z }), z = z }
        end
      else
        pt = landedAt[i]
      end
      if pt then
        placed[i] = pt
        units[#units + 1] = { type = e.type, name = e.name, skill = e.skill or 'Average',
                              x = pt.x, y = pt.z, heading = rnd(0, 2 * math.pi) }
        names[#names + 1] = e.name
        points[e.name] = pt
      end
    end
    local group = nil
    if #units > 0 then
      local ok, err = pcall(coalition.addGroup, countryId, Group.Category.GROUND,
        { name = g.name, task = 'Ground Nothing', units = units })
      if ok then
        group = Group.getByName(g.name)
        drop.rebuiltGroup = g.name
      else
        log(string.format('%s: cannot rebuild group %s: %s', drop.prefix, g.name, tostring(err)))
      end
    end
    if not group then names, points = {}, {} end
    -- 3) signal
    local result = {
      groupName = g.name, group = group, units = names, points = points,
      landed = counts.landed, lost = counts.lost, refused = counts.refused,
      aircraftUnitName = aircraftName, dropId = drop.id,
      duration = drop.firstJump and (timer.getTime() - drop.firstJump) or 0,
    }
    drop.result = result
    log(string.format('group %s rebuilt: %d units (landed %d, lost %d, refused %d)',
      g.name, #names, counts.landed, counts.lost, counts.refused))
    if s.onGroupLanded then
      local okCb, e = pcall(s.onGroupLanded, result)
      if not okCb then log('onGroupLanded: ' .. tostring(e)) end
    end
    sendEvent(result)
    return nil
  end, nil, timer.getTime() + ParaSimNative.REBUILD_DELAY)
end

-- checks an original group description; returns the jumpers or nil, message
local function checkOriginal(g)
  if type(g.name) ~= 'string' or g.name == '' then return nil, 'group name missing' end
  if Group.getByName(g.name) then return nil, 'group ' .. g.name .. ' already exists' end
  if type(g.units) ~= 'table' or #g.units == 0 then return nil, 'no unit in group ' .. g.name end
  local seen, jumpers = {}, {}
  for i, e in ipairs(g.units) do
    if type(e) ~= 'table' or type(e.type) ~= 'string' or type(e.name) ~= 'string' or e.name == '' then
      return nil, string.format('unit #%d: type and name are required', i)
    end
    if seen[e.name] then return nil, 'duplicate unit name ' .. e.name end
    if Unit.getByName(e.name) then return nil, 'unit ' .. e.name .. ' already exists' end
    seen[e.name] = true
    if e.besidePrevious then
      if i == 1 then return nil, 'the first unit cannot be besidePrevious' end
    else
      jumpers[#jumpers + 1] = { index = i, unitType = e.type, unitName = e.name, entry = e }
    end
  end
  return jumpers
end

function ParaSimNative.dropGroup(transporterObjectName, troops, opts)
  troops, opts = troops or {}, opts or {}
  local s = {}
  for k, v in pairs(ParaSimNative.GROUP_DEFAULTS) do s[k] = v end
  for k, v in pairs(opts) do s[k] = v end

  local okReady, why = ParaSimNative.ready()
  if not okReady then return nil, 'ParaSimNative not ready: ' .. tostring(why) end
  local obj = transporterState(transporterObjectName)
  if not obj then return nil, 'aircraft not found: ' .. tostring(transporterObjectName) end
  local countryId = troops.countryId or obj:getCountry()

  local original = troops.name ~= nil
  local jumpers
  if original then
    local err
    jumpers, err = checkOriginal(troops)
    if not jumpers then return nil, err end
  else
    local list = troops.units
    if not list then
      list = {}
      for i = 1, troops.count or s.count do list[i] = troops.unitType or ParaSimNative.defaultType(countryId) end
    end
    jumpers = {}
    for i, e in ipairs(list) do
      jumpers[i] = { index = i, unitType = type(e) == 'table' and e.type or e, entry = e }
    end
  end
  local n = #jumpers
  if n == 0 then return nil, 'no paratrooper' end

  dropCounter = dropCounter + 1
  local prefix = opts.groupPrefix or string.format('ParaSimNative_G%d_%d', math.floor(timer.getTime()), dropCounter)
  local drop = setmetatable({ id = dropCounter, prefix = prefix, units = {}, groups = {}, timers = {}, status = {},
    landed = {}, jumpers = jumpers, jumperCount = n, count = n, finished = 0, cancelled = false }, GroupDrop)

  if original then
    function drop.onAllDone(d) rebuildOriginal(d, troops, countryId, s, transporterObjectName) end
  else
    function drop.onAllDone(d)
      if s.onGroupLanded then
        local okCb, e = pcall(s.onGroupLanded, d.landed, n)
        if not okCb then log('onGroupLanded: ' .. tostring(e)) end
      end
    end
  end

  scheduleJumps(drop, s, transporterObjectName, countryId, jumpers)
  log(string.format('drop %d (%s): %d paratroopers from %s%s', drop.id, prefix, n, tostring(transporterObjectName),
    original and (' as group ' .. troops.name) or ''))
  return drop
end

log('mission API loaded, version ' .. ParaSimNative.version)
