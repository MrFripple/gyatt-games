# Bug: Pull → Battle transition requires 7 taps + 2 screen transitions (excessive friction)

## Severity — **Medium** — Not a crash but degrades the new player experience. Emotional momentum from first pull is lost.

## Symptom
After the first pull (Step 4), the player must go through 7 taps and 2 screen transitions before entering their first battle:
1. Tap through pull results
2. Tap Step 5 dialogue (element explanation)
3. Navigate back to Home (automatic)
4. Tap Step 6 dialogue ("Time for your first test!")
5. Tap tutorial banner on Home
6. Tap "Begin Battle" on TutorialScreen stage card
7. Tap through 3 pre-battle dialogue lines

The player just got their first character — the natural next thought is "use them in battle!" But 5+ taps and a Home screen detour kills the momentum.

## Root Cause
Steps 5-6 route through Home → TutorialScreen → TutorialBattle instead of navigating directly from PullResults to TutorialBattle.

In `zombie/apps/mobile/src/stores/tutorial.ts`:
- Step 5 has no `navigateToScreen` (returns to previous screen)
- Step 6 spotlights `tutorial-banner` on Home (indirect path to battle)

## Category — frontend

## Fix
**Option A (recommended):** After Step 5 completes, auto-navigate directly to TutorialBattle instead of routing through Home. Merge Step 6 dialogue into Battle 0 pre-dialogue.

**Option B:** Add a "Begin Battle" button directly in Step 6 dialogue panel that navigates straight to TutorialBattle (skip TutorialScreen intermediate).

**Option C (minimal):** Keep current flow but auto-navigate from Step 6 spotlight to TutorialBattle when player taps the tutorial banner (remove need to tap "Begin Battle" on stage card).

**Size estimate: Medium** (2-3 files, careful step index management)

## Relevant Files
- `zombie/apps/mobile/src/stores/tutorial.ts` — Steps 5-6 definitions
- `zombie/apps/mobile/src/components/tutorial/TutorialOverlay.tsx` — Step completion handling
- `zombie/apps/mobile/src/data/tutorial-battle-data.ts` — Battle 0 pre-dialogue (if merging Step 6 text)

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
