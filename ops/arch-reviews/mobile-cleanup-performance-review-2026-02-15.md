# Architecture Review: Mobile App — Cleanup Correctness & Performance

> Date: 2026-02-15
> Reviewer: Architect Agent
> Overall Health: Good
> Scope: `zombie/apps/mobile/` only — cleanup correctness (top priority) and performance

## Executive Summary

The mobile app demonstrates solid cleanup discipline in most areas. Reanimated shared values are consistently cleaned up via `cancelAnimation` in effect teardowns. The custom `useScreenFocus` hook provides a reliable pattern for pausing/resuming animations on navigation transitions. The BattleScreen timer management is exemplary. However, there are two critical issues — an unbounded SFX audio cache that leaks memory across the entire app lifetime, and React Query `refetchInterval` timers that fire while the app is backgrounded — plus several high-priority cleanup gaps around BGM lifecycle, store reset on logout, and unnecessary re-computation in the inventory grid.

## Scorecard

| Dimension | Rating | Notes |
|-----------|--------|-------|
| Cleanup — Timers & Intervals | A | BattleScreen, CountdownTimer, ShopScreen all clean up properly |
| Cleanup — Reanimated Animations | A | Consistent cancelAnimation in teardowns across all screens |
| Cleanup — React Navigation Lifecycle | A | useScreenFocus pattern well-adopted; focus/blur handled |
| Cleanup — Audio Lifecycle | C | SFX cache never freed; BGM stash/restore has edge cases |
| Cleanup — React Query | B | Good config, but refetchInterval fires on background tabs |
| Cleanup — Zustand Stores | C | 5 of 8 stores not reset on logout; stale state persists |
| Performance — Re-renders | B | Most screens well-memoized; inventory grid has wasteful re-parses |
| Performance — Bundle/Memory | B | PullAnimation particle count is high but bounded; audio cache is the real concern |

## Findings

### Critical Issues (must fix before launch)

#### CRIT-1: SFX Audio Cache Grows Unbounded, Never Unloaded

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/audio-manager.ts`

The `sfxCache` Map stores `Audio.Sound` objects keyed by asset path. Once a sound effect is loaded, it stays in memory forever. With 60+ named SFX functions in `sounds.ts`, a user who plays through the gacha flow, campaign, inventory, and shop will accumulate dozens of cached `Audio.Sound` objects. There is no eviction, no LRU, and no cache clearing on logout.

```typescript
// audio-manager.ts — sfxCache never has entries removed
const sfxCache = new Map<string, Audio.Sound>()

export async function playSFX(asset: number) {
  const key = String(asset)
  let sound = sfxCache.get(key)
  if (!sound) {
    const { sound: s } = await Audio.Sound.createAsync(asset)
    sfxCache.set(key, s)
    sound = s
  }
  await sound.replayAsync()
}
```

On native, each `Audio.Sound` holds a reference to the underlying platform audio decoder. On Android, this counts against the limited AudioTrack pool. If the pool is exhausted, new sounds silently fail.

**Impact:** Memory leak proportional to number of unique SFX played. On long sessions or low-memory devices, audio may stop working entirely.

**Recommendation:** Add a `clearSFXCache()` function that calls `sound.unloadAsync()` on every entry and clears the Map. Call it from the logout handler. Optionally add an LRU cap (e.g., 20 most-recently-used sounds).

**Bug ticket filed:** `ops/bugs/audio-sfx-cache-never-unloaded.md`

---

#### CRIT-2: refetchInterval Fires While App Is Backgrounded

**Files:**
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useBanners.ts` (line 31: `refetchInterval: 60_000`)
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useInfection.ts` (line 49: `refetchInterval: 60_000`)

React Query's `refetchInterval` does not respect React Native `AppState`. When the user switches to another app or locks their phone, the 60-second polling continues, burning battery and potentially waking the network radio on mobile devices. On iOS, if the app is still in the "suspended but not terminated" state, these fetches fire as no-ops that waste CPU cycles. On Android, the behavior varies by OEM — some keep the JS thread alive longer.

**Impact:** Battery drain, unnecessary network usage on metered connections, potential rate limiting from the server if many users are "polling while backgrounded."

**Recommendation:** Either:
1. Use `refetchIntervalInBackground: false` (React Query option) — simplest fix.
2. Or wrap the `refetchInterval` in an `AppState`-aware value that returns `false` when backgrounded.

Option 1 is a one-line fix per hook:

```typescript
refetchInterval: 60_000,
refetchIntervalInBackground: false,  // <-- add this
```

**Bug ticket filed:** `ops/bugs/refetch-interval-fires-in-background.md`

---

### High-Priority Issues (fix soon)

#### HIGH-1: PullAnimationScreen BGM Not Cleaned Up on Skip/Unmount

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx`

The screen calls `stashAndPlayBGM(pullTrack)` to replace the current BGM with pull-specific music. When the user finishes watching or taps "Skip," the screen navigates away. However, `restoreBGM()` is called only in the `onFinish` callback, not in a `useEffect` cleanup. If the component unmounts via a navigation gesture (swipe back on iOS) or an error boundary catch before `onFinish` fires, the pull BGM keeps playing and the original BGM is never restored.

```typescript
// PullAnimationScreen.tsx — no useEffect cleanup for BGM
const handleFinish = useCallback(() => {
  restoreBGM()  // Only called here, not in a cleanup function
  navigation.replace('PullResults', { results: route.params.results })
}, [navigation, route.params.results])
```

**Recommendation:** Add a `useEffect` cleanup:

```typescript
useEffect(() => {
  stashAndPlayBGM(pullTrack)
  return () => { restoreBGM() }
}, [])
```

Remove the `restoreBGM()` from `handleFinish` to avoid double-restore.

**Bug ticket filed:** `ops/bugs/pull-animation-bgm-not-cleaned-up.md`

---

#### HIGH-2: Zustand Stores Not Reset on Logout

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useAuth.ts`

The logout handler clears the `authStore`, `userStore`, and `queryClient`, but does NOT reset the `bannerStore`, `battleStore`, `inventoryStore`, `shopStore`, or `infectionStore`:

```typescript
// useAuth.ts — logout only clears 2 of 8 stores
onSuccess: () => {
  useAuthStore.getState().logout()
  useUserStore.getState().reset()
  queryClient.clear()
}
```

After logout, if a different user logs in on the same device, they see stale data from the previous user's session in bannerStore (selected banner, animation state), battleStore (team formation, combat log), inventoryStore (filters, sort order), shopStore (purchase flow state), and infectionStore (infection warnings).

**Impact:** Data leakage between user accounts. While mostly cosmetic (server data will be re-fetched), the infection warnings and battle team state could confuse the new user. The `shopStore` purchase state machine could be stuck in `confirming` or `purchasing` from the previous session.

**Recommendation:** Every Zustand store should have a `reset()` or `clear()` action. The logout handler should call all of them:

```typescript
onSuccess: () => {
  useAuthStore.getState().logout()
  useUserStore.getState().reset()
  useBannerStore.getState().reset()
  useBattleStore.getState().reset()
  useInventoryStore.getState().reset()
  useShopStore.getState().reset()
  useInfectionStore.getState().clear()
  queryClient.clear()
}
```

Note: `infectionStore` already has `clear()`. Most other stores need a `reset()` method added.

**Bug ticket filed:** `ops/bugs/zustand-stores-not-reset-on-logout.md`

---

#### HIGH-3: CountdownTimer onExpire in Dependency Array

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/ui/CountdownTimer.tsx`

The `useEffect` that manages the countdown interval includes `onExpire` in its dependency array. If the parent passes an unstable `onExpire` callback (inline arrow function without `useCallback`), the interval is torn down and recreated every render. This causes visible timer flickering and resets the countdown momentarily.

```typescript
useEffect(() => {
  const id = setInterval(() => {
    // ... countdown logic
    if (remaining <= 0) {
      clearInterval(id)
      onExpire?.()
    }
  }, tick)
  return () => clearInterval(id)
}, [targetDate, onExpire, tick])  // onExpire causes re-subscription
```

This is already being triggered in HomeScreen where `DailyRitualCard` passes an inline callback:

```tsx
<CountdownTimer targetDate={nextReset} onExpire={() => refetchUser()} />
```

**Recommendation:** Use a ref for `onExpire`:

```typescript
const onExpireRef = useRef(onExpire)
onExpireRef.current = onExpire

useEffect(() => {
  // ... use onExpireRef.current instead of onExpire
}, [targetDate, tick])  // remove onExpire from deps
```

**Bug ticket filed:** `ops/bugs/countdown-timer-onexpire-dep-array.md`

---

#### HIGH-4: Inventory Grid Re-Parses stats_json on Every Filter Change

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

The `filteredCharacters` computation uses `useMemo` but includes the full `characters` array. When the user toggles a filter (rarity, element), the entire array is re-filtered. Inside the filter/sort logic, `stats_json` is re-parsed from its string form for every character on every filter change:

```typescript
const filteredCharacters = useMemo(() => {
  let result = [...characters]
  // ... filter by rarity, element
  // sort branch:
  result.sort((a, b) => {
    const statsA = JSON.parse(a.stats_json)  // Parsed every sort comparison
    const statsB = JSON.parse(b.stats_json)
    return statsB.power - statsA.power
  })
  return result
}, [characters, filters, sortBy])
```

For a collection of 200 characters sorted by power, this is ~400 `JSON.parse` calls per filter toggle (each comparison parses both sides). The sort is O(n log n) comparisons, so actual parse count is `~2 * n * log2(n)` = ~3,000 parses for 200 characters.

**Recommendation:** Parse `stats_json` once into a Map keyed by character ID, memoized on `characters` alone:

```typescript
const statsMap = useMemo(() => {
  const map = new Map()
  for (const c of characters) {
    map.set(c.id, JSON.parse(c.stats_json))
  }
  return map
}, [characters])

const filteredCharacters = useMemo(() => {
  // ... use statsMap.get(a.id).power in sort
}, [characters, filters, sortBy, statsMap])
```

---

#### HIGH-5: PullAnimation Creates 94 Shared Values for Mythic Pulls

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/gacha/PullAnimation.tsx`

The PullAnimation component creates 22 base shared values (opacity, scale, rotation, glow, etc.) plus 36 burst particle shared values for mythic rarity (each particle has x, y, opacity). All are created unconditionally at the component top level:

```typescript
// Always created, even for Common/Rare pulls that don't use them
const burstParticles = useMemo(() =>
  Array.from({ length: 36 }, (_, i) => ({
    x: useSharedValue(0),
    y: useSharedValue(0),
    opacity: useSharedValue(0),
  })),
[])
```

For Common/Rare/Epic pulls, the burst particles are never animated but still occupy Reanimated's native shared value table. This is 108 native bridge slots (36 * 3) wasted.

**Recommendation:** Conditionally create particles based on rarity, or reduce the count. 12-16 particles are sufficient for a visually compelling burst effect. Alternatively, use a single shared value driving a procedural particle system rather than individual shared values per particle.

---

### Medium Issues

#### MED-1: playBGM Crossfade Leaves Old Sound Object If Component Unmounts Mid-Fade

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/audio-manager.ts`

The `playBGM` function performs a 500ms crossfade between the old and new BGM tracks. During the fade, both `Audio.Sound` objects exist. If the component that triggered `playBGM` unmounts during the fade window, the old sound's `unloadAsync()` will still fire (good), but there is a potential race: if `playBGM` is called again before the fade completes, three sounds exist simultaneously.

The code does handle this with an `_activeBGM` reference swap, but the intermediate sound may not get `unloadAsync()` called if the timing is tight. This is a low-probability leak.

**Recommendation:** Track all in-flight fade operations and ensure `unloadAsync()` is called on every Sound that leaves `_activeBGM`, using a Set of "pending unloads."

---

#### MED-2: CharacterGridScreen renderItem Has Unstable Dependencies

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

The `renderItem` callback for FlashList uses `useCallback` but depends on `navigation` which is stable, and `resolveArtUrl` which is a module-level import (stable). However, the component also captures `visibility` state in closures used by item press handlers. If `visibility` changes (e.g., a "show stats" toggle), all items re-render because FlashList sees a new `renderItem` reference.

**Recommendation:** Move the visibility state into a ref for the press handler, keeping the `renderItem` callback reference stable. Or use `extraData` prop on FlashList to explicitly control re-renders.

---

#### MED-3: PullResultsScreen Sound Effects Fire Without Cleanup Guard

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx`

The screen plays sound effects (reveal sounds per rarity) during the results display. These `playSFX` calls are fire-and-forget async calls. If the user navigates away quickly (taps "Done" immediately), the sounds continue playing from the SFX cache. While not a memory leak (the sounds are short), it creates an jarring audio experience where reveal sounds play over the next screen's BGM.

**Recommendation:** Add a `mountedRef` guard:

```typescript
const mounted = useRef(true)
useEffect(() => () => { mounted.current = false }, [])

// Before each playSFX:
if (mounted.current) playSFX(revealSound)
```

---

#### MED-4: BattleScreen processTurn May Overflow Combat Log

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/battle.ts`

The `processTurn` function pushes entries to `combatLog` array without any cap. In very long battles (e.g., high-HP enemies with low-power teams), the combat log can grow to thousands of entries. Each entry is a plain object, so memory is linear, but the FlatList rendering the combat log will struggle with thousands of items.

**Recommendation:** Cap the combat log at 200 entries (FIFO), or use a windowed approach that only keeps the last N turns.

---

#### MED-5: Module-Level Chapter Cache in MainTabs.tsx Is Never Invalidated

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/navigation/MainTabs.tsx`

```typescript
let _cachedChapters: ReturnType<typeof buildChapterList> | null = null
function getChapters() {
  if (!_cachedChapters) _cachedChapters = buildChapterList()
  return _cachedChapters
}
```

This module-level singleton caches the chapter list for the app's lifetime. If chapters are ever updated from the server (e.g., new chapter released), the user must force-quit and reopen the app to see changes. This is currently acceptable since chapters are hardcoded mock data, but will become a bug when the campaign system is server-driven.

**Recommendation:** Move to a React Query hook (`useChapters`) that fetches from the server, once the campaign API exists.

---

### Recommendations (nice-to-have)

#### REC-1: Add AbortController to API Client for Request Cancellation

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/client.ts`

The `apiClient` function does not accept or use an `AbortController` signal. React Query supports query cancellation via `signal` passed to `queryFn`, but the client ignores it. This means navigation away from a screen with an in-flight query does not cancel the HTTP request — it completes in the background and the response is discarded.

**Recommendation:** Accept `signal` in `apiClient` options and pass it to `fetch`:

```typescript
export async function apiClient<T>(path: string, opts?: { signal?: AbortSignal; ... }) {
  const res = await fetch(url, { ...fetchOpts, signal: opts?.signal })
  // ...
}
```

Then in hooks:

```typescript
queryFn: ({ signal }) => apiClient<T>('/api/...', { signal }),
```

---

#### REC-2: Use FlashList `extraData` for Filter State

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

FlashList's `extraData` prop should include any state that affects item rendering but is not part of the `data` array itself. Currently, filter/sort state changes cause a full data swap (new filtered array), but visual state like "show power overlay" should use `extraData` to trigger efficient re-renders.

---

#### REC-3: Debounce Search Input in Inventory Filter

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

If a search/text filter is added to the inventory grid (likely future feature), ensure it is debounced to avoid re-filtering on every keystroke. The current filter-by-rarity/element is instant (tap-based), which is fine.

---

#### REC-4: Use Dimensions Once, Not Per-Render

Several components call `Dimensions.get('window')` inline. While React Native caches this, it is cleaner to use `useWindowDimensions()` hook which handles orientation changes and provides stable values.

---

### Strengths (what is done well)

#### STR-1: useScreenFocus Pattern Is Excellent

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/useScreenFocus.ts`

The custom `useScreenFocus` hook returns both a reactive `focused` state and a `isFocused` ref. Screens use the state to drive Reanimated `paused` behavior, and the ref for synchronous checks in callbacks. This avoids the common "animation runs on unfocused screen" bug. Adopted consistently in BannerCarouselScreen, CharacterDetailScreen, BattleScreen, and HomeScreen.

#### STR-2: Reanimated Animation Cleanup Is Thorough

Every screen that creates `useSharedValue` or `useAnimatedStyle` properly cancels animations in `useEffect` teardown:

```typescript
useEffect(() => {
  glowOpacity.value = withRepeat(withTiming(1, { duration: 2000 }), -1, true)
  return () => { cancelAnimation(glowOpacity) }
}, [])
```

This pattern is followed in BannerCarouselScreen (glow title), HomeScreen (quick link animations, daily ritual glow), LoginScreen (shimmer), CharacterDetailScreen (via useCharacterAnimations), and PullAnimation (all 22+ values).

#### STR-3: BattleScreen Timer Management Is Exemplary

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/campaign/BattleScreen.tsx`

The battle tick interval is:
1. Created in `useEffect` with `setInterval`
2. Cleaned up in the return function with `clearInterval`
3. Paused when the screen loses focus (via `useScreenFocus`)
4. Stopped when battle ends (via `isFinished` guard)
5. Uses `useShallow` for Zustand selectors to prevent unnecessary re-renders

#### STR-4: Audio Manager Handles Race Conditions

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/audio-manager.ts`

The audio manager uses an `_audioReady` deferred promise to prevent playback calls before `Audio.setAudioModeAsync` completes. The `fadeOut` function chains `stop()` and `unloadAsync()` with proper error swallowing. The `stashAndPlayBGM`/`restoreBGM` pattern correctly handles the case where no BGM was playing when stash was called.

#### STR-5: React Query Configuration Is Well-Tuned

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/query-client.ts`

- `staleTime: 30_000` prevents redundant refetches within 30 seconds
- `gcTime: 5 * 60_000` keeps cache warm for 5 minutes after last use
- `retry` uses `shouldRetry` that skips retry on 401/403/404 (correct — don't retry auth failures)
- `refetchOnWindowFocus` disabled on web (correct for development)

#### STR-6: Auth Token Refresh Deduplication

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/auth.ts`

The refresh flow uses a module-level `_refreshPromise` to deduplicate concurrent refresh attempts. If three requests hit 401 simultaneously, only one refresh call is made, and all three await the same promise. This prevents token race conditions.

#### STR-7: Deterministic Pseudo-Random for Visual Effects

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/ui/AmbientParticles.tsx`

Particle positions use a seeded pseudo-random generator, not `Math.random()`. This means particle layouts are deterministic across renders, preventing visual "jumps" when the component re-renders. Smart pattern for visual-only randomness.

#### STR-8: VideoBackground Web Cleanup Prevents Chrome GPU Leaks

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/ui/VideoBackground.tsx`

The web implementation explicitly calls `pause()`, sets `src = ''`, `removeAttribute('src')`, and `load()` on unmount. This forces Chrome to release the GPU video decoder, preventing the known Chrome memory leak with `<video>` elements.

## Scalability Analysis

### Current Capacity Estimate

The mobile app can handle:
- **Inventory:** ~500 characters before the FlashList grid shows noticeable scroll jank (due to stats_json re-parsing during sort). With the recommended statsMap fix, this rises to ~2,000+.
- **SFX Cache:** ~30 unique sounds before Android AudioTrack exhaustion risk. With LRU eviction, unlimited.
- **Concurrent Animations:** 94 shared values in PullAnimation is the peak. Reanimated handles this on modern devices but will struggle on low-end Android (2GB RAM, Snapdragon 400-series).
- **Combat Log:** Unbounded. Will cause FlatList performance issues past ~500 entries.

### Growth Bottlenecks (what breaks first)

1. **SFX cache (CRIT-1)** — breaks first, on long sessions (~30+ minutes of varied gameplay)
2. **Inventory sort (HIGH-4)** — breaks next, when collection grows past ~300 characters
3. **Combat log (MED-4)** — breaks on very long battles with weak teams
4. **Background polling (CRIT-2)** — visible as battery drain, reported by users

### Recommended Scale-Up Path

1. Fix CRIT-1 and CRIT-2 immediately (1-2 hours total work)
2. Fix HIGH-4 with statsMap pattern (30 minutes)
3. Add combat log cap (15 minutes)
4. Evaluate particle count reduction after testing on low-end devices

## Tech Debt Inventory

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| SFX cache never unloaded | H | S | Audio stops working on long sessions |
| refetchInterval fires in background | H | S | Battery drain, unnecessary network |
| PullAnimationScreen BGM no cleanup | H | S | Wrong music plays after edge-case unmount |
| Zustand stores not reset on logout | H | M | Stale data leakage between accounts |
| CountdownTimer onExpire dep array | H | S | Timer flickers on re-render |
| stats_json re-parsed in sort | M | S | Inventory grid jank at scale |
| 94 shared values in PullAnimation | M | M | Low-end device performance |
| No AbortController in apiClient | M | M | Wasted network on fast navigation |
| Module-level chapter cache | L | S | Will break when campaign goes server-side |
| Combat log unbounded | L | S | FlatList jank on very long battles |
| playBGM crossfade race potential | L | M | Very rare audio leak |

## Action Items

### For Implementer Agent

1. **[CRIT-1]** Add `clearSFXCache()` to `audio-manager.ts` that calls `unloadAsync()` on all entries and clears the Map. Call from logout and optionally add LRU cap.
2. **[CRIT-2]** Add `refetchIntervalInBackground: false` to `useBanners.ts` line 31 and `useInfection.ts` line 49.
3. **[HIGH-1]** Add `useEffect` cleanup for BGM in `PullAnimationScreen.tsx`. Move `stashAndPlayBGM` into effect, `restoreBGM` into cleanup return.
4. **[HIGH-2]** Add `reset()` methods to bannerStore, battleStore, inventoryStore, shopStore. Call all store resets + `infectionStore.clear()` in logout handler.
5. **[HIGH-3]** Refactor CountdownTimer to use `useRef` for `onExpire` callback, remove from dependency array.
6. **[HIGH-4]** Extract stats_json parsing into a separate `useMemo` keyed on `characters` alone, use Map lookup in sort.
7. **[MED-4]** Add FIFO cap (200 entries) to `combatLog` in battle store's `processTurn`.

### For QA Agent

1. Test logout/re-login flow — verify all stores are clean after second login.
2. Test PullAnimation skip during BGM crossfade — verify correct music resumes.
3. Test inventory grid performance with 200+ characters and "sort by power."
4. Test CountdownTimer with parent that re-renders frequently — verify no timer flicker.
5. Monitor battery usage with app backgrounded for 5+ minutes while authenticated.

### For Human Decision

1. **Particle count reduction:** Is the visual quality of 36 burst particles noticeably better than 12? Worth testing on a low-end Android device to find the sweet spot.
2. **AbortController adoption:** Is it worth the effort now, or defer until network performance issues are reported? The fix touches every hook and the client.
3. **Audio LRU cap vs full clear on logout:** LRU is more sophisticated but adds complexity. Full clear on logout is simpler and may be sufficient if sessions are <30 minutes.
