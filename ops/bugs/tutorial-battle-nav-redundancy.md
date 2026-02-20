# Bug: Steps 6, 11, 12 all use identical indirect battle navigation

## Severity — **Low** — Not broken but repetitive UX. By the third time, the Home → banner → TutorialScreen → Begin Battle flow feels tedious.

## Symptom
Steps 6, 11, and 12 all navigate the player through the same path:
1. Return to Home screen
2. Spotlight `tutorial-banner`
3. Player taps tutorial banner → TutorialScreen opens
4. Player taps "Begin Battle" on the appropriate stage card
5. TutorialBattle loads

This 4-step indirect path is acceptable for Step 6 (first time, player learns the flow) but by Steps 11-12 the player already knows how to reach battles. The repetition adds friction.

## Root Cause
All three steps in `tutorial.ts` use identical config:
```ts
spotlightTarget: { screen: 'Home', elementId: 'tutorial-banner' },
navigateToTab: 'Home',
navigateToScreen: 'Tutorial',
```

No shortcut exists to auto-navigate directly to TutorialBattle.

## Category — frontend

## Fix
For Steps 11 and 12, auto-navigate directly to TutorialBattle after the dialogue completes:
```ts
// In TutorialOverlay, on step completion for steps 11/12:
navigation.navigate('TutorialBattle', { battleNumber: N })
```

Keep Step 6 as-is (first-time learning experience).

**Size estimate: Small** (1-2 files)

## Relevant Files
- `zombie/apps/mobile/src/stores/tutorial.ts` — Steps 6, 11, 12 definitions
- `zombie/apps/mobile/src/components/tutorial/TutorialOverlay.tsx` — Step completion handler

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
