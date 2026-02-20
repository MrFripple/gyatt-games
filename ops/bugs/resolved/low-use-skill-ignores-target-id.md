# Bug: useSkill ignores targetId — manual target selection broken

## Severity — **Low** + player's manual target selection in manual battle mode is silently discarded

## Symptom — what the user/test sees
In manual battle mode, when a player selects a specific enemy target and uses a skill, the skill may hit a different target than the one selected. The player's target choice appears to have no effect.

## Root Cause — file paths, line numbers, code snippets
`apps/mobile/src/stores/battle.ts:638` — `useSkill(unitId, skillIndex, _targetId)` accepts a `targetId` parameter but ignores it (prefixed with underscore). The subsequent `processTurn()` call auto-selects targets regardless of what the player chose.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Pass `targetId` into `processTurn()` or store it in battle state so the first action of the turn uses the player-specified target. Only apply auto-targeting when `targetId` is not provided (e.g., in auto modes). Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/stores/battle.ts:638`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile battle store (`apps/mobile/src/stores/battle.ts`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Campaign + Battle Agent (Agent 4: Battle System). Pass `targetId` through to `processTurn()` so player-selected targets are honored in manual battle mode.
- **Blocked on:** Agent 4 or mobile developer attention; Small fix
