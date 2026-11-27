"""Run Lua in the live DCS mission (SSE) through dcs-serve, print the JSON result.

Usage: python -I dcs_exec.py "return env.mission.theatre"      (code inline)
       python -I dcs_exec.py @file.lua [timeout_s]              (code from file)
The API key is read from dcs-serve.yaml and never printed.
"""
import json, sys, urllib.request, urllib.error

CFG = r"C:\Users\aling\tools\dcs-bridge-1.0.0\dcs-serve.yaml"
key = next(l.split(":", 1)[1].strip() for l in open(CFG, encoding="utf-8") if l.startswith("api_key:"))
code = sys.argv[1]
if code.startswith("@"):
    code = open(code[1:], encoding="utf-8").read()
body = {"code": code}
if len(sys.argv) > 2:
    body["timeout"] = float(sys.argv[2])
req = urllib.request.Request("http://127.0.0.1:8080/api/exec", data=json.dumps(body).encode(),
                             headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
try:
    with urllib.request.urlopen(req, timeout=body.get("timeout", 10) + 5) as r:
        print(r.read().decode())
except urllib.error.HTTPError as e:
    print("HTTP", e.code, e.read().decode()[:500])
    sys.exit(1)
