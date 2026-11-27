---
name: pas-de-mist
description: Ne pas utiliser MIST dans les missions de test ni dans le mod parachutiste DCS
metadata:
  node_type: memory
  type: feedback
  originSessionId: 3f1f4934-de1d-4d58-8c28-dec80b04e226
  modified: 2026-11-27T09:36:39.497Z
---

Ne pas utiliser MIST (Mission Scripting Tools) : ni dans les missions de test (ParaSim_Test.miz), ni dans le code du mod parachutiste. Utiliser l'API native DCS (coalition.addGroup, timer, etc.).

**Why:** l'utilisateur l'a refusé explicitement le 2026-11-27.
**How to apply:** pas de mist.dynAdd ni d'autre fonction mist.* ; la commande « spawn » de dcs-bridge (qui exige MIST) est donc indisponible, il faut passer par exec_lua + API native. Voir aussi [[langue-francais]].
