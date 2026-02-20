# Bug: Tutorial Step 13 has no spotlight — player must guess where to tap

## Severity — **High** — Step 13 is the only `perform_action` step without visual guidance. Players may get stuck.

## Symptom
At FTUE Step 13, Holland says "Level up your strongest fighter and set them as your favorite" but no spotlight or bouncing arrow appears. The player must independently figure out to tap a character card → open detail → tap level up → tap favorite. Every other `perform_action` step (4, 8, 10, 11, 12) has a spotlight target.

## Root Cause
In `zombie/apps/mobile/src/stores/tutorial.ts`, Step 13 has `spotlightTarget: null`:

```ts
{
  screen: 'Inventory',
  hollandDialogue: "Level up your strongest fighter and set them as your favorite...",
  instruction: 'Level up + favorite a character',
  actionRequired: 'perform_action',
  completesStage: 8,
  spotlightTarget: null,  // <-- MISSING
  navigateToTab: 'Inventory',
  navigateToScreen: null,
}
```

## Category — frontend

## Fix
Add a spotlight on the first character card in the inventory grid:

```ts
spotlightTarget: { screen: 'Inventory', elementId: 'character-grid-first' },
```

Verify the `character-grid-first` nativeID is set on the first character card component in the InventoryScreen. If it's not set, add `nativeID="character-grid-first"` to the first card.

**Size estimate: Small** (1 file, 1 line change + possible nativeID addition)

## Relevant Files
- `zombie/apps/mobile/src/stores/tutorial.ts` — Step 13 definition
- `zombie/apps/mobile/src/screens/inventory/InventoryScreen.tsx` — Character grid (verify nativeID)
- `zombie/apps/mobile/src/stores/spotlight-registry.ts` — Spotlight registry

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
