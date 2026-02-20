# Zombie Shooter — Brainrot Wave Survival

A Roblox wave-based zombie survival game with Brainrot theming.

## Concept
Waves of Brainrot zombies flood the map. Players scavenge, build barricades, and survive.
Last team standing wins. Boss Brainrot drops on wave 10.

## Base Template
`game/dvn_main_game_OSS.rbxl` — Open source wave-based game from Roblox DevForum.
Includes: wave system, NPC pathfinding, combat, ragdoll physics, FSM enemy states.

## What We're Building On Top
- [ ] Brainrot NPC skins
- [ ] Coin drops + shop (barricades, weapon upgrades)
- [ ] Boss wave (wave 10)
- [ ] Lobby / round restart loop
- [ ] UI (wave counter, health bars, leaderboard)

## Structure
```
zombie-shooter/
├── game/         ← .rbxl files (Roblox Studio project)
├── assets/       ← models, textures, audio
└── docs/         ← design notes, wave configs
```
