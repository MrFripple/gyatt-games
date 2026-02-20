# Bug: Zustand store selectors not atomic — excessive re-renders

## Severity — **Medium** — Performance issue on mobile

## Symptom
Multiple screens use 10-15 individual `useStore(s => s.field)` selectors or full destructures, causing components to re-render when any store field changes (not just the ones they use).

## Root Cause
Zustand's default selector creates a new object reference on every store update. Without `useShallow`, each field selector is independent but a full destructure triggers on any change.

Affected files:
- `screens/shop/ShopScreen.tsx:41-51` — 11 individual selectors
- `screens/campaign/BattleScreen.tsx:53-67` — 15 individual selectors
- `screens/inventory/CharacterGridScreen.tsx:101-110` — full store destructure

## Category — frontend

## Fix
Use `useShallow` from `zustand/react/shallow` for multi-field selections:
```ts
const { packs, loading, error } = useShopStore(
  useShallow(s => ({ packs: s.packs, loading: s.loading, error: s.error }))
)
```

**Size: Small-Medium** (3 files, mechanical refactor)

## Relevant Files
- `apps/mobile/src/screens/shop/ShopScreen.tsx`
- `apps/mobile/src/screens/campaign/BattleScreen.tsx`
- `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
