# Bug: Holland portrait sizes are inconsistent across tutorial components

## Severity — **Low** — Cosmetic inconsistency, not a functional issue.

## Symptom
Holland's portrait appears at 6 different sizes across tutorial components with no clear design hierarchy:

| Context | Size | Component |
|---------|------|-----------|
| Collapsed pill | 40x40 | TutorialOverlay.tsx |
| TutorialScreen header | 72x72 | TutorialScreen.tsx |
| Battle dialogue | 80x80 | TutorialBattleScreen.tsx |
| Dialogue bubble | 96x96 | HollandDialogue.tsx |
| Overlay expanded | 108x108 | TutorialOverlay.tsx |
| Mythic reward | 120x120 | RewardModal.tsx |

The jump from 72px (TutorialScreen) to 96px (HollandDialogue) and 108px (Overlay) creates visual inconsistency when transitioning between screens.

## Root Cause
Each component independently defines its own portrait size with no shared constant or design system token.

## Category — frontend

## Fix
Define portrait size constants in the tutorial theme or store:
```ts
const HOLLAND_PORTRAIT = {
  xs: 40,   // collapsed pill only
  sm: 80,   // battle dialogue, TutorialScreen header
  md: 96,   // standard dialogue contexts
  lg: 120,  // special moments (mythic reveal)
}
```

Standardize: TutorialScreen header to 80px, Battle dialogue to 80px, Dialogue bubble to 96px, Overlay expanded to 96px.

**Size estimate: Small** (4-5 files, size value changes only)

## Relevant Files
- `zombie/apps/mobile/src/components/tutorial/TutorialOverlay.tsx`
- `zombie/apps/mobile/src/components/tutorial/HollandDialogue.tsx`
- `zombie/apps/mobile/src/screens/tutorial/TutorialScreen.tsx`
- `zombie/apps/mobile/src/screens/tutorial/TutorialBattleScreen.tsx`
- `zombie/apps/mobile/src/components/tutorial/RewardModal.tsx`

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
