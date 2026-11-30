--[[
ParaSimNative 0.2 — EXEMPLE de script appelant (à adapter, ou à remplacer par CTLD qui a déjà son propre manifeste)

Ce que fait ce script, à la manière de CTLD :
  1. embarquement : un groupe d'infanterie au sol est mémorisé dans le manifeste d'un appareil, puis retiré du sol ;
     un appareil peut transporter plusieurs groupes ;
  2. largage d'UN groupe précis du manifeste, par ParaSimNative.dropGroup (écarts aléatoires à chaque sortie) ;
  3. recomposition : une fois tout le groupe posé, les parachutistes sont remplacés par le groupe d'origine
     (même nom, mêmes types, mêmes noms d'unités), chaque unité à SON point d'atterrissage ;
     le groupe part ensuite vers la destination donnée au largage ;
  4. contrôle : le groupe recomposé est comparé au groupe embarqué.

Utilisation (déclencheur DO SCRIPT, après le chargement de ce fichier) :
  ParaSimExemple.embark('C-130 #1', 'Groupe_Para_1')
  ParaSimExemple.dropFromManifest('C-130 #1', 'Groupe_Para_1', {
      destination = { x = ..., z = ... },     -- ou destinationZone = 'Zone_Objectif'
      speed = 5, action = 'Off Road',         -- facultatifs : km/h et type de déplacement
      onRecomposed = function(groupName, ok, report) end,
  })
Limite : l'API de mission de DCS ne donne pas la compétence (skill) d'une unité : elle est mémorisée à 'Average'.
]]

ParaSimExemple = ParaSimExemple or { manifest = {} }   -- manifest[appareil][nom du groupe] = description

local function msg(text, d) trigger.action.outText('[Exemple] ' .. text, d or 15) env.info('[ParaSimExemple] ' .. text) end

-- 1) embarquement : mémorise le groupe dans le manifeste de l'appareil, puis le retire du sol
function ParaSimExemple.embark(transporterName, groupName)
  local g = Group.getByName(groupName)
  if not g or not g:isExist() then return false, 'groupe introuvable : ' .. tostring(groupName) end
  local desc = { groupName = groupName, countryId = nil, units = {} }
  for i, u in ipairs(g:getUnits()) do
    desc.countryId = desc.countryId or u:getCountry()
    desc.units[i] = { type = u:getTypeName(), name = u:getName(), skill = 'Average' }
  end
  if #desc.units == 0 then return false, 'groupe vide' end
  ParaSimExemple.manifest[transporterName] = ParaSimExemple.manifest[transporterName] or {}
  ParaSimExemple.manifest[transporterName][groupName] = desc
  g:destroy()
  msg(string.format('%s embarqué dans %s (%d unités)', groupName, transporterName, #desc.units))
  return true
end

-- 3) recomposition : le groupe d'origine, chaque unité à son point d'atterrissage, route vers la destination
local function recompose(desc, landed, dest, speedKmh, action)
  local units, lead = {}, nil
  for i, u in ipairs(desc.units) do
    local info = landed[i]
    if info then
      local gp = Group.getByName(info.groupName)
      if gp then gp:destroy() end                 -- retire le parachutiste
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

-- 4) contrôle : le groupe recomposé correspond-il au groupe embarqué ?
function ParaSimExemple.verify(desc)
  local g = Group.getByName(desc.groupName)
  if not g then return false, 'groupe ' .. desc.groupName .. ' absent' end
  local errors, byName = {}, {}
  for _, u in ipairs(g:getUnits()) do byName[u:getName()] = u end
  if #g:getUnits() ~= #desc.units then
    errors[#errors + 1] = string.format('%d unités au lieu de %d', #g:getUnits(), #desc.units)
  end
  for _, d in ipairs(desc.units) do
    local u = byName[d.name]
    if not u then errors[#errors + 1] = d.name .. ' absente'
    elseif u:getTypeName() ~= d.type then errors[#errors + 1] = d.name .. ' : ' .. u:getTypeName() .. ' au lieu de ' .. d.type
    elseif u:getCountry() ~= desc.countryId then errors[#errors + 1] = d.name .. ' : pays ' .. u:getCountry() end
  end
  if #errors == 0 then return true, string.format('groupe %s conforme (%d unités)', desc.groupName, #desc.units) end
  return false, 'groupe ' .. desc.groupName .. ' NON conforme : ' .. table.concat(errors, ' ; ')
end

-- 2) largage d'un groupe précis du manifeste
function ParaSimExemple.dropFromManifest(transporterName, groupName, opts)
  opts = opts or {}
  if not (ParaSimNative and ParaSimNative.dropGroup) then return nil, 'mod ParaSimNative absent' end
  local m = ParaSimExemple.manifest[transporterName]
  local desc = m and m[groupName]
  if not desc then return nil, groupName .. ' n\'est pas à bord de ' .. tostring(transporterName) end

  local dest = opts.destination
  if not dest and opts.destinationZone then
    local z = trigger.misc.getZone(opts.destinationZone)
    if z then dest = { x = z.point.x, z = z.point.z } end
  end
  local speedKmh, action = opts.speed or 5, opts.action or 'Off Road'

  local drop, err = ParaSimNative.dropGroup(transporterName, { countryId = desc.countryId, units = desc.units }, {
    onGroupLanded = function(landed, n)
      local ok = recompose(desc, landed, dest, speedKmh, action)
      local good, report = false, 'recomposition impossible'
      if ok then good, report = ParaSimExemple.verify(desc) end
      msg(report, 30)
      if opts.onRecomposed then pcall(opts.onRecomposed, groupName, good, report) end
    end,
  })
  if not drop then return nil, err end
  m[groupName] = nil                              -- le groupe a quitté l'appareil
  msg(string.format('largage de %s depuis %s (%d parachutistes)', groupName, transporterName, #desc.units))
  return drop
end
