# Bug: iOS Runtime SIGSEGV — Reanimated Worklet Crash on x86_64 Simulator

## Severity — **Critical** — App crashes ~20 seconds after launch, every time

## Symptom
App compiles, installs, launches, renders initial screens, then crashes to home screen ~20 seconds after launch. Crash report shows `EXC_BAD_ACCESS (SIGSEGV)` at address `0x0000000000000000` on the main thread.

Crash stack:
```
_Unwind_RaiseException
__cxa_throw
HermesRuntimeImpl::throwPendingError()
HermesRuntimeImpl::call(...)
worklets::WorkletsReentrancyCheck → call()
worklets::AroundLock → call()
worklets::runOnRuntimeGuarded()
worklets::WorkletRuntime::runGuarded()
worklets::scheduleOnUI()
worklets::UIScheduler::triggerUI()
IOSUIScheduler::scheduleOnUI()
```

## Root Cause
A JS error occurs inside a react-native-reanimated worklet running on the UI thread. When Hermes tries to propagate the error via C++ exception handling (`__cxa_throw` → `_Unwind_RaiseException`), the unwinding mechanism segfaults on x86_64 architecture. This is a known class of issue with Reanimated + Hermes on Intel simulators.

The crash timing correlates with RevenueCat SDK "Invalid API Key" errors (placeholder key in `.env`), but patching the key detection did not fully resolve the crash — suggesting additional JS errors in worklet-context code paths.

### Contributing factors
- **react-native-reanimated 4.1.6** — worklet exception handling buggy on x86_64
- **react-native-worklets 0.5.1** — same runtime
- **Hermes 0.81.5** — C++ exception unwinding fails on x86_64 simulator
- **New Architecture (Fabric) enabled** — may exacerbate worklet issues
- **Placeholder RevenueCat key** in `.env` triggers SDK errors during startup
- **x86_64 Intel Mac** — ARM (physical device) may not have this issue

## Category — **full-stack** (native runtime + JS app code)

## Fix — Multiple approaches, try in order:

### 1. Quick wins (Small)
- Set a real RevenueCat key in `.env`, or make `initRevenueCat()` skip placeholder keys (partially done in `src/lib/revenuecat.ts`)
- Add try/catch wrappers around all Reanimated worklet callbacks in startup-path screens

### 2. Version updates (Medium)
- Update `react-native-reanimated` to latest 4.x patch
- Update `react-native-worklets` to latest compatible version
- Check Reanimated GitHub issues for x86_64 SIGSEGV fixes

### 3. Architecture changes (Medium)
- Disable New Architecture: set `"newArchEnabled": "false"` in `ios/Podfile.properties.json`, then clean + pod install + rebuild
- Test if crash reproduces without Fabric

### 4. Device testing (Small)
- Test on a physical iOS device (ARM64) — the `_Unwind_RaiseException` segfault is likely x86_64-specific
- If it works on device, the simulator crash can be deprioritized

**Size estimate:** Medium (requires investigation of which worklet throws, possible version bumps)

## Relevant Files
- `zombie/apps/mobile/src/lib/revenuecat.ts:22-25` — placeholder key detection (partially fixed)
- `zombie/apps/mobile/.env` — `REVENUECAT_PUBLIC_KEY=your_revenuecat_public_key_here`
- `zombie/apps/mobile/ios/Podfile.properties.json` — `newArchEnabled: "true"`
- `zombie/apps/mobile/package.json` — reanimated 4.1.6, worklets 0.5.1
- All screens using Reanimated `useAnimatedStyle` / `useSharedValue` / `withTiming` etc.
- Crash reports: `~/Library/Logs/DiagnosticReports/DaGoat-2026-02-14-*.ips`

## Discovered By — Claude Opus agent, 2026-02-14
