# Bug: Spotlight registry has no `unregister()` — stale layouts persist after screen transitions

## Severity — **Medium** — Stale spotlight layouts could cause spotlights to appear at wrong positions after screen transitions.

## Symptom
When a component with a registered spotlight unmounts (e.g., navigating from Gacha → Home), its layout remains in the spotlight registry. If a spotlight targets the same `elementId` on a different screen, it may use stale coordinates from the previous screen.

## Root Cause
In `zombie/apps/mobile/src/stores/spotlight-registry.ts`, the registry has `register()` but no `unregister()`:

```ts
interface SpotlightRegistryState {
  layouts: Record<string, SpotlightLayout>
  register: (id: string, layout: SpotlightLayout) => void
  // Missing: unregister: (id: string) => void
}
```

Components register on mount but never clean up on unmount.

## Category — frontend

## Fix
1. Add `unregister()` method to the Zustand store:
```ts
unregister: (id: string) => set((state) => {
  const { [id]: _, ...rest } = state.layouts
  return { layouts: rest }
})
```

2. In components that register spotlights, add cleanup in their `useEffect` return:
```ts
useEffect(() => {
  spotlightRegistry.register(nativeID, layout)
  return () => spotlightRegistry.unregister(nativeID)
}, [nativeID, layout])
```

**Size estimate: Small** (2-3 files)

## Relevant Files
- `zombie/apps/mobile/src/stores/spotlight-registry.ts` — Registry store
- Components that call `register()` (search for `spotlight-registry`)

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
