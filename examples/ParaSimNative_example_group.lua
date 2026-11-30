--[[
ParaSimNative 0.2: EXAMPLE calling script (adapt it, or use CTLD, which already has its own troop manifest)

What this script does, the CTLD way:
  1. boarding: an infantry group on the ground is stored in an aircraft's manifest, then removed from the ground;
     an aircraft can carry several groups;
  2. drop of ONE specific group of the manifest, through ParaSimNative.dropGroup (random offsets at each jump);
  3. regrouping: once the whole group is down, the paratroopers are replaced by the original group
     (same name, same unit types, same unit names), each unit at ITS OWN landing point;
     the group then moves to the destination given at drop time;
  4. check: the regrouped group is compared with the boarded group.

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

-- 1) boarding: stores the group in the aircraft's manifest, then removes it from the ground
function ParaSimExample.embark(transporterName, groupName)
  local g = Group.getByName(groupName)
  if not g or not g:isExist() then return false, 'group not found: ' .. tostring(groupName) end
  local desc = { groupName = groupName, countryId = nil, units = {} }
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

-- 3) regrouping: the original group, each unit at its landing point, route to the destination
local function regroup(desc, landed, dest, speedKmh, action)
  local units, lead = {}, nil
  for i, u in ipairs(desc.units) do
    local info = landed[i]
    if info then
      local gp = Group.getByName(info.groupName)
      if gp then gp:destroy() end                 -- removes the paratrooper
      lead = lead or info.point
      local hdg = 0
      if dest then hdg = math.atan2(dest.z - info.point.z, dest.x - info.point.x) end
      units[#units + 1] = { type = u.type, name = u.name, skill = u.skill or 'Average',
                            x = info.point.x, y = info.point.z, heading = hdg }
    end
  end
  if not lead then return false end
  local points = { { x = lead.x, y = lead.z, type = 'Turning Point', action = action, speed = speedKmh / 3.6 } }
  if dest then
    points[2] = { x = dest.x, y = dest.z, type = 'Turning Point', action = action, speed = speedKmh / 3.6 }
  end
  return pcall(coalition.addGroup, desc.countryId, Group.Category.GROUND,
    { name = desc.groupName, task = 'Ground Nothing', route = { points = points }, units = units })
end

-- 4) check: does the regrouped group match the boarded group?
function ParaSimExample.verify(desc)
  local g = Group.getByName(desc.groupName)
  if not g then return false, 'group ' .. desc.groupName .. ' missing' end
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
  if #errors == 0 then return true, string.format('group %s matches (%d units)', desc.groupName, #desc.units) end
  return false, 'group ' .. desc.groupName .. ' does NOT match: ' .. table.concat(errors, '; ')
end

-- 2) drop of a specific group of the manifest
function ParaSimExample.dropFromManifest(transporterName, groupName, opts)
  opts = opts or {}
  if not (ParaSimNative and ParaSimNative.dropGroup) then return nil, 'ParaSimNative mod missing' end
  local m = ParaSimExample.manifest[transporterName]
  local desc = m and m[groupName]
  if not desc then return nil, groupName .. ' is not on board ' .. tostring(transporterName) end

  local dest = opts.destination
  if not dest and opts.destinationZone then
    local z = trigger.misc.getZone(opts.destinationZone)
    if z then dest = { x = z.point.x, z = z.point.z } end
  end
  local speedKmh, action = opts.speed or 5, opts.action or 'Off Road'

  local drop, err = ParaSimNative.dropGroup(transporterName, { countryId = desc.countryId, units = desc.units }, {
    onGroupLanded = function(landed, n)
      local ok = regroup(desc, landed, dest, speedKmh, action)
      local good, report = false, 'regrouping failed'
      if ok then good, report = ParaSimExample.verify(desc) end
      msg(report, 30)
      if opts.onRegrouped then pcall(opts.onRegrouped, groupName, good, report) end
    end,
  })
  if not drop then return nil, err end
  m[groupName] = nil                              -- the group has left the aircraft
  msg(string.format('dropping %s from %s (%d paratroopers)', groupName, transporterName, #desc.units))
  return drop
end
