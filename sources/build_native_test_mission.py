"""Génère ParaSimNative_Test.miz (Caucase, sans unité, sans MIST).

Déclencheurs (trig ET trigrules, cohérents) :
  1  début de mission : DO SCRIPT FILE ParaSimNative_demo.lua
  2  une fois, temps > 10 s : ParaSimNativeDemo.drop('blue')
  3  une fois, temps > 20 s : ParaSimNativeDemo.drop('red')
  4  une fois, temps > 30 s : ParaSimNativeDemo.drop('neutral')
Usage : python -I build_native_test_mission.py <modele.miz> <ParaSimNative_demo.lua> <sortie.miz>
"""
import re, sys, zipfile

tpl, demo, out = sys.argv[1:4]
zin = zipfile.ZipFile(tpl)
files = {n: zin.read(n) for n in zin.namelist()}
mission = files["mission"].decode("utf-8")

DROPS = [(2, 10, "blue"), (3, 20, "red"), (4, 30, "neutral")]

# --- trig (version compilée lue par DCS)
actions = ['\t\t\t[1] = "a_do_script_file(getValueResourceByKey(\\"ResKey_Action_1\\"));",']
conditions = ['\t\t\t[1] = "return(true)",']
funcs, flags = [], ['\t\t\t[1] = true,']
for n, sec, side in DROPS:
    actions.append('\t\t\t[%d] = "a_do_script(\\"ParaSimNativeDemo.drop(\'%s\')\\");",' % (n, side))
    conditions.append('\t\t\t[%d] = "return(c_time_after(%d) )",' % (n, sec))
    funcs.append('\t\t\t[%d] = "if mission.trig.conditions[%d]() then mission.trig.actions[%d]() mission.trig.func[%d]=nil end",' % (n, n, n, n))
    flags.append('\t\t\t[%d] = true,' % n)
trig = (
    '["trig"] = \n\t{\n'
    '\t\t["actions"] = \n\t\t{\n' + "\n".join(actions) + '\n\t\t}, -- end of ["actions"]\n'
    '\t\t["events"] = {},\n\t\t["custom"] = {},\n'
    '\t\t["func"] = \n\t\t{\n' + "\n".join(funcs) + '\n\t\t}, -- end of ["func"]\n'
    '\t\t["flag"] = \n\t\t{\n' + "\n".join(flags) + '\n\t\t}, -- end of ["flag"]\n'
    '\t\t["conditions"] = \n\t\t{\n' + "\n".join(conditions) + '\n\t\t}, -- end of ["conditions"]\n'
    '\t\t["customStartup"] = {},\n'
    '\t\t["funcStartup"] = \n\t\t{\n\t\t\t[1] = "if mission.trig.conditions[1]() then mission.trig.actions[1]() end",\n'
    '\t\t}, -- end of ["funcStartup"]\n'
    '\t}, -- end of ["trig"]'
)
mission, n = re.subn(r'\["trig"\] = .*?\}, -- end of \["trig"\]', lambda m: trig, mission, count=1, flags=re.S)
assert n == 1, "trig introuvable"

# --- trigrules (source éditeur, relue par DCS au chargement)
rules = [
    '\t\t[1] = \n\t\t{\n\t\t\t["rules"] = {},\n\t\t\t["comment"] = "ParaSimNative : chargement de la démo",\n'
    '\t\t\t["eventlist"] = "",\n\t\t\t["predicate"] = "triggerStart",\n'
    '\t\t\t["actions"] = \n\t\t\t{\n\t\t\t\t[1] = \n\t\t\t\t{\n\t\t\t\t\t["predicate"] = "a_do_script_file",\n'
    '\t\t\t\t\t["file"] = "ResKey_Action_1",\n\t\t\t\t}, -- end of [1]\n\t\t\t}, -- end of ["actions"]\n\t\t}, -- end of [1]'
]
labels = {"blue": "bleu", "red": "rouge", "neutral": "neutre"}
for n, sec, side in DROPS:
    rules.append(
        '\t\t[%d] = \n\t\t{\n' % n +
        '\t\t\t["rules"] = \n\t\t\t{\n\t\t\t\t[1] = \n\t\t\t\t{\n\t\t\t\t\t["predicate"] = "c_time_after",\n'
        '\t\t\t\t\t["seconds"] = %d,\n\t\t\t\t}, -- end of [1]\n\t\t\t}, -- end of ["rules"]\n' % sec +
        '\t\t\t["comment"] = "ParaSimNative : parachutage %s à %d s",\n' % (labels[side], sec) +
        '\t\t\t["eventlist"] = "",\n\t\t\t["predicate"] = "triggerOnce",\n'
        '\t\t\t["actions"] = \n\t\t\t{\n\t\t\t\t[1] = \n\t\t\t\t{\n'
        '\t\t\t\t\t["text"] = "ParaSimNativeDemo.drop(\'%s\')",\n' % side +
        '\t\t\t\t\t["predicate"] = "a_do_script",\n\t\t\t\t}, -- end of [1]\n\t\t\t}, -- end of ["actions"]\n'
        '\t\t}, -- end of [%d]' % n)
trigrules = '["trigrules"] = \n\t{\n' + "\n".join(rules) + '\n\t}, -- end of ["trigrules"]'
mission, n = re.subn(r'\["trigrules"\] = .*?\}, -- end of \["trigrules"\]', lambda m: trigrules, mission, count=1, flags=re.S)
assert n == 1, "trigrules introuvable"

# vent connu (dérive visible) : 5 m/s au sol, 8 m/s à 2000 m, 12 m/s à 8000 m
for level, speed in (("atGround", 5), ("at2000", 8), ("at8000", 12)):
    mission, k = re.subn(r'(\["%s"\] = \s*\{\s*\["speed"\] = )[^,]+(,\s*\["dir"\] = )[^,]+' % level,
                         lambda m: m.group(1) + str(speed) + m.group(2) + "270", mission, count=1)
    assert k == 1, level
# appareils d'observation : sans unité pilotable, le joueur est spectateur et n'a pas de menu F10.
# TF-51D (module gratuit), départ en vol 3 km à l'est de Batumi, 1 500 m, cap ouest.
# Groupe 1 « Player » (solo / hôte), groupe 2 « Client » (joueur connecté en multijoueur).
BX, BZ = -356437, 618211                      # centre de l'aérodrome de Batumi (x nord, z est)
def plane_group(gid, name, skill, dx):
    x, y = BX + dx, BZ + 3000
    return (
        '\t\t\t\t\t\t[%d] = \n\t\t\t\t\t\t{\n' % gid +
        '\t\t\t\t\t\t\t["groupId"] = %d,\n\t\t\t\t\t\t\t["name"] = "%s",\n' % (gid, name) +
        '\t\t\t\t\t\t\t["task"] = "Nothing",\n\t\t\t\t\t\t\t["hidden"] = false,\n\t\t\t\t\t\t\t["communication"] = true,\n'
        '\t\t\t\t\t\t\t["start_time"] = 0,\n\t\t\t\t\t\t\t["frequency"] = 124,\n\t\t\t\t\t\t\t["modulation"] = 0,\n'
        '\t\t\t\t\t\t\t["uncontrolled"] = false,\n\t\t\t\t\t\t\t["tasks"] = {},\n'
        '\t\t\t\t\t\t\t["x"] = %d,\n\t\t\t\t\t\t\t["y"] = %d,\n' % (x, y) +
        '\t\t\t\t\t\t\t["route"] = \n\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t["points"] = \n\t\t\t\t\t\t\t\t{\n'
        '\t\t\t\t\t\t\t\t\t[1] = \n\t\t\t\t\t\t\t\t\t{\n'
        '\t\t\t\t\t\t\t\t\t\t["alt"] = 1500,\n\t\t\t\t\t\t\t\t\t\t["alt_type"] = "BARO",\n'
        '\t\t\t\t\t\t\t\t\t\t["type"] = "Turning Point",\n\t\t\t\t\t\t\t\t\t\t["action"] = "Turning Point",\n'
        '\t\t\t\t\t\t\t\t\t\t["speed"] = 100,\n\t\t\t\t\t\t\t\t\t\t["speed_locked"] = true,\n'
        '\t\t\t\t\t\t\t\t\t\t["ETA"] = 0,\n\t\t\t\t\t\t\t\t\t\t["ETA_locked"] = true,\n'
        '\t\t\t\t\t\t\t\t\t\t["formation_template"] = "",\n'
        '\t\t\t\t\t\t\t\t\t\t["x"] = %d,\n\t\t\t\t\t\t\t\t\t\t["y"] = %d,\n' % (x, y) +
        '\t\t\t\t\t\t\t\t\t\t["task"] = \n\t\t\t\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t\t\t\t["id"] = "ComboTask",\n'
        '\t\t\t\t\t\t\t\t\t\t\t["params"] = \n\t\t\t\t\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t\t\t\t\t["tasks"] = {},\n'
        '\t\t\t\t\t\t\t\t\t\t\t}, -- end of ["params"]\n\t\t\t\t\t\t\t\t\t\t}, -- end of ["task"]\n'
        '\t\t\t\t\t\t\t\t\t}, -- end of [1]\n\t\t\t\t\t\t\t\t}, -- end of ["points"]\n\t\t\t\t\t\t\t}, -- end of ["route"]\n'
        '\t\t\t\t\t\t\t["units"] = \n\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t[1] = \n\t\t\t\t\t\t\t\t{\n'
        '\t\t\t\t\t\t\t\t\t["unitId"] = %d,\n\t\t\t\t\t\t\t\t\t["name"] = "%s-1",\n' % (gid, name) +
        '\t\t\t\t\t\t\t\t\t["type"] = "TF-51D",\n\t\t\t\t\t\t\t\t\t["skill"] = "%s",\n' % skill +
        '\t\t\t\t\t\t\t\t\t["x"] = %d,\n\t\t\t\t\t\t\t\t\t["y"] = %d,\n' % (x, y) +
        '\t\t\t\t\t\t\t\t\t["alt"] = 1500,\n\t\t\t\t\t\t\t\t\t["alt_type"] = "BARO",\n\t\t\t\t\t\t\t\t\t["speed"] = 100,\n'
        '\t\t\t\t\t\t\t\t\t["heading"] = 4.712389,\n\t\t\t\t\t\t\t\t\t["psi"] = -4.712389,\n'
        '\t\t\t\t\t\t\t\t\t["livery_id"] = "default",\n\t\t\t\t\t\t\t\t\t["onboard_num"] = "0%d",\n' % (10 + gid) +
        '\t\t\t\t\t\t\t\t\t["callsign"] = \n\t\t\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t\t\t[1] = 1,\n\t\t\t\t\t\t\t\t\t\t[2] = %d,\n' % gid +
        '\t\t\t\t\t\t\t\t\t\t[3] = 1,\n\t\t\t\t\t\t\t\t\t\t["name"] = "Enfield%d1",\n\t\t\t\t\t\t\t\t\t}, -- end of ["callsign"]\n' % gid +
        '\t\t\t\t\t\t\t\t\t["payload"] = \n\t\t\t\t\t\t\t\t\t{\n\t\t\t\t\t\t\t\t\t\t["pylons"] = {},\n'
        '\t\t\t\t\t\t\t\t\t\t["fuel"] = 400,\n\t\t\t\t\t\t\t\t\t\t["flare"] = 0,\n\t\t\t\t\t\t\t\t\t\t["chaff"] = 0,\n'
        '\t\t\t\t\t\t\t\t\t\t["gun"] = 100,\n\t\t\t\t\t\t\t\t\t}, -- end of ["payload"]\n'
        '\t\t\t\t\t\t\t\t}, -- end of [1]\n\t\t\t\t\t\t\t}, -- end of ["units"]\n'
        '\t\t\t\t\t\t}, -- end of [%d]' % gid)
blue_country = (
    '["country"] = \n\t\t\t{\n\t\t\t\t[1] = \n\t\t\t\t{\n\t\t\t\t\t["id"] = 2,\n\t\t\t\t\t["name"] = "USA",\n'
    '\t\t\t\t\t["plane"] = \n\t\t\t\t\t{\n\t\t\t\t\t\t["group"] = \n\t\t\t\t\t\t{\n' +
    plane_group(1, "Observateur", "Player", 0) + '\n' + plane_group(2, "Observateur MP", "Client", 300) +
    '\n\t\t\t\t\t\t}, -- end of ["group"]\n\t\t\t\t\t}, -- end of ["plane"]\n'
    '\t\t\t\t}, -- end of [1]\n\t\t\t}, -- end of ["country"]')
mission, k = re.subn(r'(\["name"\] = "blue",\s*)\["country"\] = \{\},', lambda m: m.group(1) + blue_country, mission, count=1)
assert k == 1, "pays bleu introuvable"
files["mission"] = mission.encode("utf-8")

# ressources : uniquement le script de démo (pas de MIST)
for name in [n for n in files if n.lower().startswith("l10n/default/") and n.lower().endswith(".lua")]:
    del files[name]
files["l10n/DEFAULT/mapResource"] = (
    'mapResource = \n{\n\t["ResKey_Action_1"] = "ParaSimNative_demo.lua",\n} -- end of mapResource\n').encode("utf-8")
files["l10n/DEFAULT/ParaSimNative_demo.lua"] = open(demo, "rb").read()

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for name, data in files.items():
        z.writestr(name, data)
print("écrit", out)
