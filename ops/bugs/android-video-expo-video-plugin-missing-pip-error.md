# Bug: expo-video Plugin Missing from app.config.ts Causing Activity PiP Error

## Severity — **High** — expo-video component silently misconfigured on Android, causing video playback failures in pull animation screen

## Symptom
Every time the app navigates to a screen that renders an `expo-video` component (including `PullRevealCard` with animated MP4 portrait), Android logcat outputs:

```
E ExpoVideo: Current activity does not support picture-in-picture.
             Make sure you have configured the `expo-video` config plugin correctly.
```

This error fires twice within 150ms on every screen mount that uses expo-video. The video component may render a blank/black area or silently fail to play the character portrait video in `PullRevealCard`.

First occurrence: `02-15 15:30:54.391  4742  4742 E ExpoVideo: Current activity does not support picture-in-picture.`
Second occurrence: `02-15 15:30:54.424  4742  4742 E ExpoVideo: Current activity does not support picture-in-picture.`

## Occurrences
Multiple times per session — fires on every screen mount that instantiates an expo-video player. Observed across 2 separate sessions on 2026-02-15.

## Root Cause
`zombie/apps/mobile/app.config.ts` is missing the `expo-video` plugin from the `plugins` array:

```ts
// Current (broken):
plugins: [
  'expo-font',
  'expo-secure-store',
  'react-native-audio-api',
  'expo-audio',
  // expo-video is ABSENT
],
```

Without the `expo-video` config plugin, the `MainActivity` is not configured with `android:supportsPictureInPicture="true"` in the AndroidManifest. The `expo-video` native module checks for this at runtime and emits this error. Without proper configuration, the video player may fail to initialize correctly on Android.

`PullRevealCard` renders an animated MP4 portrait after the 540-degree card flip, and uses `expo-video` (per the CLAUDE.md description of `components/gacha/PullRevealCard.tsx`). This means the cinematic pull reveal video is silently broken on Android.

## Category — **frontend**

## Fix
Add `expo-video` to the plugins array in `zombie/apps/mobile/app.config.ts`:

```ts
plugins: [
  'expo-font',
  'expo-secure-store',
  'react-native-audio-api',
  'expo-audio',
  ['expo-video', { supportsBackgroundPlayback: false, supportsPictureInPicture: false }],
],
```

Then rebuild the Android APK (`npx expo prebuild --platform android` + `./gradlew assembleDebug`).

Size: **Small** — one-line config change + rebuild

## Relevant Files
- Config: `zombie/apps/mobile/app.config.ts` (line 38–43)
- Component: `zombie/apps/mobile/src/components/gacha/PullRevealCard.tsx`
- Error log: `zombie/apps/mobile/android-logs/logcat_2026-02-15_15-53-03.txt` (lines ~242, ~380)

## Discovered By
Agent 12 (Android Log Monitor) — 2026-02-18

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-18
- **Reason:** The fix requires modifying `zombie/apps/mobile/app.config.ts`, which is in the mobile app directory (`apps/mobile/`). The Bug Fixer Agent's workspace boundaries explicitly prohibit modifying files in `zombie/apps/mobile/**`. Mobile code is owned by Person 3 per the multi-dev boundaries in CLAUDE.md.
- **Recommendation:** Person 3 (mobile dev) or an agent with mobile write permissions should add `['expo-video', { supportsBackgroundPlayback: false, supportsPictureInPicture: false }]` to the `plugins` array in `zombie/apps/mobile/app.config.ts`, then rebuild the Android APK with `npx expo prebuild --platform android` followed by `./gradlew assembleDebug`. The fix itself is a one-line config addition -- straightforward and low risk.
- **Blocked on:** Needs a developer or agent with write access to `zombie/apps/mobile/`.
