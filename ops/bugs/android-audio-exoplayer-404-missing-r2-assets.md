# Bug: ExoPlayer HTTP 404 Errors — Audio Assets Missing from R2

## Severity — **High** — All audio playback silently fails on Android; login BGM, SFX, and preloaded sounds all return 404

## Symptom
Every audio load attempt via expo-av / ExoPlayer fails with HTTP 404. The React Native JS layer logs repeated `[AudioManager] play*/preload* failed` warnings. ExoPlayer's internal error stacktrace shows `InvalidResponseCodeException: Response code: 404` for every audio asset URL.

Representative JS-layer errors observed:
```
W ReactNativeJS: '[AudioManager] playSFX('intro_sting') failed:',
  { [Error: com.google.android.exoplayer2.upstream.HttpDataSource$InvalidResponseCodeException: Response code: 404] code: 'E_LOAD_ERROR' }

W ReactNativeJS: '[AudioManager] playBGM('login') failed:',
  { [Error: ...Response code: 404] code: 'E_LOAD_ERROR' },
  'URI:', 'https://zombie-gacha-api.fly.dev/assets/public/audio/music/bgm_login.mp3'

W ReactNativeJS: '[AudioManager] playSFX('login_slam') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('purchase') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('login_ambience') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('intro_sting') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('login_slam') failed:' ... Response code: 404
```

ExoPlayer native stacktrace (representative, appears for each failed asset):
```
E ExoPlayerImplInternal: Caused by: com.google.android.exoplayer2.upstream.HttpDataSource$InvalidResponseCodeException: Response code: 404
    at com.google.android.exoplayer2.ext.okhttp.OkHttpDataSource.open(OkHttpDataSource.java:329)
    at com.google.android.exoplayer2.upstream.DefaultDataSource.open(DefaultDataSource.java:258)
    at com.google.android.exoplayer2.source.ProgressiveMediaPeriod$ExtractingLoadable.load(ProgressiveMediaPeriod.java:1005)
```

First occurrence: `02-15 15:31:02.128  4742  4982 E ExoPlayerImplInternal: ... Response code: 404`

## Occurrences
8+ unique audio assets failing with 404 in the 2026-02-15 session. Affects all audio categories: BGM, SFX, and preloaded ambient sounds.

## Root Cause
Audio files have not been uploaded to R2. The expected paths per `CLAUDE.md` audio architecture are:
- `assets/public/audio/music/bgm_login.mp3` — confirmed 404 via URL in log
- `assets/public/audio/sfx/sfx_intro_sting.mp3`
- `assets/public/audio/sfx/sfx_login_slam.mp3`
- `assets/public/audio/sfx/sfx_login_ambience.mp3`
- `assets/audio/sfx/sfx_purchase.mp3`
- `assets/audio/sfx/sfx_daily_refresh.mp3` (seen as 429 later — rate-limit during retry storm, but underlying 404 first)

Additionally, separately at `02-15 15:32:33`, a 429 rate-limit error surfaced (`Response code: 429`) for `sfx_daily_refresh`, indicating ExoPlayer's retry logic hammered the server after initial 404s.

The audio files referenced by `SFX_ASSETS` and `SCREEN_BGM` maps in `zombie/apps/mobile/src/theme/ui-assets.ts` simply do not exist in R2. This is confirmed by the existing bug ticket `ops/bugs/low-all-sound-functions-are-noops.md`.

## Category — **infra**

## Fix
Upload all missing audio assets to R2 using the SFX workflow:
1. Populate `sfx-library/sfx-mapping.json` with source Kenney OGG paths
2. Run `bash tools/convert-kenney-sfx.sh`
3. Run `npx tsx tools/build-sfx-sprite.ts --upload`
4. Upload BGM tracks (`bgm_login.mp3`, etc.) to `assets/public/audio/music/` via Art Station or manual R2 upload

For short-term defense, `audio-manager.ts` should suppress the `console.warn` for `E_LOAD_ERROR` (expected during asset onboarding) to reduce log noise. This is already tracked in `ops/bugs/low-all-sound-functions-are-noops.md`.

Size: **Medium** — asset upload task (no code change needed)

## Relevant Files
- Asset map: `zombie/apps/mobile/src/theme/ui-assets.ts` (`SFX_ASSETS`, `SCREEN_BGM`)
- Audio manager: `zombie/apps/mobile/src/utils/audio-manager.ts`
- SFX library: `zombie/sfx-library/sfx-mapping.json`
- Error log: `zombie/apps/mobile/android-logs/logcat_2026-02-15_15-53-03.txt`
- Related: `ops/bugs/low-all-sound-functions-are-noops.md`

## Discovered By
Agent 12 (Android Log Monitor) — 2026-02-18
