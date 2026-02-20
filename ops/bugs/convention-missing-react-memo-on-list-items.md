# Bug: List item components missing React.memo for FlatList/FlashList performance

## Severity — **Medium** — Performance issue on mobile

## Symptom
5 list item components lack `React.memo`, causing unnecessary re-renders in scrollable lists. Worst case: `UnitCard` in BattleScreen is defined INSIDE the parent component, recreated every render.

## Root Cause
Components were written as plain functions without memoization.

1. `CharacterCard` in `screens/inventory/CharacterGridScreen.tsx` — used in FlashList
2. `PullRevealCard` in `screens/gacha/PullResultsScreen.tsx` — used in FlatList
3. `BannerCard` in `screens/gacha/BannerCarouselScreen.tsx`
4. `PackCard` in `screens/shop/ShopScreen.tsx`
5. `UnitCard` in `screens/campaign/BattleScreen.tsx` — defined inline inside parent

## Category — frontend

## Fix
Extract inline components to their own files, wrap with `React.memo`, use `useCallback` for callback props passed to them.

**Size: Small-Medium** (5 components to wrap/extract)

## Relevant Files
- `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`
- `apps/mobile/src/screens/gacha/PullResultsScreen.tsx`
- `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx`
- `apps/mobile/src/screens/shop/ShopScreen.tsx`
- `apps/mobile/src/screens/campaign/BattleScreen.tsx`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
