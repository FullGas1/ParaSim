--[[
ParaSimNative 0.3: EXAMPLE calling script (adapt it, or use CTLD, which has its own troop manifest)

What this script does, the CTLD way:
  1. boarding: an infantry group on the ground is stored in an aircraft's manifest, then removed from the ground;
     an aircraft can carry several groups;
  2. drop of ONE specific group of the manifest, through ParaSimNative.dropGroup in ORIGINAL GROUP mode:
     ParaSimNative rebuilds the group under its original name, unit types and unit names, each unit at its own
     landing point, without route;
  3. after the signal: the calling script gives the route to the destination (ParaSimNative never does);
  4. check: the rebuilt group is compared with the boarded group.

Usage (DO SCRIPT trigger, after this file has been loaded):
  ParaSimExample.embark('C-130 #1', 'Para_Group_1')
  ParaSimExample.dropFromManifest('C-130 #1', 'Para_Group_1', {
      destination = { x = ..., z = ... },     -- or destinationZone = 'Objective_Zone'
      speed = 5, action = 'Off Road',         -- optional: km/h and movement type
      onRegrouped = function(groupName, ok, report) end,
  })
Limit: the DCS mission scripting API does not give a unit's skill: it is stored as 'Average'.
]]

ParaSimExample = ParaSimExample or { manifest = {} }   -- manifest[aircraft][group name] = description

local function msg(text, d) trigger.action.outText('[Example] ' .. text, d or 15) env.info('[ParaSimExample] ' .. text) end

-- ParaSimNative present, 0.3 or later, and ready?
local function paraSimUsable()
  if not (ParaSimNative and ParaSimNative.ready and ParaSimNative.dropGroup) then return false, 'ParaSimNative mod missing' end
  local major, minor = tostring(ParaSimNative.version):match('^(%d+)%.(%d+)')
  if not major or tonumber(major) * 1000 + tonumber(minor) < 3 then return false, 'ParaSimNative 0.3 or later required' end
  return ParaSimNative.ready()
end

-- 1) boarding: stores the group in the aircraft's manifest, then removes it from the ground
function ParaSimExample.embark(transporterName, groupName)
  local g = Group.getByName(groupName)
  if not g or not g:isExist() then return false, 'group not found: ' .. tostring(groupName) end
  local desc = { name = groupName, countryId = nil, units = {} }
  for i, u in ipairs(g:getUnits()) do
    desc.countryId = desc.countryId or u:getCountry()
    desc.units[i] = { type = u:getTypeName(), name = u:getName(), skill = 'Average' }
  end
  if #desc.units == 0 then return false, 'empty group' end
  ParaSimExample.manifest[transporterName] = ParaSimExample.manifest[transporterName] or {}
  ParaSimExample.manifest[transporterName][groupName] = desc
  g:destroy()
  msg(string.format('%s boarded %s (%d units)', groupName, transporterName, #desc.units))
  return true
end

-- 4) check: does the rebuilt group match the boarded group?
function ParaSimExample.verify(desc)
  local g = Group.getByName(desc.name)
  if not g then return false, 'group ' .. desc.name .. ' missing' end
  local errors, byName = {}, {}
  for _, u in ipairs(g:getUnits()) do byName[u:getName()] = u end
  if #g:getUnits() ~= #desc.units then
    errors[#errors + 1] = string.format('%d units instead of %d', #g:getUnits(), #desc.units)
  end
  for _, d in ipairs(desc.units) do
    local u = byName[d.name]
    if not u then errors[#errors + 1] = d.name .. ' missing'
    elseif u:getTypeName() ~= d.type then errors[#errors + 1] = d.name .. ': ' .. u:getTypeName() .. ' instead of ' .. d.type
    elseif u:getCountry() ~= desc.countryId then errors[#errors + 1] = d.name .. ': country ' .. u:getCountry() end
  end
  if #errors == 0 then return true, string.format('group %s matches (%d units)', desc.name, #desc.units) end
  return false, 'group ' .. desc.name .. ' does NOT match: ' .. table.concat(errors, '; ')
end

-- 3) route from the group leader's position to the destination
local function sendTo(group, dest, speedKmh, action)
  local lead = group:getUnit(1)
  if not (lead and dest) then return end
  local p = lead:getPoint()
  group:getController():setTask({ id = 'Mission', params = { route = { points = {
    { x = p.x, y = p.z, type = 'Turning Point', action = action, speed = speedKmh / 3.6 },
    { x = dest.x, y = dest.z, type = 'Turning Point', action = action, speed = speedKmh / 3.6 },
  } } } })
end

-- 2) drop of a specific group of the manifest
function ParaSimExample.dropFromManifest(transporterName, groupName, opts)
  opts = opts or {}
  local usable, why = paraSimUsable()
  if not usable then return nil, why end            -- the caller falls back to its own unload here
  local m = ParaSimExample.manifest[transporterName]
  local desc = m and m[groupName]
  if not desc then return nil, groupName .. ' is not on board ' .. tostring(transporterName) end

  local dest = opts.destination
  if not dest and opts.destinationZone then
    local z = trigger.misc.getZone(opts.destinationZone)
    if z then dest = { x = z.point.x, z = z.point.z } end
  end
  local speedKmh, action = opts.speed or 5, opts.action or 'Off Road'

  local drop, err = ParaSimNative.dropGroup(transporterName, desc, {
    onGroupLanded = function(result)
      local good, report = false, string.format('group %s: no unit landed', groupName)
      if result.group then
        sendTo(result.group, dest, speedKmh, action)
        good, report = ParaSimExample.verify(desc)
        if result.lost + result.refused > 0 then
          report = string.format('%s (lost %d, refused %d)', report, result.lost, result.refused)
        end
      end
      msg(report, 30)
      if opts.onRegrouped then pcall(opts.onRegrouped, groupName, good, report) end
    end,
  })
  if not drop then return nil, err end              -- nothing was dropped: the group is still on board
  m[groupName] = nil                                -- the group has left the aircraft
  msg(string.format('dropping %s from %s (%d units)', groupName, transporterName, #desc.units))
  return drop
end
