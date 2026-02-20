# Fix Plan: iOS Runtime SIGSEGV -- Reanimated Worklet Crash on x86_64 Simulator

## Source Bug Ticket
- `ops/bugs/ios-runtime-sigsegv-reanimated-worklet-crash.md`

## Status: completed

## Severity: Critical

---

## Root Cause Analysis

### The Crash Mechanism

The app crashes ~20 seconds after launch with `EXC_BAD_ACCESS (SIGSEGV)` at address `0x0000000000000000`. This is a **two-layer failure**:

**Layer 1 (JS Error):** A JavaScript error occurs inside a Reanimated worklet executing on the UI thread. The error is most likely triggered by the `useAnimatedProps` text pattern in CurrencyDisplay, a stale animation callback from an unmounted screen, or a RevenueCat SDK exception propagating during a re-render.

**Layer 2 (Native Crash):** When Hermes tries to propagate this JS error via C++ exception handling (`__cxa_throw` -> `_Unwind_RaiseException`), the unwinding mechanism segfaults. This is **specific to x86_64 architecture** on Intel Macs. The same C++ exception unwinding works correctly on ARM64.

### Why ~20 Seconds After Launch

The app has DEV_AUTO_LOGIN. The timeline:
1. **0s:** App mounts, LoginScreen with CinematicIntro (12 AmbientParticles + worklets)
2. **~2.4s:** CinematicIntro completes, login form appears (title glow pulse + shimmer + LightningFlash)
3. **~3s:** Auto-login fires, auth state changes
4. **~5s:** RootNavigator switches AuthStack -> MainTabs, LoginScreen unmounts
5. **~5-7s:** HomeScreen mounts (QuickLink pulses + DailyRitualCard + AmbientParticles + **CurrencyDisplay animated props**)
6. **~5-7s:** RevenueCat init completes (or errors with placeholder key)
7. **~15-20s:** **CRASH** -- a delayed worklet fires on the UI thread, encounters an error, and the C++ exception unwinding segfaults on x86_64

### Contributing Factors (Ranked by Likelihood)

#### Factor 1: CurrencyDisplay `useAnimatedProps` Text Pattern (HIGH)

**File:** `zombie/apps/mobile/src/components/ui/CurrencyDisplay.tsx` lines 112-118

```typescript
const animatedProps = useAnimatedProps(() => {
  return {
    text: displayText.value,
    defaultValue: displayText.value,
  } as any
})
```

This uses `useAnimatedProps` to set the `text` property on an `Animated.createAnimatedComponent(Text)`. This pattern is **known to be problematic** with Fabric/New Architecture. The `text` prop is not a standard native animatable prop -- it requires traversal through the component tree. The `as any` cast hides type safety issues. When the `amount` prop changes (user data loads from API), the animated transition fires a worklet at exactly the right timing window.

**This is the most likely single trigger.** CurrencyDisplay is the ONLY component in the codebase using `useAnimatedProps` (confirmed by grep -- only 2 hits, both in this file).

#### Factor 2: Animation Cleanup Race During Screen Transition (MEDIUM)

When LoginScreen unmounts:
- CinematicIntro has 7 shared values with active animations but only clears timeouts in cleanup -- it does NOT call `cancelAnimation()` on any of them
  - **File:** `zombie/apps/mobile/src/components/ui/CinematicIntro.tsx` lines 142-145
- AmbientParticles has 12 instances x 3 animations each (36 active animations) -- cleanup IS correct (lines 177-181)
- LoginScreen title glow + shimmer -- cleanup IS correct

The CinematicIntro cleanup gap is the second most likely trigger.

#### Factor 3: RevenueCat Unhandled Promise Rejections (LOW-MEDIUM)

**File:** `zombie/apps/mobile/App.tsx` lines 46-49 and 75-79

```typescript
initRevenueCat().then(() => setRcReady(true))  // No .catch()
identifyUser(userId)  // No .catch()
```

Neither call has error handling. If RevenueCat throws, the unhandled rejection can trigger state updates during animated component rendering.

#### Factor 4: Reanimated 4.1.6 + Worklets 0.5.1 on x86_64 (MEDIUM -- upstream)

4.1.6 is the **latest** 4.1.x release. Expo SDK 54 locks us to 4.1.x. No newer patches exist. The C++ exception unwinding bug is upstream in react-native-worklets or Hermes.

### Real Root Cause Summary

**A JS-level bug (CurrencyDisplay's useAnimatedProps text pattern) is being escalated to a fatal native crash by a Hermes/Worklets x86_64 exception handling bug.** On ARM64, the same JS error would be caught and logged. On x86_64 Intel, it segfaults.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/components/ui/CurrencyDisplay.tsx` | currency-deduct, currency-earn, user-profile, shop-purchase | Remove `useAnimatedProps`, use plain Text | Medium |
| `apps/mobile/App.tsx` | nav-auth-flow, nav-main-tabs | Add `.catch()` to RevenueCat calls | Low |
| `apps/mobile/src/components/ui/CinematicIntro.tsx` | auth-login | Add `cancelAnimation()` calls in cleanup | Low |
| `apps/mobile/ios/Podfile.properties.json` | N/A (build config) | Escape hatch: disable New Arch | Medium |

---

## Solution Design

**Defense-in-depth** -- 3 layers:

1. **Eliminate the most likely JS-level trigger** -- Remove the `useAnimatedProps` text pattern from CurrencyDisplay
2. **Add defensive guards** -- Harden RevenueCat error handling + CinematicIntro animation cleanup
3. **Escape hatch** -- Disable New Architecture if crash persists

### Alternatives Considered
- **Upgrade to Reanimated 4.2.x** -- Rejected. Expo SDK 54 locks to 4.1.x.
- **Disable New Architecture first** -- Deferred to escape hatch. May introduce other regressions.
- **Only test on ARM64 device** -- Avoidance, not a fix. x86_64 simulator is the primary dev environment.
- **Downgrade to Reanimated 3.x** -- Rejected. Would require disabling New Architecture AND may break worklets plugin chain.

---

## Implementation Steps

### Step 1: Replace CurrencyDisplay's useAnimatedProps Text Pattern

**File:** `zombie/apps/mobile/src/components/ui/CurrencyDisplay.tsx`

**What:** Remove all Reanimated imports and the animated text pattern. Use a plain `Text` component with `formatAmount(amount)`.

**Remove these imports (lines 14-24):**
```typescript
import Animated, {
  useSharedValue,
  useAnimatedProps,
  withTiming,
  useDerivedValue,
} from 'react-native-reanimated'
```

**Remove (line 91):**
```typescript
const AnimatedText = Animated.createAnimatedComponent(Text)
```

**Replace component body** to use plain `Text` with `formatAmount(amount)` instead of animated text props. The animated count-up effect is sacrificed but the crash trigger is eliminated.

### Step 2: Harden RevenueCat Initialization

**File:** `zombie/apps/mobile/App.tsx`

**Change lines 46-49** to add `.catch()`:
```typescript
initRevenueCat()
  .then(() => setRcReady(true))
  .catch((err) => {
    console.warn('[App] RevenueCat init failed:', err)
    setRcReady(true)
  })
```

### Step 3: Harden RevenueCat identifyUser

**File:** `zombie/apps/mobile/App.tsx`

**Change lines 75-79** to add `.catch()`:
```typescript
identifyUser(userId).catch((err) => {
  console.warn('[App] RevenueCat identify failed:', err)
})
```

### Step 4: Fix CinematicIntro Animation Cleanup

**File:** `zombie/apps/mobile/src/components/ui/CinematicIntro.tsx`

**Change the cleanup return (lines 142-147)** to cancel all 7 shared value animations:
```typescript
return () => {
  clearTimeout(hapticTimer)
  clearTimeout(completeTimer)
  cancelAnimation(overlayOpacity)
  cancelAnimation(titleScale)
  cancelAnimation(titleOpacity)
  cancelAnimation(shakeX)
  cancelAnimation(shakeY)
  cancelAnimation(burstProgress)
  cancelAnimation(fadeOut)
}
```

Note: `cancelAnimation` is already imported at line 24 of this file.

### Step 5: (Verified Safe) AmbientParticles -- No Changes Needed

After review, `AmbientParticles.tsx` already has correct cleanup at lines 177-181.

### Step 6: (Escape Hatch) Disable New Architecture If Crash Persists

**File:** `zombie/apps/mobile/ios/Podfile.properties.json`

Change `"newArchEnabled": "true"` to `"newArchEnabled": "false"`.

Then clean rebuild:
```bash
cd zombie/apps/mobile
rm -rf ios/Pods ios/Podfile.lock ios/build
cd ios && pod install
```

**Risk:** Layout entering/exiting animations (`FadeInDown`, etc.) may not function. Test all screens.

---

## Verification Checklist

- [ ] App launches on x86_64 iOS Simulator without crash for > 60 seconds
- [ ] LoginScreen cinematic intro plays correctly
- [ ] Dev auto-login succeeds and navigates to HomeScreen
- [ ] HomeScreen displays correct currency values
- [ ] CurrencyDisplay pill renders with gradient + icon for both free and premium
- [ ] Tab navigation does not crash
- [ ] AmbientParticles animate smoothly
- [ ] No unhandled RevenueCat errors in console
- [ ] `pnpm typecheck` passes
- [ ] `pnpm test` passes

## Rollback Plan

Each step is independently revertable:
- **Step 1:** Restore CurrencyDisplay.tsx (re-add useAnimatedProps)
- **Steps 2-3:** Remove `.catch()` blocks from App.tsx
- **Step 4:** Remove `cancelAnimation()` calls from CinematicIntro cleanup
- **Step 6:** Change `newArchEnabled` back to `"true"` + clean rebuild

## Execution Order

1. Steps 1-4 together as a single commit
2. Test the app
3. Only if crash persists: Step 6

## Follow-up Items

1. Test on ARM64 physical device to confirm no ARM64-specific issues
2. Monitor for Reanimated 4.1.7+ patches
3. File upstream issue with crash stack to react-native-reanimated
4. Re-add currency count-up animation after Expo SDK 55+ / Reanimated 4.2+
5. Address Ruby 2.6 EOL (`ops/bugs/ios-ruby-2-6-eol-cocoapods-risk.md`)
