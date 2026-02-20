# Bug: AudioTrack Exhaustion — Too Many Concurrent ExoPlayer Instances Causing AudioFlinger Failure

## Severity — **High** — Audio playback crashes with "AudioTrack init failed", affecting BGM and SFX during active gameplay screens

## Symptom
After several minutes of navigating the app, the Android AudioFlinger runs out of AudioTrack slots. All subsequent audio playback fails with:

```
E AudioTrack: createTrack_l(0): AudioFlinger could not create track, status: -12 output 0
E AudioTrack-JNI: Error -12 initializing AudioTrack
E android.media.AudioTrack: Error code -20 when initializing AudioTrack.
E MediaCodecAudioRenderer: Audio sink error
E MediaCodecAudioRenderer:   com.google.android.exoplayer2.audio.AudioSink$InitializationException:
    AudioTrack init failed 0 Config(44100, 12, 64192)
```

Additionally one instance shows:
```
E ExoPlayerImplInternal: Caused by: java.lang.UnsupportedOperationException: Cannot create AudioTrack
    at android.media.AudioTrack$Builder.build(AudioTrack.java:1456)
    at com.google.android.exoplayer2.audio.DefaultAudioSink$Configuration.createAudioTrackV29
```

First occurrence: `02-15 15:32:31.158  4742  6151 E AudioTrack: createTrack_l(0): AudioFlinger could not create track, status: -12 output 0`

Burst of failures at `02-15 15:32:33` — multiple ExoPlayer instances all failing simultaneously, suggesting a cascade after AudioFlinger saturates.

## Occurrences
Multiple (8+) distinct AudioTrack failures within a ~2.5 second window at `15:32:31`–`15:32:33`. Repeated cascade pattern observed, suggesting this is a systemic leak not a one-time event.

## Root Cause
The app is creating too many ExoPlayer instances concurrently. The log shows rapid-fire `ExoPlayerImpl: Init` followed by `ExoPlayerImpl: Release` messages across the session, indicating ExoPlayer instances are being created and destroyed for every individual SFX play attempt (using expo-av's `Audio.Sound.createAsync`). Each `Audio.Sound` creates a new ExoPlayer instance which allocates an AudioTrack.

Android has a hard limit on the number of simultaneous AudioTrack objects (typically 32 system-wide, fewer per-app). When the audio preloader (`audio-manager.ts`) preloads multiple SFX simultaneously while BGM is also playing, the total AudioTrack count exceeds the limit.

The `sfxCache` Map in `audio-manager.ts` is intended to reuse sounds, but because all assets return 404, sounds are never cached — each play call creates a fresh `Audio.Sound`. This creates an infinite churn of ExoPlayer create/destroy cycles that temporarily exceeds the AudioTrack limit during the burst.

Root causes (layered):
1. Missing R2 assets cause 404 errors, preventing SFX caching (see `android-audio-exoplayer-404-missing-r2-assets.md`)
2. Preload failures don't prevent subsequent re-attempts per screen navigation
3. No cap on concurrent `Audio.Sound.createAsync` calls in `audio-manager.ts`

## Category — **frontend**

## Fix
1. **Short-term:** Cap concurrent expo-av `Audio.Sound.createAsync` calls. Add a semaphore or queue in `audio-manager.ts` to limit parallel creation to ≤ 4 concurrent instances.
2. **Short-term:** Cache failed asset paths in a Set to prevent repeated retries for known-missing assets within a session.
3. **Long-term:** Upload R2 audio assets (resolves the 404 root cause — see `android-audio-exoplayer-404-missing-r2-assets.md`). Once assets load, the `sfxCache` will work as designed and stop recreating sounds.
4. **Long-term:** The new `sfx-engine.ts` (react-native-audio-api + sprite) uses a single AudioContext rather than N ExoPlayer instances. Fully migrating away from expo-av SFX will eliminate this class of error.

Size: **Medium** — defensive guard in audio-manager.ts + asset upload

## Relevant Files
- Audio manager: `zombie/apps/mobile/src/utils/audio-manager.ts` (sfxCache, preloadSFX logic)
- SFX engine: `zombie/apps/mobile/src/utils/sfx-engine.ts`
- Error log: `zombie/apps/mobile/android-logs/logcat_2026-02-15_15-53-03.txt` (lines ~4407–4420, ~6820–6834, ~7085–7101)
- Related: `ops/bugs/android-audio-exoplayer-404-missing-r2-assets.md`

## Discovered By
Agent 12 (Android Log Monitor) — 2026-02-18
