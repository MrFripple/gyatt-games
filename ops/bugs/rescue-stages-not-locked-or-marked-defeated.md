# Bug: Rescue Mission Stages — Not Locked/Shown as Defeated

**Severity:** Medium
**Area:** Mobile — Rescue Mission Stage Selection
**Screen:** Rescue mission stage picker (before team formation)

## Description

The rescue mission has 3 stages (Stage 1, 2, 3) that must be completed in sequential order. Currently, stages are not properly shown as locked (when not yet reachable) or defeated (when already cleared). Players can seemingly access any stage regardless of progression, and there's no visual feedback distinguishing cleared vs upcoming vs locked stages.

## Steps to Reproduce

1. Have an infected character
2. Start a rescue mission
3. Complete Stage 1
4. Return to the stage selection — Stage 1 should show as "Defeated" / cleared
5. Stage 3 should show as locked (Stage 2 not yet cleared)

## Expected Behavior

- **Stage 1:** Accessible from the start. After clearing, shows a "Defeated" / checkmark / cleared state
- **Stage 2:** Locked until Stage 1 is cleared. Shows lock icon or dimmed state when unavailable
- **Stage 3 (Boss):** Locked until Stage 2 is cleared. Shows lock icon or dimmed state when unavailable
- Clear visual distinction between: cleared, current/available, locked

## Actual Behavior

Stages do not reflect their locked/defeated state. No visual progression feedback after completing a stage.

## Context

- The backend tracks `rescue_mission_clears` on the `characterInfections` record and awards shards only on Stage 3 clear
- Stage names are defined in `RESCUE_STAGE_NAMES` from `packages/engine/src/infection.ts`
- The server validates stage order in `POST /infection/rescue-mission/start` (the `stage` param must be sequential)
- This is a **client-side display issue** — the server enforces ordering, but the UI doesn't reflect it

## Files to Investigate

- `apps/mobile/src/screens/infection/RescueBattleScreen.tsx` — stage selection UI
- `apps/mobile/src/stores/infection.ts` — infection state store (rescue_mission_clears tracking)
- `worker/src/routes/infection.ts` — `/rescue-mission/start` for stage validation logic (reference)
