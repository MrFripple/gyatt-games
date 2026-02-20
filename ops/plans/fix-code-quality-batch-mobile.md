# Fix Plan: Mobile App Code Quality Batch (7 tickets)

## Source Bug Tickets
1. `ops/bugs/medium-duplicate-format-countdown.md`
2. `ops/bugs/medium-duplicate-gacha-stack-param-list.md`
3. `ops/bugs/medium-duplicate-highest-rarity-calculation.md`
4. `ops/bugs/low-error-boundary-never-used.md`
5. `ops/bugs/low-inventory-pagination-doesnt-accumulate-pages.md`
6. `ops/bugs/low-unused-id-prop-in-3-components.md`
7. `ops/bugs/low-all-sound-functions-are-noops.md`

## Severity: Medium (2 Medium + 5 Low)
## Status: completed

## Ownership Note

ALL 7 tickets are in `apps/mobile/` which is outside the Bug Fixer Agent's workspace boundaries (`worker/**`, `packages/engine/**`, `tools/**`). These tickets were correctly escalated -- they require the appropriate Mobile Agent or a mobile developer.

| Ticket | Owner Agent | Priority |
|--------|------------|----------|
| #1 formatCountdown | Agent 6 (Shop) | Medium |
| #2 GachaStackParamList | Agent 3 (Gacha) | Medium |
| #3 Highest rarity calc | Agent 3 (Gacha) | Medium |
| #4 ErrorBoundary | Agent 1 (Scaffold) | Low |
| #5 Inventory pagination | Agent 5 (Inventory) | Low (functional bug, but Low severity) |
| #6 Unused id prop | Agent 4 (Campaign) / Agent 6 (Shop) | Low |
| #7 Sound no-ops | Agent 1 (Scaffold) / Agent 7 (Test) | Low (intentional stubs) |

---

## Root Cause Analysis

### Bug 1: formatCountdown duplicated 3 times

**Files:**
- `apps/mobile/src/screens/shop/EventsScreen.tsx:31-39` (local implementation)
- `apps/mobile/src/components/shop/DailyDeal.tsx:26-32` (local implementation)
- `apps/mobile/src/utils/format.ts` (canonical utility)

**Analysis:** Two shop-related screens independently implement countdown formatting instead of importing from the shared utility. Each produces a different display format. The canonical `utils/format.ts` version should be the single source of truth.

**Fix:** Extend `formatCountdown` in `utils/format.ts` with a `style` option parameter (`'clock' | 'compact' | 'verbose'`) to support multiple display formats. Replace local implementations in `EventsScreen.tsx` and `DailyDeal.tsx` with imports from the shared utility.

**Size:** Small. 3 files, straightforward consolidation.

---

### Bug 2: GachaStackParamList duplicated in 3 screens

**Files:**
- `apps/mobile/src/screens/gacha/PullAnimationScreen.tsx:27-33`
- `apps/mobile/src/screens/gacha/PullResultsScreen.tsx:47-53`
- `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:60-66`
- `apps/mobile/src/navigation/types.ts` (canonical location for nav types)

**Analysis:** Each gacha screen independently defines `GachaStackParamList` with the same routes and params. If a screen's params change, all three copies must be updated.

**Fix:** Add `GachaStackParamList` to `apps/mobile/src/navigation/types.ts` and import it in all three screens. Delete the local type definitions.

**Size:** Small. 4 files, type-only refactor.

---

### Bug 3: Highest rarity calculation copy-pasted in 2 screens

**Files:**
- `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:134-140`
- `apps/mobile/src/screens/gacha/PullResultsScreen.tsx:124-129`
- `apps/mobile/src/theme/rarity.ts` (contains `RARITY_ORDER`)

**Analysis:** Both screens manually iterate pull results to find the highest rarity. `RARITY_ORDER` in `theme/rarity.ts` already provides the canonical ordering.

**Fix:** Create a `getHighestRarity(results: Array<{ rarity: string }>)` utility function in `theme/rarity.ts` (or a nearby utils file) that uses `RARITY_ORDER` to determine the highest rarity. Replace both inline implementations.

```ts
import { RARITY_ORDER } from '../theme/rarity'

export function getHighestRarity(results: Array<{ rarity: string }>): string {
  let highest = 0
  for (const r of results) {
    const idx = RARITY_ORDER.indexOf(r.rarity as any)
    if (idx > highest) highest = idx
  }
  return RARITY_ORDER[highest] || 'common'
}
```

**Size:** Small. 3 files.

---

### Bug 4: ErrorBoundary exists but is never used

**File:** `apps/mobile/src/components/ui/ErrorBoundary.tsx`

**Analysis:** The component is fully implemented but never wrapped around any screen or navigator. Unhandled JS errors crash the app with no recovery UX.

**Fix:** Wrap the root navigator (or `App.tsx`) with `<ErrorBoundary>`. Optionally wrap each tab navigator for more granular error isolation.

```tsx
// In App.tsx or the root navigator
import { ErrorBoundary } from './components/ui/ErrorBoundary'

export default function App() {
  return (
    <ErrorBoundary>
      <RootNavigator />
    </ErrorBoundary>
  )
}
```

**Size:** Small. 1 file change.

---

### Bug 5: Inventory pagination replaces data instead of accumulating pages

**Files:**
- `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx:78-90`
- `apps/mobile/src/api/useInventory.ts:39-53`

**Analysis:** `useInventory()` uses React Query's `useQuery` with the page number in the query key. When `page` increments, a new query fires and `data` reflects only the latest page. Previous characters disappear.

**Fix:** Replace `useQuery` with `useInfiniteQuery` from React Query in `useInventory.ts`. This requires:
1. Changing the hook to use `useInfiniteQuery` with `getNextPageParam`
2. Updating `CharacterGridScreen.tsx` to flatten pages and use `fetchNextPage`

**Size:** Medium. 2 files, requires understanding React Query infinite scroll patterns.

---

### Bug 6: Unused `id` prop in 3 components

**Files:**
- `apps/mobile/src/components/campaign/ChapterCard.tsx:29`
- `apps/mobile/src/components/shop/PackCard.tsx:27`
- `apps/mobile/src/components/campaign/StageNode.tsx:37`

**Analysis:** All three define `id` in their props interface but never use it. Two options: remove it (if genuinely unused) or apply it as `testID` on the root View element (useful for testing).

**Fix:** Apply `id` as `testID` on the root element. This is more forward-looking -- it enables automated testing. If the team prefers minimalism, remove the prop instead.

```tsx
// Example for ChapterCard
export function ChapterCard({ id, title, ...rest }: ChapterCardProps) {
  return (
    <View testID={id} ...>
      {/* ... */}
    </View>
  )
}
```

**Size:** Small. 3 files, 1-line change each.

---

### Bug 7: All sound functions are empty no-ops

**File:** `apps/mobile/src/utils/sounds.ts:1-59`

**Analysis:** All 10 exported sound functions (`playPullStart`, `playReveal`, `playNewCharacter`, etc.) have empty bodies with TODO comments. They are intentional stubs awaiting audio assets and `expo-av` integration.

**Assessment:** This is NOT a bug -- it is incomplete feature work. The stubs exist so that call sites can already reference the functions without build errors. No code fix is appropriate until audio assets are available.

**Fix:** No code change. Add a file-level comment explaining the stubs are intentional and tracking when they should be implemented. Optionally add `console.debug` calls for development debugging.

**Size:** Trivial (comments only, or deferred until audio assets are ready).

---

## Implementation Steps Summary

Steps are ordered by priority and dependency:

| Step | Ticket | Action | Agent |
|------|--------|--------|-------|
| 1 | #2 GachaStackParamList | Define shared type in types.ts, import in 3 screens | Agent 3 |
| 2 | #3 Highest rarity | Create utility, replace 2 inline implementations | Agent 3 |
| 3 | #1 formatCountdown | Extend shared util, replace 2 local implementations | Agent 6 |
| 4 | #4 ErrorBoundary | Wrap root navigator | Agent 1 |
| 5 | #5 Inventory pagination | Convert useQuery to useInfiniteQuery | Agent 5 |
| 6 | #6 Unused id prop | Apply as testID or remove | Agent 4/6 |
| 7 | #7 Sound stubs | Document as intentional, defer implementation | Agent 1 |

Steps 1-3 can be done in parallel (different files, different agents).
Steps 4-7 are independent of each other and steps 1-3.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes after each step
- [ ] `GachaStackParamList` has exactly one definition (in `navigation/types.ts`)
- [ ] No local `formatCountdown` definitions remain in shop screens
- [ ] `ErrorBoundary` is rendered in the component tree (visible in React DevTools)
- [ ] Inventory infinite scroll accumulates pages (manual test: scroll past page 1, previous items remain)
- [ ] No unused `id` props remain or all are applied as `testID`

## Rollback Plan

Each fix is independent. Revert individual files if any fix causes issues. No cross-cutting dependencies between the 7 fixes.

## Follow-up Items

- Sound implementation will need `expo-av` dependency addition and audio asset creation -- this is a feature task, not a bug fix.
- Inventory pagination (Bug 5) may also require updating the API hook's cache key strategy for invalidation after pulls.
