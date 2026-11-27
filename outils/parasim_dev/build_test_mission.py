"""Build ParaSim_Test.miz from a small template mission.

- no MIST: the template MIST resource is removed
- embeds dcs-bridge.lua (ResKey_Action_7) and loads it only if `require` is available,
  otherwise shows an on-screen warning (MissionScripting.lua still sanitized)
- sets a known wind profile for parachute drift tests
Usage: python -I build_test_mission.py <template.miz> <dcs-bridge.lua> <out.miz>
"""
import re, sys, zipfile

tpl, bridge, out = sys.argv[1:4]
zin = zipfile.ZipFile(tpl)
files = {n: zin.read(n) for n in zin.namelist()}

mission = files["mission"].decode("utf-8")

# single quotes only inside the a_do_script payload: avoids a second escaping level
bootstrap = (
    "if require then "
    "dcsBridge = { host = '127.0.0.1', port = 7777 } "
    "trigger.action.outText('[ParaSim] require OK : chargement de dcs-bridge', 10) "
    "else "
    "trigger.action.outText('[ParaSim] require absent : MissionScripting.lua est sanitized, dcs-bridge inactif', 60) "
    "env.warning('[ParaSim] require absent, dcs-bridge not loaded') "
    "end"
)
actions = (
    'a_do_script(\\"' + bootstrap + '\\");'
    'a_do_script_file(getValueResourceByKey(\\"ResKey_Action_7\\"));'
)
# replace the single startup action of the template
mission, n = re.subn(r'(\["actions"\] = \s*\{\s*\[1\] = ")(.*?)(",\s*\}, -- end of \["actions"\])',
                     lambda m: m.group(1) + actions + m.group(3), mission, count=1, flags=re.S)
assert n == 1, "trigger action not found"

# trigrules = the editor-side source of the trigger; DCS recompiles `trig` from it at load,
# so it must say the same thing (the template's still pointed at MIST + a witchcraft snippet)
trigrules = (
    '["trigrules"] = \n\t{\n\t\t[1] = \n\t\t{\n'
    '\t\t\t["rules"] = {},\n'
    '\t\t\t["comment"] = "ParaSim bootstrap",\n'
    '\t\t\t["eventlist"] = "",\n'
    '\t\t\t["predicate"] = "triggerStart",\n'
    '\t\t\t["actions"] = \n\t\t\t{\n'
    '\t\t\t\t[1] = \n\t\t\t\t{\n'
    '\t\t\t\t\t["text"] = "' + bootstrap + '",\n'
    '\t\t\t\t\t["predicate"] = "a_do_script",\n'
    '\t\t\t\t}, -- end of [1]\n'
    '\t\t\t\t[2] = \n\t\t\t\t{\n'
    '\t\t\t\t\t["predicate"] = "a_do_script_file",\n'
    '\t\t\t\t\t["file"] = "ResKey_Action_7",\n'
    '\t\t\t\t}, -- end of [2]\n'
    '\t\t\t}, -- end of ["actions"]\n'
    '\t\t}, -- end of [1]\n'
    '\t}, -- end of ["trigrules"]'
)
mission, n = re.subn(r'\["trigrules"\] = .*?\}, -- end of \["trigrules"\]', lambda m: trigrules, mission, count=1, flags=re.S)
assert n == 1, "trigrules not found"

# known wind: 5 m/s ground, 8 m/s at 2000 m, 12 m/s at 8000 m, from 270
def wind(level, speed, d=270):
    global mission
    mission, k = re.subn(r'(\["%s"\] = \s*\{\s*\["speed"\] = )[^,]+(,\s*\["dir"\] = )[^,]+' % level,
                         lambda m: m.group(1) + str(speed) + m.group(2) + str(d), mission, count=1)
    assert k == 1, level
wind("atGround", 5); wind("at2000", 8); wind("at8000", 12)
mission = mission.replace('["maxDictId"] = 6', '["maxDictId"] = 7')
files["mission"] = mission.encode("utf-8")

# no MIST: drop the template's MIST resource (the bridge only needs it for its "spawn" command)
for name in [n for n in files if n.lower().startswith("l10n/default/mist")]:
    del files[name]
files["l10n/DEFAULT/mapResource"] = (
    'mapResource = \n{\n\t["ResKey_Action_7"] = "dcs-bridge.lua",\n} -- end of mapResource\n'
).encode("utf-8")
# embedded copy only: bail out quietly when the SSE is sanitized (no script error box)
files["l10n/DEFAULT/dcs-bridge.lua"] = b"if not require then return end\n" + open(bridge, "rb").read()

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for name, data in files.items():
        z.writestr(name, data)
print("written", out, sorted(files))
