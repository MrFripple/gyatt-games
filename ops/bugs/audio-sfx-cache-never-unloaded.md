# Bug: SFX Audio Cache Grows Unbounded and Is Never Unloaded

## Severity — **Critical** — Audio stops working on long sessions; memory leak across entire app lifetime

## Symptom
After extended gameplay sessions (30+ minutes with varied gameplay touching gacha, campaign, inventory, shop), sound effects may silently stop playing on Android. On iOS, memory usage grows steadily without releasing. No error is surfaced to the user — sounds just stop.

## Root Cause

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/audio-manager.ts`

The `sfxCache` Map stores `Audio.Sound` objects permanently. Once a sound is loaded via `playSFX()`, it is never unloaded:

```typescript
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

With 60+ named SFX functions in `sounds.ts`, a user can accumulate 30-60 cached `Audio.Sound` objects. Each holds a native audio decoder reference. On Android, this exhausts the AudioTrack pool (typically capped at ~32 tracks).

Additionally, on logout, the cache is not cleared — if a second user logs in, they inherit the previous user's SFX cache.

## Category — frontend

## Fix

**Size: Small** (30 minutes)

1. Add a `clearSFXCache()` function to `audio-manager.ts`:

```typescript
export async function clearSFXCache(): Promise<void> {
  const entries = Array.from(sfxCache.values())
  sfxCache.clear()
  await Promise.allSettled(entries.map((s) => s.unloadAsync()))
}
```

2. Call `clearSFXCache()` from the logout handler in `useAuth.ts`.

3. (Optional) Add LRU eviction with a cap of ~20 entries. When inserting a new sound and the cache is full, `unloadAsync()` the least recently used entry and remove it from the Map.

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/audio-manager.ts` — sfxCache Map (line ~15)
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/utils/sounds.ts` — 60+ SFX function definitions
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useAuth.ts` — logout handler (onSuccess callback)

## Discovered By — Architect Agent, 2026-02-15
