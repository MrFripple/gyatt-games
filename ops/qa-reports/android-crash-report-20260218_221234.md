# Android Crash Report — Video/Media Playback Analysis

> Date: 2026-02-18
> Mode: crash-report
> Log Sources: `android-logs/logcat_2026-02-15_15-53-03.txt`, `android-logs/logcat_2026-02-15_15-36-04.txt`, `android-logs/errors_2026-02-15_15-53-03.txt`, `android-logs/errors_20260215_163017.txt`, `android-logs/errors_20260218_220716.txt`
> Session timestamp analyzed: 2026-02-15 15:29 – 15:35
> App package: `com.gyattgames.dagoat` (PID 4742)

---

## Summary

No hard app crash (SIGSEGV / FATAL EXCEPTION / ANR) was found. The app does not crash to the OS level. However, **all video and audio playback is silently broken on Android** due to four distinct issues. The "crashes when playing video" report is caused by the combination of these failures resulting in:

- Pull reveal card MP4 portrait: **blank/black — never plays**
- Login BGM: **silent — 404**
- All SFX (intro_sting, login_slam, login_ambience, purchase, daily_refresh, etc.): **silent — 404**
- Audio exhaustion cascade: AudioTrack limit exceeded mid-session, freezing all further audio

---

## Crash / Fatal Error Inventory

**No FATAL, SIGSEGV, ANR, OutOfMemoryError, or ReactNative JS unhandled exception found.**

The `crash_2026-02-15_15-53-03.txt` file contains only emulator boot-time libminijail/seccomp policy warnings (emulator noise, not app crashes) and system service crash restarts unrelated to the game app.

---

## Media-Related Error Inventory

### Error 1 — expo-video Plugin Misconfiguration (High)

**Pattern:** `ExpoVideo: Current activity does not support picture-in-picture`
**Count:** 2+ per session (fires on every expo-video component mount)
**First seen:** `02-15 15:30:54.391`

```
E ExpoVideo: Current activity does not support picture-in-picture.
             Make sure you have configured the `expo-video` config plugin correctly.
```

**Root cause:** `expo-video` is NOT listed in `app.config.ts` plugins array. The `MainActivity` lacks `android:supportsPictureInPicture="true"` in its manifest. `PullRevealCard` uses expo-video to play animated MP4 portraits after the card flip — this is silently broken on Android.

**Bug ticket:** `ops/bugs/android-video-expo-video-plugin-missing-pip-error.md`

---

### Error 2 — ExoPlayer HTTP 404 — Missing R2 Audio Assets (High)

**Pattern:** `ExoPlayerImplInternal: ... Response code: 404`
**Count:** 8+ unique asset failures per session
**First seen:** `02-15 15:31:02.128`

Representative failures (JS layer):
```
W ReactNativeJS: '[AudioManager] playSFX('intro_sting') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] playBGM('login') failed:' ... Response code: 404
  URI: https://zombie-gacha-api.fly.dev/assets/public/audio/music/bgm_login.mp3
W ReactNativeJS: '[AudioManager] playSFX('login_slam') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('purchase') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('login_ambience') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('intro_sting') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('login_slam') failed:' ... Response code: 404
W ReactNativeJS: '[AudioManager] preloadSFX('daily_refresh') failed:' ... Response code: 429
```

ExoPlayer native stack (representative):
```
E ExoPlayerImplInternal: Caused by: HttpDataSource$InvalidResponseCodeException: Response code: 404
    at OkHttpDataSource.open(OkHttpDataSource.java:329)
    at ProgressiveMediaPeriod$ExtractingLoadable.load(ProgressiveMediaPeriod.java:1005)
```

**Root cause:** Audio files have not been uploaded to R2. Affects pre-auth public audio and post-auth SFX. The `sfxCache` mechanism never populates because files return 404 before they can be stored.

The 429 on `daily_refresh` indicates ExoPlayer's built-in retry logic hammering the API server after initial 404s — a secondary concern for server-side rate limiting.

**Bug ticket:** `ops/bugs/android-audio-exoplayer-404-missing-r2-assets.md`

---

### Error 3 — AudioTrack Exhaustion / AudioFlinger Cannot Create Track (High)

**Pattern:** `AudioFlinger could not create track, status: -12` + `AudioTrack init failed`
**Count:** 8+ AudioTrack failures in a single ~2.5 second burst at `15:32:31`–`15:32:33`
**First seen:** `02-15 15:32:31.158`

```
E AudioTrack: createTrack_l(0): AudioFlinger could not create track, status: -12 output 0
E AudioTrack-JNI: Error -12 initializing AudioTrack
E android.media.AudioTrack: Error code -20 when initializing AudioTrack.
E MediaCodecAudioRenderer: Audio sink error
E MediaCodecAudioRenderer: AudioSink$InitializationException: AudioTrack init failed 0 Config(44100, 12, 64192)
```

One instance also shows:
```
E ExoPlayerImplInternal: Caused by: java.lang.UnsupportedOperationException: Cannot create AudioTrack
    at android.media.AudioTrack$Builder.build(AudioTrack.java:1456)
    at DefaultAudioSink$Configuration.createAudioTrackV29(DefaultAudioSink.java:2141)
```

**Root cause:** Because R2 audio assets return 404, SFX cannot be cached. Each SFX call creates a new `Audio.Sound` (new ExoPlayer instance + AudioTrack). The audio preloader batches multiple SFX simultaneously. The cumulative AudioTrack count hits the Android system limit, causing the whole audio subsystem to fail for that burst.

**Bug ticket:** `ops/bugs/android-audio-audiotrack-exhaustion-crash.md`

---

### Error 4 — expo-av JSI Bindings Failed on Bridgeless Architecture (Medium)

**Pattern:** `AVManager: Cannot install JSI bindings for AV module because JS context is not available`
**Count:** 1 per cold-start (every session)
**First seen:** `02-15 15:30:51.759`

```
E AVManager: Cannot install JSI bindings for AV module because JS context is not available
W BridgelessReactContext: [WARNING] Bridgeless doesn't support CatalystInstance.
W ReactNativeJS: [expo-av]: Expo AV has been deprecated and will be removed in SDK 54.
                 Use the `expo-audio` and `expo-video` packages instead.
```

**Root cause:** App runs on Bridgeless React Native architecture, but `expo-av` is still imported in `audio-manager.ts`. expo-av requires the legacy bridge for its JSI bindings. The deprecation warning confirms this is overdue for removal.

**Bug ticket:** `ops/bugs/android-audio-avmanager-jsi-bindings-failed.md`

---

## Non-Issues (Emulator Noise — Ignore)

The following items in the logs are emulator-specific and should be ignored on real devices:

| Pattern | Reason |
|---------|--------|
| `libminijail: compile_file: ... syscall ... redefined here` | x86 emulator seccomp policy boot warnings — not an app issue |
| `HWUI: Failed to choose config with EGL_SWAP_BEHAVIOR_PRESERVED` | Emulator GPU limitation — not on real device |
| `Gralloc4: mapper 4.x is not supported` | Emulator hardware limitation |
| `W MediaExtractor/MediaSwCodec: libminijail ...` | System media services boot noise |
| `android.hardware.media.c2@1.0-service-goldfish` | Goldfish emulator media codec — no-op |
| `W [RNScreens]: backTitleVisible prop is not available on Android` | Expected — iOS-only props, harmless |
| `W AudioManager: Use of stream types is deprecated` | ExoPlayer internal deprecation warning — not actionable |
| `SafetyCenterQsTileService restart` | System permission service — not app-related |

---

## Bugs Filed

| Ticket | Severity | Category |
|--------|----------|----------|
| `ops/bugs/android-video-expo-video-plugin-missing-pip-error.md` | High | frontend |
| `ops/bugs/android-audio-exoplayer-404-missing-r2-assets.md` | High | infra |
| `ops/bugs/android-audio-audiotrack-exhaustion-crash.md` | High | frontend |
| `ops/bugs/android-audio-avmanager-jsi-bindings-failed.md` | Medium | frontend |

---

## Recommended Fix Priority

1. **Upload R2 audio assets** (`ops/bugs/android-audio-exoplayer-404-missing-r2-assets.md`) — this single fix resolves the 404s, prevents AudioTrack exhaustion, and restores all audio. It unblocks bugs 2 and 3 simultaneously.

2. **Add expo-video plugin to app.config.ts** (`ops/bugs/android-video-expo-video-plugin-missing-pip-error.md`) — one-line config change, restores MP4 portrait playback in PullRevealCard. Requires APK rebuild.

3. **Remove expo-av import from audio-manager.ts** (`ops/bugs/android-audio-avmanager-jsi-bindings-failed.md`) — clean up legacy code, eliminate JSI binding failure at startup. Depends on R2 assets existing so the new engine works end-to-end.

---

## Assessment

**UNSTABLE** — Video and audio playback are completely non-functional on Android. The pull animation MP4 portrait is blank. All sound (BGM, SFX, voice) is silent. No hard app crash (the app stays alive), but the core media experience is broken.
