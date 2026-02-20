# Fix Plan: Mobile Gacha + Theme Domain Bugs (Consolidated)

**Status: completed** (Steps 1-6 implemented; Step 7 skipped -- requires cross-workstream coordination)

## Source Bug Tickets
1. `ops/bugs/high-bare-json-parse-theme-store.md`
2. `ops/bugs/high-theme-json-vs-themeconfig-type-drift.md`
3. `ops/bugs/high-pity-bar-hardcoded-values-ignore-theme-config.md`
4. `ops/bugs/high-pitybar-string-width-animation-crash.md`
5. `ops/bugs/medium-pity-bar-animated-width-type-error.md`
6. `ops/bugs/medium-theme-store-persist-race-condition.md`
7. `ops/bugs/medium-duplicate-gacha-stack-param-list.md`
8. `ops/bugs/medium-duplicate-highest-rarity-calculation.md`
9. `ops/bugs/medium-gacha-screens-duplicate-nav-type-definitions.md`
10. `ops/bugs/medium-pull-page-selected-banner-not-synced.md`

## Severity: High (composite -- 4 High + 6 Medium bugs)

## Duplicate Confirmation

**Tickets #4 and #5 are confirmed duplicates.** Both describe the exact same bug: `PityBar.tsx:46` passes a template-literal string (`"${progress * 100}%"`) to `withTiming()` via an `as unknown as number` double-cast. Ticket #4 (High severity) is the more complete report. Ticket #5 can be closed as duplicate after the fix.

**Tickets #7 and #9 are confirmed duplicates.** Both describe the same three files each independently defining `GachaStackParamList` instead of sharing a single definition. Ticket #7 is the more detailed report. Ticket #9 can be closed as duplicate after the fix.

---

## Root Cause Analysis

### Group A: Theme Store Bugs (Tickets #1, #6)

**File:** `zombie/apps/mobile/src/stores/theme.ts`
**Flows:** `@flow theme-load`

**Bug #1 -- Bare JSON.parse (line 91):**
```typescript
const parsed = JSON.parse(raw) as Partial<ThemeState>
```
The `as Partial<ThemeState>` cast provides zero runtime protection. If SecureStore data is corrupted (truncated JSON, wrong type values, extra fields from a future app version), the parsed object is blindly destructured into state on lines 92-97. The existing null-coalescing (`parsed.isDark ?? true`) does guard against `undefined` but NOT against wrong types (e.g., `isDark: "yes"` instead of a boolean).

**Verified:** Bug exists at line 91. The `try/catch` on line 98 catches `JSON.parse` errors but not type mismatches in the parsed data.

**Bug #6 -- Toggle persist race condition (lines 45-67):**
```typescript
toggleDark: () => {
  const next = !get().isDark
  set({ isDark: next })
  persistPrefs({ ...get(), isDark: next })  // redundant override after synchronous set()
},
```
The ticket's hypothesis about `get()` returning stale state is technically incorrect for Zustand -- `set()` is synchronous and the subsequent `get()` on the same line WILL return updated state. However, the pattern IS problematic because:
1. The `{ ...get(), isDark: next }` spread redundantly overrides a field that was already set.
2. If two toggles execute in rapid succession (e.g., user double-taps), the spread of `get()` captures the state AFTER the first `set()` but the second toggle's `persistPrefs` will overwrite the first's async `SecureStore.setItemAsync` -- this is a legitimate race on the async write, not on the synchronous state.

**Verdict:** The race is LOW risk (SecureStore writes are non-critical per the code comment, and the state itself is always correct). But the pattern is unnecessarily fragile and should be cleaned up while we are already touching this file for Bug #1.

### Group B: PityBar Bugs (Tickets #3, #4/#5)

**File:** `zombie/apps/mobile/src/components/gacha/PityBar.tsx`
**Flows:** `@flow pity-update`

**File:** `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx`
**Flows:** `@flow banner-list`, `@flow pull-execute`

**Bug #4/#5 -- String width animation crash (PityBar.tsx:46):**
```typescript
const fillStyle = useAnimatedStyle(() => ({
  width: withTiming(`${progress * 100}%` as unknown as number, {
    duration: 600,
    easing: Easing.out(Easing.cubic),
  }),
  backgroundColor: barColor,
}))
```
**Verified:** Bug exists. `withTiming()` from `react-native-reanimated` expects numeric pixel values, not CSS percentage strings. The `as unknown as number` double-cast hides the TypeScript error but the Reanimated native worklet will receive a string at runtime. Behavior depends on the Reanimated version and platform: may silently fail (no animation), produce NaN-based rendering, or crash the worklet thread.

**Fix approach:** Use `onLayout` to measure the track container's pixel width, store it in a `useSharedValue`, then compute `width: withTiming(trackWidth.value * progress, ...)` as a pure number.

**Bug #3 -- Hardcoded pity values (BannerCarouselScreen.tsx:260-264):**
```tsx
<PityBar
  currentPity={pityData.pull_count}
  softPityStart={60}
  hardPity={80}
/>
```
**Verified:** Bug exists. The values 60/80 match the theme.json pity config (lines 88-89 of `themes/zombie-waifus/theme.json`), but they are hardcoded literal numbers. The banner list API response (`GetBannersResponse`) includes `pity?: PityCounter | null` which has `pull_count` but does NOT include `soft_pity_start` or `hard_pity` fields -- those are only available via:
1. `GetBannerDetailResponse` (returned by `useBannerDetail(id)`)
2. `GetRatesResponse` which includes `pity: { soft_pity_start, hard_pity }` per banner

The correct fix is to fetch banner detail for the selected banner and extract pity thresholds from there. The `useBannerDetail` hook already exists in `apps/mobile/src/api/useBanners.ts:49-56`.

### Group C: Navigation Type Duplication (Tickets #7/#9)

**Files:**
- `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:61-67`
- `zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx:27-33`
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:48-54`

**Flows:** `@flow pull-execute`, `@flow banner-list`

**Verified:** All three files define identical param list types independently:
```typescript
// BannerCarouselScreen.tsx uses inline anonymous type in NativeStackNavigationProp<{...}>
// PullAnimationScreen.tsx uses: type GachaStackParamList = { ... }
// PullResultsScreen.tsx uses: type GachaStackParamList = { ... }
```
All three define the same 5 screens: `BannerCarousel`, `PullAnimation`, `PullResults`, `PullHistory`, `Rates`.

The shared `navigation/types.ts` currently defines `RootStackParamList`, `AuthStackParamList`, and `MainTabParamList` but does NOT include `GachaStackParamList`. This is the canonical location for navigation types.

### Group D: Duplicate Rarity Calculation (Ticket #8)

**Files:**
- `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:135-141`
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:124-131`

**Flows:** `@flow pull-execute`

**Verified:** Both files contain nearly identical logic:
```typescript
// BannerCarouselScreen.tsx:135-141
const rarityOrder = ['common', 'rare', 'epic', 'legendary', 'mythic'] as const
let highestIdx = 0
for (const result of data.results) {
  const idx = rarityOrder.indexOf(result.rarity)
  if (idx > highestIdx) highestIdx = idx
}
const highestRarity = rarityOrder[highestIdx]
```

```typescript
// PullResultsScreen.tsx:124-131 (in handlePullAgain callback)
const rarityOrder = ['common', 'rare', 'epic', 'legendary', 'mythic'] as const
let highestIdx = 0
for (const result of data.results) {
  const idx = rarityOrder.indexOf(result.rarity)
  if (idx > highestIdx) highestIdx = idx
}
```

Additionally, `PullResultsScreen.tsx:90-97` has a THIRD copy that already uses `RARITY_ORDER` from `theme/rarity.ts`:
```typescript
const highestRarity = useMemo(() => {
  let highest = 0
  for (const result of sortedResults) {
    const idx = RARITY_ORDER.indexOf(result.rarity)
    if (idx > highest) highest = idx
  }
  return RARITY_ORDER[highest] ?? 'common'
}, [sortedResults])
```

So there are actually THREE copies of this logic, not two. The existing `RARITY_ORDER` constant is already available but only used in one of the three instances.

### Group E: Theme JSON vs ThemeConfig Type Drift (Ticket #2)

**Files:**
- `zombie/themes/zombie-waifus/theme.json`
- `zombie/packages/engine/src/types.ts` (ThemeConfig interface)

**Flows:** All flows that depend on ThemeConfig

**Verified:** Significant structural mismatches exist:

| Area | theme.json field | ThemeConfig field | Status |
|------|-----------------|-------------------|--------|
| Pity rate increase | `soft_pity_rate_increase_per_pull` | `soft_pity_rate_increase` | MISMATCH |
| Multi-pull cost | `costs.multi_pull_10` | `costs.multi_pull` | MISMATCH |
| Rarity structure | `rarity.tiers[]` (array of objects) | `rarity_labels: Record`, `rarity_colors: Record` | STRUCTURAL MISMATCH |
| UI fields | `secondary_color`, `accent_secondary`, `background_gradient`, `font_heading`, `font_body`, `pull_animation_theme`, `particle_color` | Only `primary_color`, `accent_color`, `font_family`, `background_pattern` | MISSING FIELDS |
| Currency description | `currency.free.description` | Not in type | EXTRA IN JSON |
| Pity extras | `featured_rate_on_legendary`, `guaranteed_featured_after_lost_50_50` | Not in PityConfig | EXTRA IN JSON |
| Cost extras | `costs.currency_type` | Not in costs | EXTRA IN JSON |

**IMPORTANT NOTE:** This ticket spans the engine package (`packages/engine/src/types.ts`) and the themes directory (`themes/`). Modifying `ThemeConfig` in types.ts is a cross-workstream change that affects the worker, mobile app, and tools. The theme.json is the more complete/intentional design, so `ThemeConfig` should be updated to match -- but this is a MEDIUM-sized change with high blast radius.

### Group F: Web Pull Page URL Sync (Ticket #10)

**File:** `zombie/apps/web/src/pages/Pull.tsx`
**Flows:** `@flow pull-execute`, `@flow banner-list`

**Verified:** Bug exists at line 33:
```typescript
const [selectedBanner, setSelectedBanner] = useState<string>(searchParams.get('banner') || '')
```
`useState` initial value is only used on mount. If the user navigates from `/pull?banner=abc` to `/pull?banner=xyz` (via a link or browser navigation), `searchParams` changes but `selectedBanner` does not update because React does not re-run the initializer.

However, there is a mitigating factor: line 43 checks `if (!selectedBanner && d.banners.length > 0)` on initial load, so the banner list fetch would NOT overwrite an already-set banner. The bug only manifests on in-app navigation to the same route with different params (React Router does not remount on query param changes).

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/stores/theme.ts` | theme-load | Add validation after JSON.parse; simplify toggle persist | Low |
| `apps/mobile/src/components/gacha/PityBar.tsx` | pity-update | Fix animated width to use pixel values via onLayout | Low |
| `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` | banner-list, pull-execute | Use banner detail pity thresholds; extract nav type; extract rarity util | Medium |
| `apps/mobile/src/screens/gacha/PullAnimationScreen.tsx` | pull-execute | Import shared nav type | Low |
| `apps/mobile/src/screens/gacha/PullResultsScreen.tsx` | pull-execute, pull-history | Import shared nav type; use shared rarity util | Low |
| `apps/mobile/src/navigation/types.ts` | nav-auth-flow, nav-main-tabs | Add GachaStackParamList export | Low |
| `apps/mobile/src/utils/rarity.ts` (NEW) | pull-execute | New shared utility file | Low |
| `apps/web/src/pages/Pull.tsx` | pull-execute, banner-list | Add useEffect for URL sync | Low |
| `packages/engine/src/types.ts` | ALL engine flows (30+) | Update ThemeConfig to match theme.json | **High** |
| `themes/zombie-waifus/theme.json` | seed-database, theme-load | No change needed (it is the source of truth) | N/A |

## Solution Design

The fix is organized into 7 independent steps that can be applied in any order, except that Step 7 (ThemeConfig drift) should be done last due to its high blast radius and cross-workstream impact. Steps 1-6 are all within the mobile app and web app and can be done safely.

### Alternatives Considered
- **Alternative: Fix ThemeConfig first, then propagate.** Rejected because the engine type change affects all workstreams and should not block the 6 mobile-only fixes that are self-contained.
- **Alternative: Use Zustand persist middleware for theme store.** Rejected -- the manual approach is fine for 4 boolean fields and avoids adding middleware complexity. The existing approach just needs validation added.
- **Alternative: Use CSS percentage width without animation for PityBar.** Rejected -- animation is part of the design intent and the pixel-based approach with onLayout is the standard pattern for Reanimated.

---

## Implementation Steps

### Step 1: Fix PityBar animated width crash (Tickets #4, #5)

**File:** `zombie/apps/mobile/src/components/gacha/PityBar.tsx`
**Risk:** Low -- isolated component change, no external API

**Change:** Replace the string-to-number cast with proper pixel-based animation using `onLayout` and `useSharedValue`.

**Before (lines 34-51):**
```tsx
export function PityBar({ currentPity, softPityStart, hardPity }: PityBarProps) {
  const progress = Math.min(currentPity / hardPity, 1)
  const isInSoftPity = currentPity >= softPityStart
  const isNearHardPity = currentPity >= hardPity - 5

  const barColor = isNearHardPity
    ? colors.rarity.mythic
    : isInSoftPity
      ? colors.rarity.legendary
      : colors.accent

  const fillStyle = useAnimatedStyle(() => ({
    width: withTiming(`${progress * 100}%` as unknown as number, {
      duration: 600,
      easing: Easing.out(Easing.cubic),
    }),
    backgroundColor: barColor,
  }))
```

**After:**
```tsx
import Animated, {
  useAnimatedStyle,
  useSharedValue,
  withTiming,
  Easing,
} from 'react-native-reanimated'

// ... (inside component)

export function PityBar({ currentPity, softPityStart, hardPity }: PityBarProps) {
  const progress = Math.min(currentPity / hardPity, 1)
  const isInSoftPity = currentPity >= softPityStart
  const isNearHardPity = currentPity >= hardPity - 5

  const barColor = isNearHardPity
    ? colors.rarity.mythic
    : isInSoftPity
      ? colors.rarity.legendary
      : colors.accent

  const trackWidth = useSharedValue(0)

  const onTrackLayout = useCallback((e: LayoutChangeEvent) => {
    trackWidth.value = e.nativeEvent.layout.width
  }, [trackWidth])

  const fillStyle = useAnimatedStyle(() => ({
    width: withTiming(trackWidth.value * progress, {
      duration: 600,
      easing: Easing.out(Easing.cubic),
    }),
    backgroundColor: barColor,
  }))
```

Also update the `track` View to use `onLayout`:
```tsx
<View style={styles.track} onLayout={onTrackLayout}>
```

Add required imports:
```tsx
import { View, Text, StyleSheet, type LayoutChangeEvent } from 'react-native'
import React, { useCallback } from 'react'
```

And add `useSharedValue` to the reanimated import.

**Test:** Verify the pity bar animates smoothly from 0% to the current progress value. Test with progress values of 0, 0.5, and 1.0. Verify no crash on the Reanimated worklet thread.

---

### Step 2: Add shared GachaStackParamList to navigation types (Tickets #7, #9)

**File:** `zombie/apps/mobile/src/navigation/types.ts`
**Risk:** Low -- additive change only

**Change:** Add `GachaStackParamList` export to the canonical navigation types file.

**After line 32 (after MainTabParamList), add:**
```typescript
/** Gacha feature stack screens */
export type GachaStackParamList = {
  BannerCarousel: undefined
  PullAnimation: { highestRarity: string }
  PullResults: undefined
  PullHistory: undefined
  Rates: undefined
}
```

Then update all three gacha screen files to import from this shared location:

**File: `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx`**
Remove the inline anonymous type (lines 61-67) and replace with:
```typescript
import type { GachaStackParamList } from '../../navigation/types'

type GachaNavProp = NativeStackNavigationProp<GachaStackParamList>
```

**File: `zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx`**
Remove local `GachaStackParamList` (lines 27-33) and replace with:
```typescript
import type { GachaStackParamList } from '../../navigation/types'
```
Keep the `PullAnimationRouteProp` and `PullAnimationNavProp` type aliases that reference it.

**File: `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx`**
Remove local `GachaStackParamList` (lines 48-54) and replace with:
```typescript
import type { GachaStackParamList } from '../../navigation/types'
```
Keep the `ResultsNavProp` type alias that references it.

**Test:** TypeScript compilation must pass. Navigation between BannerCarousel -> PullAnimation -> PullResults must work correctly.

---

### Step 3: Extract shared getHighestRarity utility (Ticket #8)

**New file:** `zombie/apps/mobile/src/utils/rarity.ts`
**Risk:** Low -- new utility, existing code is refactored to use it

**Create the utility:**
```typescript
/**
 * Rarity utility functions for pull results.
 *
 * @flow pull-execute
 */

import type { Rarity } from '@zombie-gacha/engine'
import { RARITY_ORDER } from '../theme/rarity'

/**
 * Find the highest rarity among an array of items that have a `rarity` field.
 * Returns 'common' if the array is empty.
 */
export function getHighestRarity(items: { rarity: Rarity }[]): Rarity {
  let highestIdx = 0
  for (const item of items) {
    const idx = RARITY_ORDER.indexOf(item.rarity)
    if (idx > highestIdx) highestIdx = idx
  }
  return RARITY_ORDER[highestIdx] ?? 'common'
}
```

**Then update BannerCarouselScreen.tsx (lines 134-141):**

Remove:
```typescript
// Find the highest rarity for the animation tier
const rarityOrder = ['common', 'rare', 'epic', 'legendary', 'mythic'] as const
let highestIdx = 0
for (const result of data.results) {
  const idx = rarityOrder.indexOf(result.rarity)
  if (idx > highestIdx) highestIdx = idx
}
const highestRarity = rarityOrder[highestIdx]
```
Replace with:
```typescript
import { getHighestRarity } from '../../utils/rarity'
// ... inside onSuccess callback:
const highestRarity = getHighestRarity(data.results)
```

**Update PullResultsScreen.tsx -- handlePullAgain callback (lines 124-131):**

Remove:
```typescript
// Find highest rarity
const rarityOrder = ['common', 'rare', 'epic', 'legendary', 'mythic'] as const
let highestIdx = 0
for (const result of data.results) {
  const idx = rarityOrder.indexOf(result.rarity)
  if (idx > highestIdx) highestIdx = idx
}
```
Replace with:
```typescript
import { getHighestRarity } from '../../utils/rarity'
// ... inside onSuccess callback:
const highestRarity = getHighestRarity(data.results)
```
And update the navigation call to use `highestRarity` instead of `rarityOrder[highestIdx]`.

**Update PullResultsScreen.tsx -- highestRarity useMemo (lines 90-97):**

Remove:
```typescript
const highestRarity = useMemo(() => {
  let highest = 0
  for (const result of sortedResults) {
    const idx = RARITY_ORDER.indexOf(result.rarity)
    if (idx > highest) highest = idx
  }
  return RARITY_ORDER[highest] ?? 'common'
}, [sortedResults])
```
Replace with:
```typescript
const highestRarity = useMemo(() => getHighestRarity(sortedResults), [sortedResults])
```

**Test:** Pull results should correctly identify the highest rarity for animation tier selection. Test with mixed rarity results (e.g., [common, legendary, rare] should return 'legendary').

---

### Step 4: Fix hardcoded PityBar values (Ticket #3)

**File:** `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx`
**Risk:** Medium -- adds a new data dependency (banner detail query)

**Change:** Use `useBannerDetail` to fetch the selected banner's pity thresholds from the rates endpoint data instead of hardcoding 60/80.

The `GetBannerDetailResponse` includes `pity: PityCounter | null` (which has `pull_count` and `guaranteed` but NOT thresholds). The `GetRatesResponse` includes `pity: { soft_pity_start, hard_pity }` per banner. However, fetching rates for every banner selection would be heavy.

**Recommended approach:** Since the banner list response already includes `pity_json` (nullable) from the `Banner` type, and the theme.json defines the defaults, the cleanest solution is to:
1. Parse `pity_json` from the banner if available
2. Fall back to engine defaults (`DEFAULT_PITY_CONFIG`)

However, looking at the actual API response type (`GetBannersResponse`), each banner includes the raw `Banner` fields including `pity_json: string | null`. The screen already has access to `currentBanner` which is a banner from the list response.

**Before (lines 259-264):**
```tsx
{pityData && (
  <PityBar
    currentPity={pityData.pull_count}
    softPityStart={60}
    hardPity={80}
  />
)}
```

**After:**
```tsx
import { DEFAULT_PITY_CONFIG } from '@zombie-gacha/engine'

// Near other hooks, add:
const pityConfig = useMemo(() => {
  if (currentBanner?.pity_json) {
    try {
      const parsed = JSON.parse(currentBanner.pity_json)
      if (typeof parsed.soft_pity_start === 'number' && typeof parsed.hard_pity === 'number') {
        return { soft_pity_start: parsed.soft_pity_start, hard_pity: parsed.hard_pity }
      }
    } catch {
      // fall through to defaults
    }
  }
  return DEFAULT_PITY_CONFIG
}, [currentBanner?.pity_json])

// Then in the JSX:
{pityData && (
  <PityBar
    currentPity={pityData.pull_count}
    softPityStart={pityConfig.soft_pity_start}
    hardPity={pityConfig.hard_pity}
  />
)}
```

**Note:** `safeParseJson` is a worker utility, not available on the mobile client. The manual try/catch with type guards is the correct pattern here.

**Test:** Verify PityBar shows the correct thresholds:
- If banner has custom `pity_json`: thresholds from that JSON
- If banner has no `pity_json`: engine defaults (soft=75, hard=90)
- If `pity_json` is corrupted: falls back to engine defaults

---

### Step 5: Fix theme store JSON.parse safety + toggle persist pattern (Tickets #1, #6)

**File:** `zombie/apps/mobile/src/stores/theme.ts`
**Risk:** Low -- state store with simple boolean fields

**Change (Bug #1):** Add runtime type validation after `JSON.parse` in `loadThemePrefs`.

**Before (lines 87-101):**
```typescript
export async function loadThemePrefs(): Promise<void> {
  try {
    const raw = await SecureStore.getItemAsync(PREFS_KEY)
    if (!raw) return
    const parsed = JSON.parse(raw) as Partial<ThemeState>
    useThemeStore.setState({
      isDark: parsed.isDark ?? true,
      animationsEnabled: parsed.animationsEnabled ?? true,
      soundEnabled: parsed.soundEnabled ?? true,
      hapticEnabled: parsed.hapticEnabled ?? true,
    })
  } catch {
    // Corrupted prefs -- keep defaults
  }
}
```

**After:**
```typescript
/** Type guard: returns true if value is a boolean, false otherwise */
function isBool(v: unknown): v is boolean {
  return typeof v === 'boolean'
}

export async function loadThemePrefs(): Promise<void> {
  try {
    const raw = await SecureStore.getItemAsync(PREFS_KEY)
    if (!raw) return
    const parsed: unknown = JSON.parse(raw)
    if (typeof parsed !== 'object' || parsed === null) return
    const obj = parsed as Record<string, unknown>
    useThemeStore.setState({
      isDark: isBool(obj.isDark) ? obj.isDark : true,
      animationsEnabled: isBool(obj.animationsEnabled) ? obj.animationsEnabled : true,
      soundEnabled: isBool(obj.soundEnabled) ? obj.soundEnabled : true,
      hapticEnabled: isBool(obj.hapticEnabled) ? obj.hapticEnabled : true,
    })
  } catch {
    // Corrupted prefs -- keep defaults
  }
}
```

**Change (Bug #6):** Simplify toggle functions to compute full state first, pass to both `set()` and `persistPrefs()`.

**Before (lines 45-67):**
```typescript
toggleDark: () => {
  const next = !get().isDark
  set({ isDark: next })
  persistPrefs({ ...get(), isDark: next })
},
toggleAnimations: () => {
  const next = !get().animationsEnabled
  set({ animationsEnabled: next })
  persistPrefs({ ...get(), animationsEnabled: next })
},
toggleSound: () => {
  const next = !get().soundEnabled
  set({ soundEnabled: next })
  persistPrefs({ ...get(), soundEnabled: next })
},
toggleHaptic: () => {
  const next = !get().hapticEnabled
  set({ hapticEnabled: next })
  persistPrefs({ ...get(), hapticEnabled: next })
},
```

**After:**
```typescript
toggleDark: () => {
  set({ isDark: !get().isDark })
  persistPrefs(get())
},
toggleAnimations: () => {
  set({ animationsEnabled: !get().animationsEnabled })
  persistPrefs(get())
},
toggleSound: () => {
  set({ soundEnabled: !get().soundEnabled })
  persistPrefs(get())
},
toggleHaptic: () => {
  set({ hapticEnabled: !get().hapticEnabled })
  persistPrefs(get())
},
```

Since `set()` is synchronous in Zustand, `get()` immediately after returns the updated state. This eliminates the redundant spread-and-override pattern entirely. The `persistPrefs(get())` call cleanly captures the current (post-set) state.

**Test:** Toggle each preference (dark mode, animations, sound, haptic). Close and reopen the app -- preferences should be restored correctly. Deliberately corrupt SecureStore data (e.g., store `{"isDark": "banana"}`) and verify the app loads with defaults without crashing.

---

### Step 6: Fix web Pull page URL param sync (Ticket #10)

**File:** `zombie/apps/web/src/pages/Pull.tsx`
**Risk:** Low -- isolated web page, no mobile impact

**Change:** Add a `useEffect` to sync `selectedBanner` with `searchParams` changes.

**After line 37 (after the state declarations), add:**
```typescript
// Sync selectedBanner with URL search params
useEffect(() => {
  const bannerParam = searchParams.get('banner')
  if (bannerParam && bannerParam !== selectedBanner) {
    setSelectedBanner(bannerParam)
    setResults([])
  }
}, [searchParams])
```

Note: The `selectedBanner` dependency is intentionally excluded from the effect's deps array to avoid infinite loops -- the effect should only fire when `searchParams` changes externally (navigation), not when `setSelectedBanner` updates state internally. If the linter complains, add an `// eslint-disable-next-line react-hooks/exhaustive-deps` comment.

**Test:** Navigate to `/pull?banner=abc`, verify banner abc is selected. Navigate to `/pull?banner=xyz` (via link, not dropdown), verify banner xyz is now selected and results are cleared.

---

### Step 7: Fix ThemeConfig type drift (Ticket #2)

**File:** `zombie/packages/engine/src/types.ts`
**Risk:** HIGH -- This type is imported by worker, mobile, and tools

**IMPORTANT:** This step should be coordinated across workstreams. It is NOT blocking the other 6 steps.

**Change:** Update `ThemeConfig` to match the actual theme.json structure. The theme.json is the source of truth because it is the more complete and intentional design, and the TypeScript type was written as an approximation.

**Before (lines 194-229):**
```typescript
export interface ThemeConfig {
  id: string
  name: string
  currency: {
    free: { name: string; icon: string }
    premium: { name: string; icon: string }
  }
  rarity_labels: Record<Rarity, string>
  rarity_colors: Record<Rarity, string>
  ui: {
    primary_color: string
    accent_color: string
    font_family: string
    background_pattern: string
  }
  pull_rates: PullRates
  pity: PityConfig
  costs: {
    single_pull: number
    multi_pull: number
  }
  elements?: { id: Element; name: string; color: string; icon: string }[]
  element_advantage?: Record<Element, Element>
  classes?: { id: CharacterClass; name: string; icon: string }[]
  lore?: {
    setting: string
    player_title: string
    summon_action: string
    team_name: string
  }
}
```

**After:**
```typescript
/** Rarity tier definition as stored in theme.json */
export interface RarityTierConfig {
  id: Rarity
  label: string
  color: string
  stars: number
  pull_rate: number
  glow_effect: boolean
}

/** Extended pity configuration with theme-specific fields */
export interface ThemePityConfig extends PityConfig {
  /** Display name mapping (JSON uses soft_pity_rate_increase_per_pull) */
  soft_pity_rate_increase_per_pull?: number
  /** Rate of getting featured character on legendary pull (e.g., 0.50 = 50%) */
  featured_rate_on_legendary?: number
  /** Whether losing 50/50 guarantees featured on next legendary */
  guaranteed_featured_after_lost_50_50?: boolean
}

/** Full theme configuration -- drives the entire game's appearance and mechanics */
export interface ThemeConfig {
  id: string
  name: string
  description?: string
  currency: {
    free: { name: string; icon: string; description?: string }
    premium: { name: string; icon: string; description?: string }
  }
  rarity: {
    tiers: RarityTierConfig[]
  }
  ui: {
    primary_color: string
    secondary_color?: string
    accent_color: string
    accent_secondary?: string
    text_color?: string
    text_muted?: string
    background_gradient?: string[]
    font_heading?: string
    font_body?: string
    font_family?: string          // kept for backward compat
    background_pattern?: string   // kept for backward compat
    pull_animation_theme?: string
    particle_color?: string
  }
  pull_rates?: PullRates
  pity: ThemePityConfig
  costs: {
    single_pull: number
    multi_pull_10?: number    // theme.json uses multi_pull_10
    multi_pull?: number       // engine code uses multi_pull (backward compat)
    currency_type?: CurrencyType
  }
  elements?: { id: Element; name: string; color: string; icon: string }[]
  element_advantage?: Record<Element, Element>
  classes?: { id: CharacterClass; name: string; icon: string }[]
  lore?: {
    setting: string
    player_title: string
    summon_action: string
    team_name: string
  }
}
```

Key changes:
1. `rarity` changed from flat `rarity_labels`/`rarity_colors` Records to `rarity.tiers[]` array matching JSON
2. `pity.soft_pity_rate_increase_per_pull` added alongside existing `soft_pity_rate_increase`
3. `costs.multi_pull_10` added alongside existing `costs.multi_pull` for backward compat
4. `ui` expanded with all theme.json fields as optional
5. `currency` description fields added as optional
6. Old fields kept as optional for backward compat -- no breaking change

**After updating the type, also add a Zod schema** in a new file `packages/engine/src/theme-schema.ts` (or alongside in types.ts) to validate theme.json at load time. This prevents future drift.

**Consumers that need updating:** Search for any code that accesses `rarity_labels`, `rarity_colors`, `costs.multi_pull`, or `ui.font_family` and update to use the new structure. This requires a separate sweep -- file a follow-up ticket if needed.

**Test:** `pnpm typecheck` must pass across all packages. Theme seeding scripts must still work. Mobile app must still build.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes (run from monorepo root)
- [ ] PityBar animates smoothly on iOS and Android simulators (Step 1)
- [ ] PityBar does NOT crash the reanimated worklet thread (Step 1)
- [ ] Navigation between gacha screens works correctly (Step 2)
- [ ] TypeScript catches if a screen param is changed in one place but not others (Step 2)
- [ ] Pull results correctly identify highest rarity for animation (Step 3)
- [ ] PityBar shows correct thresholds from banner pity_json or engine defaults (Step 4)
- [ ] Theme preferences survive app restart with valid stored data (Step 5)
- [ ] Theme preferences load defaults gracefully with corrupted stored data (Step 5)
- [ ] Web pull page syncs banner selection with URL param changes (Step 6)
- [ ] If Step 7 is applied: `pnpm typecheck` passes, theme seeding works, mobile builds (Step 7)

## Rollback Plan

Steps 1-6 are independent and can be reverted individually by reverting the specific file changes. No migrations, no data format changes, no API contract changes.

Step 7 (ThemeConfig) is higher risk: if it breaks downstream consumers, revert the `types.ts` change and any consumer updates as a group. The old type fields are kept as optional, so partial rollback is possible.

## Follow-up Items

- [ ] Close ticket `medium-pity-bar-animated-width-type-error.md` as duplicate of `high-pitybar-string-width-animation-crash.md`
- [ ] Close ticket `medium-gacha-screens-duplicate-nav-type-definitions.md` as duplicate of `medium-duplicate-gacha-stack-param-list.md`
- [ ] File a ticket: "Add Zod schema for ThemeConfig and validate theme.json at seed/load time" (prevents future type drift)
- [ ] File a ticket: "Audit all ThemeConfig consumers after type update" (Step 7 follow-up)
- [ ] File a ticket: "Banner list API should include pity thresholds (soft_pity_start, hard_pity) per banner to avoid client-side pity_json parsing" -- this is a cleaner long-term solution for ticket #3
- [ ] Consider adding the `PityConfig` thresholds to `GetBannersResponse` so clients do not need to parse `pity_json` themselves
