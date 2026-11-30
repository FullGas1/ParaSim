--[[
ParaSimNative 0.2: mission scripting API (works with a sanitized DCS, no MIST, no APIX)

Drops REAL DCS infantry units by parachute using the engine's own mechanism (woCar::initAirDropCar,
Transport.dll). The engine drops without a carrier: the aircraft only provides position, heading and speed.
During the descent, DCS shows its stock "pilot under canopy" model; on landing, the unit is a normal ground
unit again (correct country and coalition). What happens on the ground is up to the calling script.

Visual: types whose stock visual.parachute value is 19 descend under the F-15 PILOT model (white and orange
canopy) on every machine, with nothing installed on the clients:
    'Soldier M4', 'JTAC', 'Paratrooper RPG-16'   (ParaSimNative.F15_TYPES)
Other droppable types ('Infantry AK', 'Paratrooper AKS-74'...) descend under the Su-27 pilot model.

Injected into every mission by Scripts\Hooks\ParaSimNative_hook.lua; the native module paranative.dll
is loaded into the "gui" Lua state and called through net.dostring_in('gui', ...).

Usage:
  -- drop an infantry group from an aircraft (AI or player)
  local drop, err = ParaSimNative.dropGroup('C-130 #1', {
      units     = { 'Soldier M4', 'Soldier M249', { type = '2B11 mortar', name = 'Mortar 1' } },
                                                         -- type names or tables { type = ... } (extra fields are
                                                         -- kept); or: unitType = 'Soldier M4', count = 10
      countryId = country.id.USA,                        -- optional: the aircraft's country by default
  }, {
      onLanded      = function(info) end,       -- each paratrooper on the ground (see below)
      onGroupLanded = function(landed, n) end,  -- all down or lost: landed[i] = info for unit #i (nil if lost)
      -- any ParaSimNative.GROUP_DEFAULTS setting can be overridden here
  })
  -- info: index (position in units), unitType (requested type), droppedType (type actually dropped),
  --       troop (original entry of units), unitName, groupName, point (landing point), time, country
  -- A type the engine cannot drop (e.g. 'Soldier M249', '2B11 mortar') descends as a canopy carrier
  -- (GROUP_DEFAULTS.carrierType, 'Soldier M4'); the calling script then respawns the real unit.
  drop:cancel()    -- cancels the jumps not done yet
  drop:destroy()   -- cancels and removes the paratroopers already dropped

  -- a single paratrooper, at the given point and speed (no aircraft)
  local unitName, err = ParaSimNative.drop('Soldier M4', country.id.USA, {x=..., y=..., z=...}, {x=vx, y=vy, z=vz},
      { onLanded = function(info) end, heading = 0 })
]]

ParaSimNative = ParaSimNative or {}
ParaSimNative.version = '0.2.0'
ParaSimNative.TRACK_STEP = 0.5
local counter = 0

-- types whose stock descent model is the F-15 pilot (visual.parachute = 19)
ParaSimNative.F15_TYPES = { ['Soldier M4'] = true, ['JTAC'] = true, ['Paratrooper RPG-16'] = true }

-- random offsets applied at each jump, relative to the aircraft's state at that moment
ParaSimNative.GROUP_DEFAULTS = {
  count         = 10,    -- when troops.units is not given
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

local function native_airdrop(objId, p, v)
  local code = string.format(
    "if not paranative then return 'ERR|paranative module missing (ParaSimNative hook not loaded?)' end " ..
    "local ok, m = paranative.airdrop(%d, %.3f, %.3f, %.3f, %.3f, %.3f, %.3f) " ..
    "return (ok and 'OK' or 'ERR') .. '|' .. tostring(m)", objId, p.x, p.y, p.z, v.x, v.y, v.z)
  local okCall, res = pcall(net.dostring_in, 'gui', code)
  if not okCall then return false, 'net.dostring_in unavailable: ' .. tostring(res) end
  local st, msg = tostring(res):match('^(%u+)|(.*)$')
  return st == 'OK', msg or tostring(res)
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
function ParaSimNative.drop(unitType, countryId, point, velocity, opts)
  opts = opts or {}
  velocity = velocity or { x = 0, y = 0, z = 0 }
  counter = counter + 1
  local gName = opts.groupName or string.format('ParaSimNative_%d_%d', math.floor(timer.getTime()), counter)
  local uName = gName .. '_1'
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

function GroupDrop:cancel()
  for _, id in pairs(self.timers) do pcall(timer.removeFunction, id) end
  self.timers = {}
  self.cancelled = true
end

function GroupDrop:destroy()
  self:cancel()
  for _, uName in ipairs(self.units) do
    local g = Group.getByName((uName:gsub('_1$', '')))
    if g then pcall(g.destroy, g) end
  end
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

function ParaSimNative.dropGroup(transporterObjectName, troops, opts)
  troops, opts = troops or {}, opts or {}
  local s = {}
  for k, v in pairs(ParaSimNative.GROUP_DEFAULTS) do s[k] = v end
  for k, v in pairs(opts) do s[k] = v end

  local obj = transporterState(transporterObjectName)
  if not obj then return nil, 'aircraft not found: ' .. tostring(transporterObjectName) end
  local countryId = troops.countryId or obj:getCountry()
  local list = troops.units
  if not list then
    list = {}
    for i = 1, troops.count or s.count do list[i] = troops.unitType or ParaSimNative.defaultType(countryId) end
  end
  local n = #list
  if n == 0 then return nil, 'no paratrooper' end

  counter = counter + 1
  local prefix = opts.groupPrefix or string.format('ParaSimNative_G%d_%d', math.floor(timer.getTime()), counter)
  local drop = setmetatable({ units = {}, timers = {}, cancelled = false, prefix = prefix, landed = {}, count = n }, GroupDrop)
  local finished = 0
  local function oneFinished()
    finished = finished + 1
    if finished == n and s.onGroupLanded then
      local okCb, e = pcall(s.onGroupLanded, drop.landed, n)
      if not okCb then log('onGroupLanded: ' .. tostring(e)) end
    end
  end

  local t = s.delay
  for i = 1, n do
    local id = timer.scheduleFunction(function()
      drop.timers[i] = nil
      if drop.cancelled then return nil end
      local tr, tp, tv, dirx, dirz = transporterState(transporterObjectName)
      if not tr then
        log(prefix .. ': aircraft ' .. tostring(transporterObjectName) .. ' gone, remaining jumps cancelled')
        drop:cancel()
        for _ = i, n do oneFinished() end
        return nil
      end
      -- door (alternating left / right), offset from the axis, altitude only downwards
      local side = (s.doors >= 2) and ((i % 2 == 1) and -1 or 1) or 1
      local px, pz = -dirz, dirx
      local lat = side * rnd(s.latMin, s.latMax)
      local p = { x = tp.x + px * lat, y = tp.y - rnd(0, s.dropMax), z = tp.z + pz * lat }
      -- aircraft speed, turned by +/- headingJitter, +/- speedJitter along the axis, lateral and vertical push
      local hv = math.sqrt(tv.x * tv.x + tv.z * tv.z) + rnd(-s.speedJitter, s.speedJitter)
      local a = math.atan2(dirz, dirx) + math.rad(rnd(-s.headingJitter, s.headingJitter))
      local vlat = side * rnd(s.vlatMin, s.vlatMax)
      local v = { x = math.cos(a) * hv + px * vlat, y = tv.y + rnd(s.vyMin, s.vyMax), z = math.sin(a) * hv + pz * vlat }

      -- unit type; a type the engine cannot drop descends as a canopy carrier
      local entry = list[i]
      local unitType = type(entry) == 'table' and entry.type or entry
      local dropType = ParaSimNative.isDroppable(unitType) and unitType or s.carrierType

      local uName, err = ParaSimNative.drop(dropType, countryId, p, v, {
        groupName = string.format('%s_%02d', prefix, i), heading = a,
        onLanded = function(info)
          info.index, info.unitType, info.droppedType, info.troop = i, unitType, dropType, entry
          drop.landed[i] = info
          if s.onLanded then pcall(s.onLanded, info) end
          oneFinished()
        end,
        onLost = function() oneFinished() end,
      })
      if uName then
        drop.units[#drop.units + 1] = uName
        if s.onExit then pcall(s.onExit, i, uName) end
      else
        log(string.format('%s: jump %d refused: %s', prefix, i, tostring(err)))
        oneFinished()
      end
      return nil
    end, nil, timer.getTime() + t)
    drop.timers[i] = id
    t = t + rnd(s.gapMin, s.gapMax)
  end
  log(string.format('group %s: %d paratroopers from %s', prefix, n, tostring(transporterObjectName)))
  return drop
end

log('mission API loaded, version ' .. ParaSimNative.version)
