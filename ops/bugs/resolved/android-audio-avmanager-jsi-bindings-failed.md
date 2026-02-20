# Bug: expo-av AVManager Cannot Install JSI Bindings on Bridgeless React Native

## Severity — **Medium** — expo-av JSI bindings fail to install silently; fallback may not trigger, leaving SFX inoperable on bridgeless builds

## Symptom
During app initialization on the bridgeless React Native architecture, the following error is logged:

```
E AVManager: Cannot install JSI bindings for AV module because JS context is not available
W BridgelessReactContext: [WARNING] Bridgeless doesn't support CatalystInstance.
                          Accessing an API that's not part of the new architecture is not encouraged usage.
```

Timestamp: `02-15 15:30:51.759  4742  4848 E AVManager: Cannot install JSI bindings for AV module because JS context is not available`

Additionally, a deprecation warning fires immediately after the JS bundle loads:
```
W ReactNativeJS: [expo-av]: Expo AV has been deprecated and will be removed in SDK 54.
                 Use the `expo-audio` and `expo-video` packages to replace the required functionality.
```
Timestamp: `02-15 15:30:52.571  4742  4848 W ReactNativeJS: [expo-av]: Expo AV has been deprecated...`

## Occurrences
Once per app cold-start — every session. Confirmed across all sessions in the 2026-02-15 logs.

## Root Cause
The app is using the new Bridgeless React Native architecture (confirmed by `unknown:BridgelessReact` log tags throughout), but `expo-av` requires the legacy CatalystInstance/JSI bridge to install its native bindings. On bridgeless architecture, the JS context is not available at the moment `AVManager` tries to install its JSI bindings.

`audio-manager.ts` imports from both `expo-av` (for legacy fallback) and `expo-audio` (new engine). The `USE_NEW_BGM_ENGINE = true` flag in `audio-manager.ts` means the new engine is enabled, but `expo-av` is still imported at the top of the file. Even when expo-av's code paths are not executed, the import triggers the native module initialization, which fails silently on bridgeless.

This is also consistent with the SDK deprecation timeline — `expo-av` is deprecated and will be removed in SDK 54. The app is already past the intended migration deadline.

## Category — **frontend**

## Fix
1. Complete the migration from `expo-av` to `expo-audio` + `expo-video` in `audio-manager.ts`. Remove the `expo-av` import entirely once all SFX paths use `sfx-engine.ts` (react-native-audio-api).
2. Remove the `sfxCache` Map and all `Audio.Sound.createAsync` calls from `audio-manager.ts` (they are the legacy fallback).
3. Keep `USE_NEW_BGM_ENGINE = true` and `USE_NEW_SFX_ENGINE = true` (both currently true) and delete the dead code branches.
4. Run `npx expo install expo-video` and add it to `plugins` in `app.config.ts` (tracked separately in `android-video-expo-video-plugin-missing-pip-error.md`).

Size: **Medium** — cleanup of legacy audio code paths

## Relevant Files
- Audio manager: `zombie/apps/mobile/src/utils/audio-manager.ts` (lines 15–16 expo-av import)
- App config: `zombie/apps/mobile/app.config.ts`
- Error log: `zombie/apps/mobile/android-logs/logcat_2026-02-15_15-53-03.txt` (line ~135)
- Related: `ops/bugs/android-video-expo-video-plugin-missing-pip-error.md`
- Related: `ops/bugs/android-audio-exoplayer-404-missing-r2-assets.md`

## Discovered By
Agent 12 (Android Log Monitor) — 2026-02-18

## Resolution
- **Fixed by:** Bug Fixer Agent — 2026-02-18
- **Changes made:**
  - `zombie/apps/mobile/src/utils/audio-manager.ts` — Removed `import { Audio, AVPlaybackStatus } from 'expo-av'` and all code paths that depended on it. Specifically removed: `sfxCache` Map, `clearLegacySFXCache()`, `fadeOutLegacy()`, `preloadSFX_Legacy()`, `sfxLoadingPromises`/`sfxLastPlayed`/`SFX_COOLDOWN_MS` legacy tracking state, and all `else` branches behind `USE_NEW_BGM_ENGINE`/`USE_NEW_SFX_ENGINE` feature flags. Removed both feature flag constants since the new engine (expo-audio for BGM/voice, react-native-audio-api for SFX) is now the only path. Simplified type unions from `AudioPlayer | Audio.Sound | null` to `AudioPlayer | null`. Renamed `setAudioModeAsync as setNewAudioModeAsync` back to `setAudioModeAsync` (no naming conflict with expo-av removed). The `isAudioPlayer()` type guard was removed as it was only needed to distinguish AudioPlayer from Audio.Sound.
  - `zombie/apps/mobile/src/utils/sounds.ts:5` — Updated JSDoc comment from "expo-av plumbing" to "expo-audio + react-native-audio-api plumbing".
- **Not done (tracked separately):** `expo-video` plugin installation (item 4 in the ticket's Fix section) is tracked in `ops/bugs/android-video-expo-video-plugin-missing-pip-error.md`.
- **Verification:** `pnpm typecheck` pass (all 3 packages clean), `pnpm test` pass (1,090 tests: 920 engine + 1 worker + 169 mobile), manual code trace confirms no remaining expo-av references in the codebase.
