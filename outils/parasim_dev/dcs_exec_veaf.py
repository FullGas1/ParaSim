"""Exécute du Lua dans la mission via dcs-serve (127.0.0.1:8080). La clé est lue sans être affichée."""
import json, sys, urllib.request, urllib.error
CFG = r"C:\Users\Moi\Documents\GitHub\CTLD\dcs-client.yaml"
key = next(l.split(":", 1)[1].strip().strip('"\'') for l in open(CFG, encoding="utf-8") if l.startswith("api_key:"))
code = sys.argv[1]
if code.startswith("@"):
    code = open(code[1:], encoding="utf-8").read()
body = {"code": code}
req = urllib.request.Request("http://127.0.0.1:8080/api/exec", data=json.dumps(body).encode(),
                             headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
try:
    with urllib.request.urlopen(req, timeout=20) as r:
        print(r.read().decode("utf-8", "replace"))
except urllib.error.HTTPError as e:
    print("HTTP", e.code, e.read().decode("utf-8", "replace")[:500])
