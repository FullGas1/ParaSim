--[[
ParaSimNative — script de démonstration (embarqué dans ParaSimNative_Test.miz)

Trois parachutages d'infanterie d'origine DCS au-dessus de Batumi, un par coalition :
  bleu   : 'Soldier M4'  (pays USA)
  rouge  : 'Infantry AK' (pays Russie)
  neutre : 'Soldier M4'  (premier pays neutre de la mission)
Déclenchés par trois déclencheurs de la mission (10, 20 et 30 s), et renouvelables à la demande par le menu F10
« ParaSimNative ». Nécessite le mod ParaSimNative sur la machine qui exécute la mission (serveur).
]]

ParaSimNativeDemo = {}

local ALT = 800          -- hauteur de largage au-dessus du sol (m)
local SPEED = 0          -- vitesse initiale (m/s) ; mettre par ex. 60 pour simuler un avion

local function msg(text, d) trigger.action.outText('[ParaSimNative] ' .. text, d or 10) end

local function neutralCountry()
  for _, id in pairs(country.id) do
    if coalition.getCountryCoalition(id) == coalition.side.NEUTRAL then return id end
  end
end

local SIDES = {
  blue    = { label = 'bleu',   unitType = 'Soldier M4',  country = function() return country.id.USA end,    dz = -200 },
  red     = { label = 'rouge',  unitType = 'Infantry AK', country = function() return country.id.RUSSIA end, dz = 0 },
  neutral = { label = 'neutre', unitType = 'Soldier M4',  country = neutralCountry,                           dz = 200 },
}

function ParaSimNativeDemo.drop(side)
  local s = SIDES[side]
  if not s then msg('coalition inconnue : ' .. tostring(side)) return end
  if not (ParaSimNative and ParaSimNative.drop) then
    msg('mod ParaSimNative absent sur cette machine : parachutage ' .. s.label .. ' impossible', 20)
    return
  end
  local cid = s.country()
  if not cid then msg('aucun pays ' .. s.label .. ' dans la mission') return end
  local ab = Airbase.getByName('Batumi'):getPoint()
  local p = { x = ab.x, y = land.getHeight({ x = ab.x, y = ab.z + s.dz }) + ALT, z = ab.z + s.dz }
  local unitName, err = ParaSimNative.drop(s.unitType, cid, p, { x = 0, y = 0, z = -SPEED }, {
    onLanded = function(info)
      msg(string.format('parachutiste %s posé après %.0f s (%s)', s.label, info.time, info.unitName))
    end })
  if unitName then
    msg(string.format('parachutage %s : %s (%s, pays %d) à %d m au-dessus de Batumi', s.label, unitName, s.unitType, cid, ALT))
  else
    msg('parachutage ' .. s.label .. ' refusé : ' .. tostring(err), 20)
  end
  return unitName
end

function ParaSimNativeDemo.dropAll()
  ParaSimNativeDemo.drop('blue')
  ParaSimNativeDemo.drop('red')
  ParaSimNativeDemo.drop('neutral')
end

-- menu F10
local root = missionCommands.addSubMenu('ParaSimNative')
missionCommands.addCommand('Relancer les 3 parachutages', root, ParaSimNativeDemo.dropAll)
missionCommands.addCommand('Parachutage bleu', root, ParaSimNativeDemo.drop, 'blue')
missionCommands.addCommand('Parachutage rouge', root, ParaSimNativeDemo.drop, 'red')
missionCommands.addCommand('Parachutage neutre', root, ParaSimNativeDemo.drop, 'neutral')

msg('démo chargée : parachutages à 10, 20 et 30 s ; menu F10 > ParaSimNative pour recommencer', 15)
