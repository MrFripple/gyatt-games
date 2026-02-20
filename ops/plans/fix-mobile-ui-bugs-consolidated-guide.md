# Fix Plan: Mobile UI Bug Batch -- Consolidated Execution Guide

## Overview

This plan covers 9 escalated mobile UI bug tickets. After deep investigation, I confirmed that
**comprehensive solution plans already exist** in three prior plan files. This document serves as
the authoritative cross-reference and execution guide, with my architectural review, corrections,
and a precise execution order.

## Source Bug Tickets

| # | Ticket | Severity | Existing Plan | Plan Step |
|---|--------|----------|--------------|-----------|
| 1 | `high-pity-bar-hardcoded-values-ignore-theme-config.md` | High | `fix-mobile-gacha-theme-domain-bugs.md` | Step 4 |
| 2 | `high-pitybar-string-width-animation-crash.md` | High | `fix-mobile-gacha-theme-domain-bugs.md` | Step 1 |
| 3 | `medium-pity-bar-animated-width-type-error.md` | Medium | `fix-mobile-gacha-theme-domain-bugs.md` | Step 1 (DUPLICATE of #2) |
| 4 | `medium-collection-useeffect-stale-closure.md` | Medium | `fix-web-frontend-bugs.md` | Step 7a |
| 5 | `medium-navigation-type-safety-lost-with-as-never-casts.md` | Medium | `fix-mobile-scaffold-nav-ux-bugs.md` | Step A3 |
| 6 | `medium-gacha-screens-duplicate-nav-type-definitions.md` | Medium | `fix-mobile-gacha-theme-domain-bugs.md` | Step 2 |
| 7 | `medium-pull-page-selected-banner-not-synced.md` | Medium | `fix-mobile-gacha-theme-domain-bugs.md` | Step 6 (web page, NOT mobile) |
| 8 | `high-maintabs-uses-placeholders-not-real-screens.md` | High | `fix-mobile-scaffold-nav-ux-bugs.md` | Steps A1+A2 |
| 9 | `low-accessibility-missing-labels-throughout.md` | Low | `fix-mobile-scaffold-nav-ux-bugs.md` | Group E (DEFERRED) |

## Severity: High (composite -- 3 High + 5 Medium + 1 Low)

---

## Confirmed Duplicates

**Tickets #2 and #3 are the same bug.** Both describe `PityBar.tsx:46` passing a template-literal
string to `withTiming()` via an `as unknown as number` double-cast. Ticket #2 (High severity,
filed by code-review-agent) is the more complete report. Ticket #3 (Medium severity, filed by
Mobile Code Review Agent) should be closed as duplicate after the fix.

**Ticket #6 is a duplicate of a separate ticket** (`medium-duplicate-gacha-stack-param-list.md`).
Both describe the same three gacha screens independently defining `GachaStackParamList`. This is
already tracked in the existing plan.

---

## Architectural Review of Existing Plans

I have reviewed all three existing plans for correctness, completeness, and risk. Here are my
findings.

### Plan 1: `fix-mobile-gacha-theme-domain-bugs.md`

**Covers tickets:** #1 (hardcoded pity), #2/#3 (PityBar animation crash), #6 (duplicate nav types),
#7 (web Pull page URL sync)

**Verdict: CORRECT with minor notes.**

- **Step 1 (PityBar animation fix):** The `onLayout` + `useSharedValue` approach is the correct
  standard pattern for Reanimated pixel-based animation. One minor issue: the plan's `fillStyle`
  uses `trackWidth.value * progress` where `progress` is a regular JS variable (not a shared value).
  Reanimated worklets CAN capture regular JS values as "frozen" captures, but they won't react to
  prop changes. Since `progress` is derived from `currentPity` / `hardPity` props, the animated
  style needs to re-create when these props change. The `useAnimatedStyle` hook will re-evaluate
  on each render cycle, so this actually works correctly -- the worklet closure captures the new
  `progress` value on each re-render. **No fix needed**, but the implementer should understand this.

- **Step 2 (shared GachaStackParamList):** Correct. The type should be defined in `navigation/types.ts`
  and imported by all three gacha screens.

  **IMPORTANT INTERACTION with Plan 2:** The scaffold nav plan (`fix-mobile-scaffold-nav-ux-bugs.md`
  Step A1) ALSO defines `GachaStackParamList` in `navigation/types.ts`. These two plans must be
  coordinated -- they should produce the SAME type definition. Both plans define identical types:
  ```typescript
  export type GachaStackParamList = {
    BannerCarousel: undefined
    PullAnimation: { highestRarity: string }
    PullResults: undefined
    PullHistory: undefined
    Rates: undefined
  }
  ```
  **Resolution:** Execute Plan 2 Step A1 FIRST (it defines all stack param lists including Gacha).
  Then Plan 1 Step 2 becomes "remove local type, import from navigation/types.ts" with no
  additional type definition needed.

- **Step 4 (hardcoded pity values):** The plan proposes parsing `pity_json` from the banner with
  fallback to `DEFAULT_PITY_CONFIG`. This is correct. However, I want to flag that the `Banner` type
  in `packages/engine/src/types.ts` includes `pity_json: string | null` and `rates_json: string | null`,
  and these ARE included in the `GetBannersResponse` because that response extends `Banner`. The
  plan correctly identifies this data path.

  **One concern:** The plan uses manual `JSON.parse` with type guards. This is correct since
  `safeParseJson` is a worker utility. The try-catch pattern with typeof checks is the right
  approach for the mobile client.

- **Step 6 (web Pull page URL sync):** Correct. The `useEffect` watching `searchParams` with
  intentional exclusion of `selectedBanner` from deps is the right pattern. The eslint-disable
  comment is necessary.

### Plan 2: `fix-mobile-scaffold-nav-ux-bugs.md`

**Covers tickets:** #5 (navigation type casts), #8 (MainTabs placeholders), #9 (accessibility -- deferred)

**Verdict: CORRECT with one important warning.**

- **Step A1 (types.ts):** Correct. Defines `GachaStackParamList`, `CampaignStackParamList`, and
  `InventoryStackParamList`. Updates `MainTabParamList` to use `NavigatorScreenParams<...>` for
  tabs with nested stacks.

- **Step A2 (MainTabs.tsx):** Correct approach -- replace placeholders with nested stack navigators.

  **WARNING about `ChapterSelectScreen`:** The plan correctly notes that `ChapterSelectScreen`
  has an `onChapterPress` prop requirement. I verified this -- the screen component at
  `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/campaign/ChapterSelectScreen.tsx`
  needs to be checked for how it handles navigation. Looking at the file, it imports from the
  battle store and uses stage data. The plan defers full campaign wiring to Agent 4, which is
  the correct boundary decision. The `CampaignNavigator` should register `ChapterSelect` as the
  initial route, and additional screens can be added later.

- **Step A3 (remove type casts):** Correct approach. The plan provides detailed instructions for
  each file.

  **Note on `CharacterGridScreen` line 238:** The empty-state "Go to Resurrect" button uses
  `(navigation as any).navigate('Gacha')`. The plan suggests `CommonActions.navigate` which is the
  cleanest cross-navigator navigation pattern. This is correct.

  **Note on `HomeScreen` navigation:** The HomeScreen is a tab screen that navigates to sibling
  tabs. After Step A1 updates `MainTabParamList` to use `NavigatorScreenParams`, the call
  `navigation.navigate('Main', { screen: 'Gacha' })` should typecheck correctly without `as any`
  because the global `RootParamList` declaration includes `Main: NavigatorScreenParams<MainTabParamList>`.

- **Ticket #9 (Accessibility -- DEFERRED):** The plan correctly defers this as a Large-effort
  systematic issue that should be its own plan. It does include a minimal fix for the `TabIcon`
  component (adding `accessibilityLabel`) since `MainTabs.tsx` is already being modified. This
  is the right approach.

### Plan 3: `fix-web-frontend-bugs.md`

**Covers ticket:** #4 (Collection stale closure), plus 8 other web bugs

**Verdict: CORRECT.**

- **Step 7a (Collection.tsx stale closure fix):** The plan adds `search` (via `debouncedSearch`)
  to the `useEffect` dependency array. The debounce mechanism is a good UX addition that the
  original ticket did not require but prevents excessive API calls. The plan correctly moves the
  API call logic into the `useEffect` body, eliminating the `load()` function and its closure issues.

  The inline `load()` function was the root cause -- it closed over `search` but `search` was not
  in the effect's dependency array. The plan's refactor inlines the fetch logic into the effect,
  making all state dependencies explicit. This is the correct fix.

---

## Execution Order

Due to dependencies between the three plans, the following execution order is required:

```
PHASE 1: Navigation Foundation (BLOCKING -- other fixes depend on this)
  1. Plan 2, Step A1: Add nested stack param lists to navigation/types.ts
     File: apps/mobile/src/navigation/types.ts
     Adds: GachaStackParamList, CampaignStackParamList, InventoryStackParamList
     Updates: MainTabParamList to use NavigatorScreenParams

  2. Plan 2, Step A2: Replace placeholders in MainTabs.tsx
     File: apps/mobile/src/navigation/MainTabs.tsx
     Replaces: Placeholder imports with nested stack navigators
     Resolves: Ticket #8 (High -- MainTabs placeholders)

PHASE 2: Gacha Domain Fixes (can run in parallel with Phase 3)
  3. Plan 1, Step 2: Remove local nav types from gacha screens
     (Now just importing from types.ts -- Step A1 already defined the type)
     Files: BannerCarouselScreen.tsx, PullAnimationScreen.tsx, PullResultsScreen.tsx
     Resolves: Ticket #6 (Medium -- duplicate nav types)

  4. Plan 1, Step 1: Fix PityBar animated width crash
     File: apps/mobile/src/components/gacha/PityBar.tsx
     Resolves: Tickets #2 and #3 (High/Medium -- animation crash)

  5. Plan 1, Step 4: Fix hardcoded pity values
     File: apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx
     Resolves: Ticket #1 (High -- hardcoded pity)

PHASE 3: Navigation Type Safety (can run in parallel with Phase 2)
  6. Plan 2, Step A3: Remove all `as never` and `as any` casts
     Files: HomeScreen.tsx, CharacterGridScreen.tsx, CharacterDetailScreen.tsx
     Resolves: Ticket #5 (Medium -- navigation type casts)

PHASE 4: Web Frontend (independent of Phases 1-3)
  7. Plan 3, Step 7a: Fix Collection.tsx stale closure
     File: apps/web/src/pages/Collection.tsx
     Resolves: Ticket #4 (Medium -- stale closure)

  8. Plan 1, Step 6: Fix Pull page URL param sync
     File: apps/web/src/pages/Pull.tsx
     Resolves: Ticket #7 (Medium -- banner not synced)

DEFERRED:
  9. Ticket #9 (Low -- accessibility labels) -- separate plan needed
     Minimal fix: Add accessibilityLabel to TabIcon in MainTabs.tsx during Phase 1
```

---

## Detailed Fix Instructions Per Ticket

### Ticket #1: PityBar Hardcoded Values (High)

**Root Cause (VERIFIED):**
`/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` lines 260-264:
```tsx
<PityBar
  currentPity={pityData.pull_count}
  softPityStart={60}
  hardPity={80}
/>
```
The values 60/80 are hardcoded. The engine defaults are 75/90. The theme.json uses 60/80. Neither
source is consulted at runtime.

**Fix:** Parse `pity_json` from the banner data. Fall back to engine `DEFAULT_PITY_CONFIG`.

**Implementation:** Follow `fix-mobile-gacha-theme-domain-bugs.md` Step 4. Key change:
```tsx
import { DEFAULT_PITY_CONFIG } from '@zombie-gacha/engine'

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

// Then in JSX:
<PityBar
  currentPity={pityData.pull_count}
  softPityStart={pityConfig.soft_pity_start}
  hardPity={pityConfig.hard_pity}
/>
```

**Blast Radius:** Low. Only `BannerCarouselScreen.tsx` changes. PityBar's interface is unchanged.
**Flows affected:** `banner-list`, `pull-execute`

---

### Ticket #2: PityBar Animation Crash (High) + Ticket #3 (Duplicate)

**Root Cause (VERIFIED):**
`/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/gacha/PityBar.tsx` line 46:
```tsx
width: withTiming(`${progress * 100}%` as unknown as number, {
```
The `as unknown as number` double-cast hides the TypeScript error. `withTiming()` expects a numeric
pixel value. The native Reanimated worklet receives a string, causing undefined behavior.

**Fix:** Use `onLayout` to measure the track container's pixel width, store in a `useSharedValue`,
then animate `width: withTiming(trackWidth.value * progress, ...)`.

**Implementation:** Follow `fix-mobile-gacha-theme-domain-bugs.md` Step 1.

**Full replacement for the component function (lines 34-84):**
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

  return (
    <View style={styles.container}>
      <View style={styles.labelRow}>
        <Text style={styles.label}>Pity</Text>
        <Text style={[styles.count, isInSoftPity && { color: barColor }]}>
          {currentPity}/{hardPity}
        </Text>
      </View>
      <View style={styles.track} onLayout={onTrackLayout}>
        <Animated.View style={[styles.fill, fillStyle]} />
        {/* Soft pity marker */}
        <View
          style={[
            styles.marker,
            { left: `${(softPityStart / hardPity) * 100}%` },
          ]}
        />
      </View>
      <View style={styles.markerLabels}>
        <Text style={styles.markerLabel}>0</Text>
        <Text
          style={[
            styles.markerLabel,
            { position: 'absolute', left: `${(softPityStart / hardPity) * 100}%` },
          ]}
        >
          {softPityStart}
        </Text>
        <Text style={styles.markerLabel}>{hardPity}</Text>
      </View>
    </View>
  )
}
```

**Required import changes at top of file:**
```tsx
import React, { useCallback } from 'react'
import { View, Text, StyleSheet, type LayoutChangeEvent } from 'react-native'
import Animated, {
  useAnimatedStyle,
  useSharedValue,
  withTiming,
  Easing,
} from 'react-native-reanimated'
```

**Blast Radius:** Low. Isolated component. No consumers change.
**Flows affected:** `pity-update`

**Close ticket #3 as duplicate** after fix is applied.

---

### Ticket #4: Collection useEffect Stale Closure (Medium)

**Root Cause (VERIFIED):**
`/Users/work2021/gyatt-games/zombie/apps/web/src/pages/Collection.tsx` line 55:
```tsx
useEffect(() => { load() }, [page, rarity, element, cls])
```
The `load()` function at line 41 reads `search` state, but `search` is NOT in the dependency array.
When the user changes the search input, the effect does not re-run, so the API call uses a stale
`search` value.

**Fix:** Inline the fetch logic into the `useEffect` and add `search` (debounced) to the dependency
array.

**Implementation:** Follow `fix-web-frontend-bugs.md` Step 7a. The plan correctly adds a debounced
search mechanism to avoid excessive API calls:

```tsx
const [search, setSearch] = useState('')
const [debouncedSearch, setDebouncedSearch] = useState('')

useEffect(() => {
  const timer = setTimeout(() => setDebouncedSearch(search), 300)
  return () => clearTimeout(timer)
}, [search])

useEffect(() => {
  setLoading(true)
  setError('')
  const params: Record<string, string | number> = { page }
  if (rarity) params.rarity = rarity
  if (element) params.element = element
  if (cls) params.class = cls
  if (debouncedSearch) params.search = debouncedSearch

  charsApi.list(params as any)
    .then(d => { setChars(d.characters); setTotal(d.total) })
    .catch(err => { setError(err?.message || 'Failed to load characters') })
    .finally(() => setLoading(false))
}, [page, rarity, element, cls, debouncedSearch])
```

**Blast Radius:** Low. Single web page file. No mobile impact.
**Flows affected:** `character-list`

---

### Ticket #5: Navigation Type Casts (Medium)

**Root Cause (VERIFIED):**
Multiple screens use `as never` / `as any` casts on `navigation.navigate()` because the navigation
type system does not include nested stack param lists.

Locations:
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/home/HomeScreen.tsx` lines 126, 135, 144
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` lines 170, 238
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` line 123

**Fix:** Depends on Ticket #8 being fixed first (nested stack navigators must exist). Then:
1. Type `useNavigation()` with the correct stack's param list
2. Remove all `as never` and `as any` casts

**Implementation:** Follow `fix-mobile-scaffold-nav-ux-bugs.md` Step A3.

**Key changes per file:**

**HomeScreen.tsx** -- After types.ts update, the calls typecheck without casts:
```tsx
// Before:
navigation.navigate('Main', { screen: 'Gacha' } as any)
// After:
navigation.navigate('Main', { screen: 'Gacha' })
```

**CharacterGridScreen.tsx** -- Type the navigation hook:
```tsx
import type { NativeStackNavigationProp } from '@react-navigation/native-stack'
import type { InventoryStackParamList } from '../../navigation/types'

const navigation = useNavigation<NativeStackNavigationProp<InventoryStackParamList>>()

// Line 170 -- Before:
;(navigation as any).navigate('CharacterDetail', { characterId })
// After:
navigation.navigate('CharacterDetail', { characterId })

// Line 238 -- Before:
;(navigation as any).navigate('Gacha')
// After (cross-navigator navigation):
import { CommonActions } from '@react-navigation/native'
navigation.dispatch(CommonActions.navigate({ name: 'Gacha' }))
```

**CharacterDetailScreen.tsx** -- Type the navigation hook:
```tsx
import type { NativeStackNavigationProp } from '@react-navigation/native-stack'
import type { InventoryStackParamList } from '../../navigation/types'

const navigation = useNavigation<NativeStackNavigationProp<InventoryStackParamList>>()

// Line 123 -- Before:
;(navigation as any).navigate('Upgrade', { characterId: item.character.id })
// After:
navigation.navigate('Upgrade', { characterId: item.character.id })
```

**Blast Radius:** Low per file. These are navigation call changes only.
**Flows affected:** `user-profile`, `inventory-list`, `inventory-detail`, `inventory-favorite`
**Dependency:** Requires Ticket #8 (Step A1 types) to be completed first.

---

### Ticket #6: Gacha Screens Duplicate Nav Type (Medium)

**Root Cause (VERIFIED):**
Three gacha screen files independently define the same navigation param type:

1. `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` lines 61-67 (inline anonymous type)
2. `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx` lines 27-33 (`GachaStackParamList`)
3. `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx` lines 48-54 (`GachaStackParamList`)

**Fix:** Define `GachaStackParamList` once in `navigation/types.ts` and import in all three files.

**Implementation:** After Step A1 (Ticket #8) adds `GachaStackParamList` to `types.ts`, follow
`fix-mobile-gacha-theme-domain-bugs.md` Step 2 to update each file:

**BannerCarouselScreen.tsx:**
- Remove the inline type on lines 61-67
- Add: `import type { GachaStackParamList } from '../../navigation/types'`
- Change: `type GachaNavProp = NativeStackNavigationProp<GachaStackParamList>`

**PullAnimationScreen.tsx:**
- Remove `type GachaStackParamList = { ... }` on lines 27-33
- Add: `import type { GachaStackParamList } from '../../navigation/types'`
- Keep `PullAnimationRouteProp` and `PullAnimationNavProp` aliases

**PullResultsScreen.tsx:**
- Remove `type GachaStackParamList = { ... }` on lines 48-54
- Add: `import type { GachaStackParamList } from '../../navigation/types'`
- Keep `ResultsNavProp` alias

**Blast Radius:** Low. Import changes only. No runtime behavior changes.
**Flows affected:** `pull-execute`, `banner-list`, `pull-history`
**Dependency:** Requires Ticket #8 Step A1 to be completed first.

---

### Ticket #7: Pull Page Banner Not Synced (Medium)

**Root Cause (VERIFIED):**
`/Users/work2021/gyatt-games/zombie/apps/web/src/pages/Pull.tsx` line 33:
```tsx
const [selectedBanner, setSelectedBanner] = useState<string>(searchParams.get('banner') || '')
```
`useState` initial value is only used on mount. Subsequent `searchParams` changes (via React Router
navigation) do not update `selectedBanner`.

**Fix:** Add a `useEffect` that watches `searchParams` and syncs `selectedBanner`.

**Implementation:** Follow `fix-mobile-gacha-theme-domain-bugs.md` Step 6:

```tsx
// After line 37 (state declarations):
useEffect(() => {
  const bannerParam = searchParams.get('banner')
  if (bannerParam && bannerParam !== selectedBanner) {
    setSelectedBanner(bannerParam)
    setResults([])
  }
  // eslint-disable-next-line react-hooks/exhaustive-deps
}, [searchParams])
```

The `selectedBanner` dep is intentionally excluded to avoid infinite loops.

**Blast Radius:** Low. Single web page file.
**Flows affected:** `pull-execute`, `banner-list`

---

### Ticket #8: MainTabs Placeholders (High)

**Root Cause (VERIFIED):**
`/Users/work2021/gyatt-games/zombie/apps/mobile/src/navigation/MainTabs.tsx` lines 19-22 import
placeholder "Coming Soon" components. The real screens exist and are fully implemented.

**Fix:** Create nested stack navigators for each tab and register the real screen components.

**Implementation:** Follow `fix-mobile-scaffold-nav-ux-bugs.md` Steps A1 and A2.

**Step A1 -- types.ts** (add after `MainTabParamList`):
```typescript
export type GachaStackParamList = {
  BannerCarousel: undefined
  PullAnimation: { highestRarity: string }
  PullResults: undefined
  PullHistory: undefined
  Rates: undefined
}

export type CampaignStackParamList = {
  ChapterSelect: undefined
  StageGrid: { chapterId: string }
  StageDetail: { stageId: string }
  TeamFormation: { stageId: string }
  Battle: { stageId: string }
}

export type InventoryStackParamList = {
  CharacterGrid: undefined
  CharacterDetail: { characterId: string }
  Upgrade: { characterId: string }
}
```

Update `MainTabParamList`:
```typescript
export type MainTabParamList = {
  Home: undefined
  Gacha: NavigatorScreenParams<GachaStackParamList>
  Campaign: NavigatorScreenParams<CampaignStackParamList>
  Inventory: NavigatorScreenParams<InventoryStackParamList>
  Shop: undefined
}
```

**Step A2 -- MainTabs.tsx:** Replace placeholder imports with nested stack navigators.
See `fix-mobile-scaffold-nav-ux-bugs.md` Step A2 for the full replacement code.

Key points:
- `GachaNavigator` wraps BannerCarouselScreen, PullAnimationScreen, PullResultsScreen
- `CampaignNavigator` wraps ChapterSelectScreen (additional screens deferred to Agent 4)
- `InventoryNavigator` wraps CharacterGridScreen, CharacterDetailScreen
- `ShopScreen` used directly (no sub-navigation needed)

**Blast Radius:** Medium. Core navigation structure change. All tab navigation flows affected.
**Flows affected:** `nav-main-tabs`, `banner-list`, `pull-execute`, `campaign-chapter-list`, `inventory-list`, `shop-list`

---

### Ticket #9: Accessibility Labels (Low -- DEFERRED)

**Root Cause (VERIFIED):**
Systematic absence of `accessibilityLabel`, `accessibilityRole`, and `accessibilityHint` across
all interactive components and screens. This is a Large-effort enhancement, not a bug fix.

**Recommendation:** Defer to a separate plan (`plan-mobile-accessibility-pass.md`). The existing
scaffold nav plan correctly identifies this as needing coordination across all mobile agents.

**Minimal fix during Phase 1:** When modifying `MainTabs.tsx` for Ticket #8, add `accessibilityLabel`
to the `TabIcon` component:

```tsx
function TabIcon({ icon, focused, label }: { icon: string; focused: boolean; label: string }) {
  return (
    <Text
      style={[
        styles.tabIcon,
        { color: focused ? colors.accent : colors.textMuted },
      ]}
      accessibilityLabel={label}
    >
      {icon}
    </Text>
  )
}
```

Then update each tab's `tabBarIcon` to pass `label`:
```tsx
tabBarIcon: ({ focused }) => <TabIcon icon="..." focused={focused} label="Home" />,
tabBarIcon: ({ focused }) => <TabIcon icon="..." focused={focused} label="Resurrect" />,
tabBarIcon: ({ focused }) => <TabIcon icon="..." focused={focused} label="Campaign" />,
tabBarIcon: ({ focused }) => <TabIcon icon="..." focused={focused} label="Collection" />,
tabBarIcon: ({ focused }) => <TabIcon icon="..." focused={focused} label="Shop" />,
```

**Blast Radius:** N/A for the deferred work. Low for the minimal TabIcon fix.

---

## Full Blast Radius Summary

| File | Tickets | Flows Affected | Change Type | Risk |
|------|---------|---------------|-------------|------|
| `apps/mobile/src/navigation/types.ts` | #5, #6, #8 | nav-auth-flow, nav-main-tabs | Add nested stack param lists | Medium |
| `apps/mobile/src/navigation/MainTabs.tsx` | #8, #9 (minimal) | nav-main-tabs | Replace placeholders with stack navigators | Medium |
| `apps/mobile/src/components/gacha/PityBar.tsx` | #2, #3 | pity-update | Fix animated width to use pixels | Low |
| `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` | #1, #6 | banner-list, pull-execute | Use real pity config; import shared nav type | Medium |
| `apps/mobile/src/screens/gacha/PullAnimationScreen.tsx` | #6 | pull-execute | Import shared nav type | Low |
| `apps/mobile/src/screens/gacha/PullResultsScreen.tsx` | #6 | pull-execute, pull-history | Import shared nav type | Low |
| `apps/mobile/src/screens/home/HomeScreen.tsx` | #5 | user-profile, banner-list | Remove `as any` casts | Low |
| `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` | #5 | inventory-list | Remove `as any`/`as never` casts; type navigation | Low |
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | #5 | inventory-detail, inventory-favorite | Remove `as any` cast; type navigation | Low |
| `apps/web/src/pages/Collection.tsx` | #4 | character-list | Add search to deps; debounce; error state | Low |
| `apps/web/src/pages/Pull.tsx` | #7 | pull-execute, banner-list | Sync selectedBanner with URL params | Low |

---

## Verification Checklist

### After Phase 1 (Tickets #8, #9 minimal)
- [ ] All 5 tabs render real content (no "Coming Soon" text)
- [ ] Tab bar icons have accessibility labels
- [ ] `pnpm typecheck` passes

### After Phase 2 (Tickets #1, #2, #3, #6)
- [ ] PityBar animates smoothly on iOS simulator (no crash)
- [ ] PityBar does NOT crash the Reanimated worklet thread
- [ ] PityBar shows correct thresholds from banner data (not hardcoded 60/80)
- [ ] PityBar falls back to engine defaults (75/90) when no pity_json
- [ ] Navigation between BannerCarousel -> PullAnimation -> PullResults works
- [ ] No duplicate `GachaStackParamList` definitions remain in gacha screen files

### After Phase 3 (Ticket #5)
- [ ] No `as never` or `as any` casts remain in navigation calls
- [ ] HomeScreen quick links navigate to Gacha/Campaign/Inventory tabs
- [ ] CharacterGridScreen -> CharacterDetail navigation works
- [ ] CharacterDetailScreen -> Upgrade navigation works
- [ ] Empty inventory "Go to Resurrect" button navigates to Gacha tab

### After Phase 4 (Tickets #4, #7)
- [ ] Collection page: search changes trigger debounced re-fetch
- [ ] Collection page: form submit flushes debounce immediately
- [ ] Pull page: navigating to `/pull?banner=xyz` selects the correct banner
- [ ] Pull page: changing URL params updates the selected banner

### Global
- [ ] `pnpm typecheck` passes across all packages
- [ ] No new TypeScript errors introduced

---

## Rollback Plan

Each phase is independently revertible:

- **Phase 1:** Revert `types.ts` and `MainTabs.tsx` changes, restore placeholder imports
- **Phase 2:** Revert PityBar.tsx, BannerCarouselScreen.tsx, and gacha screen import changes
- **Phase 3:** Restore `as any`/`as never` casts in HomeScreen, CharacterGridScreen, CharacterDetailScreen
- **Phase 4:** Revert Collection.tsx and Pull.tsx to original versions

No migrations, no data format changes, no API contract changes. All changes are pure frontend.

---

## Follow-up Items

- [ ] **Close ticket #3** (`medium-pity-bar-animated-width-type-error.md`) as duplicate of ticket #2
- [ ] **Close ticket #6** (`medium-gacha-screens-duplicate-nav-type-definitions.md`) as duplicate of existing `medium-duplicate-gacha-stack-param-list.md` if that ticket also exists
- [ ] **File plan:** `plan-mobile-accessibility-pass.md` for systematic a11y labeling (ticket #9)
- [ ] **Wire remaining campaign sub-screens** in CampaignNavigator (Agent 4's responsibility)
- [ ] **Wire Upgrade screen** in InventoryNavigator (Agent 5's responsibility)
- [ ] **Wire PullHistory and Rates screens** in GachaNavigator (Agent 3's responsibility)
- [ ] **Delete placeholder files** after confirming no imports remain: GachaPlaceholder.tsx, CampaignPlaceholder.tsx, InventoryPlaceholder.tsx, ShopPlaceholder.tsx
- [ ] **File ticket:** "Banner list API should include pity thresholds per banner" to avoid client-side pity_json parsing
