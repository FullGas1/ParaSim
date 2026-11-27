---
name: zone-test-batumi
description: Les simulations de parachutage de test se font au-dessus de Batumi (carte Caucase)
metadata:
  node_type: memory
  type: feedback
  originSessionId: 3f1f4934-de1d-4d58-8c28-dec80b04e226
  modified: 2026-11-27T09:45:05.681Z
---

Toute simulation de parachutage (tests ParaSim via dcs-bridge) se fait au-dessus de l'aérodrome de Batumi, carte Caucase (position lue par Airbase.getByName('Batumi'):getPoint()).

**Why:** consigne de l'utilisateur du 2026-11-27 (« si tu dois simuler du parachutage fais le au-dessus de Batumi »).
**How to apply:** centrer les points de largage sur Batumi dans ParaSim_Test.miz et les scripts de test. Voir [[pas-de-mist]], [[langue-francais]].
