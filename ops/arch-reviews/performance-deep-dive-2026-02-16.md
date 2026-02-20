# Performance Deep-Dive Review

> Date: 2026-02-16
> Reviewer: Architect Agent
> Scope: Runtime performance -- timers, memory, re-renders, animation, computation, bundle
> Directories scanned: `zombie/apps/mobile/src/`, `zombie/packages/engine/src/`, `zombie/worker/src/`

## Executive Summary

The mobile app has solid architectural bones for performance: batched WebView bridge messages, video decoder pooling, progressive card mounting, FPS-throttled PixiJS arena, and quality presets that scale GPU load. However, there are several concrete issues that will cause real user-facing lag, battery drain, or memory growth on mobile devices. The most critical are: (1) `tickRealtimeBattle` running at uncapped rAF frequency and performing deep object copies + Zustand `set()` every frame (~60 times per second), (2) unbounded `turnLog` array growth during the infinite arena loop, and (3) `DailyDeal`'s 1-second `setInterval` continuing to tick and re-render when the component is off-screen. The DungeonBattleScreen and RescueBattleScreen send individual `triggerMotion`/`showDamageNumber`/`updateHp` calls per event instead of using the batched bridge pattern that ArenaScreen already implements.

---

## Findings

### Critical Issues (must fix before launch)

#### C1. `tickRealtimeBattle` deep-copies all units + Zustand `set()` every rAF frame

**Severity:** Critical
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/battle.ts` lines 492-621
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/campaign/ArenaScreen.tsx` lines 318-334

Every `requestAnimationFrame` tick (~16ms) calls `tickRealtimeBattle(elapsed)`. When there are events to process, this function:

1. Deep-copies ALL ally units (spread + map skills + spread statusEffects) -- lines 515-524
2. Deep-copies ALL enemy units (same) -- lines 520-524
3. Builds a `Map<string, BattleUnit>` from both arrays -- lines 529-531
4. Calls `set()` on the Zustand store, triggering all subscribers to re-render -- line 613-620

With 4 allies + 4 enemies, each having ~3 skills and potentially several status effects, this creates ~50+ object allocations per frame. At 60fps that is ~3000 allocations/second, every second, for the entire duration of an arena fight. The `set()` call also triggers React re-renders in every connected component.

Even the "fast path" (lines 502-511) still calls `set({ timeElapsedMs: elapsedMs, battlePhase: newPhase })` every frame when `elapsedMs` changes, which it does every frame since `elapsed = (Date.now() - startTimeRef.current) * speedRef.current` always produces a new value.

**Impact:** Sustained GC pressure + UI jank during battles. On mid-range Android phones, this will cause dropped frames and battery drain.

**Recommended Fix:**
- Throttle `tickRealtimeBattle` to 10-15 calls/second instead of 60. The rAF loop should still run at 60fps for smooth animation, but the store update should be debounced (e.g., only call `tickRealtimeBattle` every 66ms or 100ms). The visual events fed to the WebView via `sendBatch` can still be driven by the full rAF rate using `useBattleStore.getState()` reads.
- Avoid the deep copy when no events need processing. The fast path should skip `set()` entirely when nothing changed (not even `timeElapsedMs`).
- Consider mutating units in place and using `set()` with shallow references, since the units are already copies created at battle start.

---

#### C2. Unbounded `turnLog` array growth in infinite arena mode

**Severity:** Critical
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/battle.ts` line 618

```ts
turnLog: newLog.length > 0 ? state.turnLog.concat(newLog) : state.turnLog,
```

In arena mode, `startArena()` is called after every encounter (lines 736, 748, 770, 778, 799). However, `startArena()` only resets `turnLog` to `[]` at line 688 when it calls `set(...)`. The issue is that between encounters, `tickRealtimeBattle` concatenates log entries onto the existing `turnLog`. Each encounter generates 20-100+ events. After 50 encounters (a typical arena session), this array could have 1000-5000 entries, and it is never truncated.

Moreover, `state.turnLog.concat(newLog)` creates a brand new array every tick that has events, copying all existing entries. This is O(n) where n is the cumulative log size.

**Impact:** Linear memory growth over time during arena sessions. On a 30-minute idle farming session at 3x speed, the array could grow to 10,000+ entries. The concat operation becomes increasingly expensive.

**Recommended Fix:**
- Cap `turnLog` to the last N entries (e.g., 200) using a ring buffer or slice.
- Or, since `turnLog` does not appear to be rendered in the arena UI (it is a combat log), stop appending to it in arena mode entirely.

---

### High-Priority Improvements (fix soon)

#### H1. DungeonBattleScreen and RescueBattleScreen use unbatched bridge calls

**Severity:** High
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/shop/DungeonBattleScreen.tsx` lines 185-214
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/infection/RescueBattleScreen.tsx` lines 290-320
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/tutorial/TutorialBattleScreen.tsx` lines 287-317

ArenaScreen (lines 339-385) was upgraded to batch all bridge messages into a single `sendBatch()` call per rAF tick. However, DungeonBattleScreen, RescueBattleScreen, and TutorialBattleScreen still use the old pattern of individual calls:

```ts
stageRef.current.triggerMotion(event.actorId, motions.actor)
// ...
stageRef.current.showDamageNumber(event.targetId, event.value, ...)
// ...
stageRef.current.updateHp(unit.id, unit.currentHp, unit.maxHp)
```

Each of these calls `injectJavaScript()` on the WebView, which is an async bridge crossing. During a fight tick with 4 events and 8 unit HP updates, this is 12+ separate bridge calls per frame vs 1 batched call.

**Impact:** Measurably higher CPU usage and latency during dungeon/rescue/tutorial battles compared to arena battles.

**Recommended Fix:** Port the batched pattern from ArenaScreen (lines 339-385) to all three battle screens. This is a straightforward copy-paste refactor -- or better, extract a shared hook like `useBattleEventDispatcher(stageRef, phase)`.

---

#### H2. `getTeamPower()` called inside render without memoization

**Severity:** High
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/campaign/ArenaScreen.tsx` line 630

```tsx
teamPower={getTeamPower()}
```

`getTeamPower()` is a Zustand store method that calls `get()` internally and iterates over the team array. It is called directly in the ArenaScreen render body (not in a `useMemo`). Since ArenaScreen re-renders on every `battlePhase`/`timeElapsedMs`/`allyUnits`/`enemyUnits` change (which happens every rAF tick during battles due to C1), this recalculates team power ~60 times per second during fights.

The same pattern appears in:
- `TeamFormationScreen.tsx` line 82
- `StageDetailScreen.tsx` line 46
- `FormationPreview.tsx` line 45

**Impact:** Unnecessary computation during render. Minor individually but compounds with C1 since ArenaScreen renders so frequently during battles.

**Recommended Fix:** Memoize via `useMemo(() => getTeamPower(), [team])` or precompute when team changes.

---

#### H3. ArenaHUD BossBar uses `useNativeDriver: false` for glow animation

**Severity:** High
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/campaign/ArenaHUD.tsx` lines 139-153

```ts
Animated.timing(glowAnim, { toValue: 1, duration: 800, useNativeDriver: false }),
Animated.timing(glowAnim, { toValue: 0, duration: 800, useNativeDriver: false }),
```

The boss bar glow animation uses `useNativeDriver: false` because it animates `opacity` on a view -- which CAN use the native driver. This forces the animation to run on the JS thread, which is already heavily loaded during arena battles (rAF loop, store updates, bridge messages).

Additionally, this uses React Native's legacy `Animated` API (from `react-native`) while the rest of the codebase uses `react-native-reanimated`. Mixing both animation systems increases bundle size and creates inconsistency.

**Impact:** JS-thread-bound animation competing with battle tick logic for CPU time. Causes jank specifically when the boss bar is pulsing during combat.

**Recommended Fix:** Switch to `useNativeDriver: true` (opacity is supported), or migrate to `react-native-reanimated` which runs on the UI thread by default.

---

#### H4. `DailyDeal` 1-second interval runs even when off-screen

**Severity:** High
**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/shop/DailyDeal.tsx` lines 43-48

```ts
useEffect(() => {
  const timer = setInterval(() => {
    setRemaining(Math.max(0, expiresAtMs - Date.now()))
  }, 1000)
  return () => clearInterval(timer)
}, [expiresAtMs])
```

This `setInterval` ticks every second and calls `setRemaining()`, triggering a re-render. When the user navigates away from the Shop tab, this component stays mounted (React Navigation keeps tab screens alive) and continues ticking in the background. The `DailyDeal` does not check `remaining <= 0` to stop the interval when expired.

The same pattern exists in `EventsScreen.tsx` (line 38) with a 60-second interval. Less impactful but still wasteful.

**Impact:** 1 unnecessary re-render per second on a background tab. On lower-end devices this adds up, especially if the user is in the arena (which already has heavy render load).

**Recommended Fix:**
- Use `useFocusEffect` to only run the interval when the Shop screen is focused.
- Clear the interval when `remaining <= 0`.
- Consider using the `CountdownTimer` component which already handles the speed switching correctly.

---

### Medium-Priority Improvements

#### M1. `Math.random()` used in two client-side render paths

**Severity:** Medium
**File:** `CharacterDetailScreen.tsx` line 131
**File:** `CharacterCard.tsx` line 147

```ts
const lineIndex = Math.random() < 0.5 ? 1 : 2
```

Used to randomly select a voice line. `Math.random()` in a render or useEffect causes non-deterministic behavior that breaks React Strict Mode double-invocation and makes debugging harder. Also means voice line selection changes on every re-render.

**Recommended Fix:** Use a deterministic selection based on character ID (e.g., `character.id.charCodeAt(0) % 2 + 1`) or compute once and store in a ref.

---

#### M2. ArenaScreen `useShallow` selector extracts 30+ fields including functions

**Severity:** Medium
**File:** `ArenaScreen.tsx` lines 50-94

The `useShallow` selector extracts ~30 fields from the battle store, including both data fields and function references. While `useShallow` performs shallow equality checks, extracting this many fields means the comparison function runs 30 shallow equality checks on every store update. More importantly, the function references (`setBattleSpeed`, `tickRealtimeBattle`, etc.) are stable (defined once in `create()`), so they never change -- they should not be in the selector at all.

**Recommended Fix:** Extract functions via `useBattleStore((s) => s.setBattleSpeed)` without `useShallow` (they are referentially stable), or use `useBattleStore.getState()` for functions used only in callbacks/effects.

---

#### M3. `handleEnemiesInRange` stale closure in DungeonBattleScreen and RescueBattleScreen

**Severity:** Medium
**File:** `DungeonBattleScreen.tsx` lines 160-164
**File:** `RescueBattleScreen.tsx` lines 265-269

```ts
const handleEnemiesInRange = useCallback(() => {
  if (phase !== 'engaging') return  // <-- stale closure on `phase`
  stageRef.current?.setState('fighting')
  setPhase('fighting')
}, [phase])
```

Unlike ArenaScreen which uses a ref (`arenaPhaseRef`) to avoid stale closures, these screens capture `phase` in the callback closure. If `phase` has already changed by the time the WebView message arrives, the guard will fail silently and the battle will get stuck.

**Recommended Fix:** Use the ref-based pattern from ArenaScreen.

---

#### M4. EventsScreen 60-second interval runs off-screen

**Severity:** Medium
**File:** `EventsScreen.tsx` line 38

Same pattern as DailyDeal (H4) but with 60s interval. Should wrap in `useFocusEffect`.

---

#### M5. TypewriterText 20ms setInterval causes 50 re-renders/sec

**Severity:** Medium
**File:** `TutorialOverlay.tsx` lines 67-79

Fires 50 times per second, calling `setDisplayedText()` each time. For a 100-character line, that's 100 re-renders over 2 seconds.

**Recommended Fix:** Increase interval to 33-40ms (still looks smooth) or use `requestAnimationFrame` to batch with React's rendering cycle.

---

### Low-Priority

#### L1. PullResultsScreen background video wastes hardware decoder slot

**Severity:** Low
**File:** `PullResultsScreen.tsx` lines 343-346

Plays a looping video at 15% opacity as decoration. Consumes 1 of 3-4 available hardware decoder slots. Consider replacing with static image or animated WebP.

#### L2. `console.log` in video-pool.ts runs in production

**Severity:** Low
**File:** `video-pool.ts` lines 14, 22

Should be guarded behind `__DEV__`.

---

## Strengths (what is done well)

1. **Batched WebView bridge messages in ArenaScreen** (`sendBatch()` pattern) -- should be extended to other battle screens
2. **Video decoder pool** (`video-pool.ts`) -- prevents decoder exhaustion crashes
3. **Progressive card mounting in PullResultsScreen** -- staggered reveal prevents decoder contention
4. **Quality presets** (low/medium/high) -- controls particle count, FPS cap, antialias, resolution
5. **FPS throttling in side-scroller-template.ts** -- caps frame rate during fight states
6. **SFX engine with Web Audio API** -- textbook low-latency game audio with 120ms cooldown
7. **Screen focus pausing** -- all battle screens use `useFocusEffect` to pause when unfocused
8. **CountdownTimer adaptive interval** -- switches from 60s to 1s only near expiry
9. **`React.memo` on PullRevealCard** -- most expensive card correctly memoized
10. **tickRealtimeBattle fast path** -- skips deep copies when no events (just needs to skip `set()` too)

---

## Tech Debt Summary

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| C1. tickRealtimeBattle uncapped rAF + deep copy | Critical | M | Sustained jank during all battles |
| C2. Unbounded turnLog growth in arena | Critical | S | Memory leak during extended play |
| H1. Unbatched bridge calls in 3 battle screens | High | S | Higher CPU in dungeon/rescue/tutorial |
| H2. getTeamPower() in render without memoization | High | S | Wasted computation 60x/sec |
| H3. BossBar useNativeDriver:false | High | S | JS-thread animation during battles |
| H4. DailyDeal interval runs off-screen | High | S | Background re-renders |
| M1. Math.random in voice line selection | Medium | S | Non-deterministic, convention violation |
| M2. 30-field useShallow selector | Medium | M | Excessive shallow comparison |
| M3. Stale closure in handleEnemiesInRange | Medium | S | Potential stuck battles |
| M5. TypewriterText 20ms setInterval | Medium | S | 50 re-renders/sec during tutorial |

---

## Action Items

### For Implementer Agent

1. **[Critical] Throttle `tickRealtimeBattle`** to ~15 calls/second. Keep rAF at 60fps for smooth WebView communication but debounce the store update.
2. **[Critical] Cap or clear `turnLog` in arena mode.** Either stop appending during arena encounters or cap at 200 entries.
3. **[High] Port batched bridge pattern** from ArenaScreen to DungeonBattleScreen, RescueBattleScreen, and TutorialBattleScreen. Extract shared helper.
4. **[High] Fix BossBar animation** to use `useNativeDriver: true` or migrate to `react-native-reanimated`.
5. **[High] Fix DailyDeal interval** to pause when off-screen and stop when expired.
6. **[Medium] Fix stale closure** in `handleEnemiesInRange` using ref pattern from ArenaScreen.
7. **[Medium] Memoize `getTeamPower()`** calls in render.

### For Human Decision

1. Should the `turnLog` be displayed anywhere in the arena UI? If not, skip appending entirely in arena mode.
2. Is the background cinematic video on PullResultsScreen worth a hardware decoder slot?
