# Flow: audio-manifest

> Fetch the full audio manifest for a character -- metadata about every audio clip associated with that character, including file sizes, durations, categories, and a version hash for cache invalidation.

## Summary

| Field | Value |
|-------|-------|
| Flow ID | `audio-manifest` |
| Category | `audio` |
| Auth Required | Yes (JWT Bearer) |
| HTTP Method | `GET` |
| Endpoint | `/api/audio/manifest/:characterId` |
| Packages | engine, worker |

## Trigger

The mobile app calls this endpoint when opening a character's profile or before initiating audio downloads. The manifest provides everything the client's download manager needs to know: how many clips exist, their total size, and a version hash to detect when audio content has been updated.

## Data Flow

```
Mobile App
  |
  | GET /api/audio/manifest/:characterId
  | Authorization: Bearer <token>
  |
  v
Worker (routes/audio.ts)
  |
  | 1. authGuard verifies JWT, extracts userId
  | 2. Query character_audio_versions for version metadata
  | 3. If no version row exists, return empty manifest (clip_count: 0)
  | 4. Query character_audio for all clips belonging to characterId
  | 5. Shape response as CharacterAudioManifest
  |
  v
D1 Database
  |  character_audio_versions  -- version hash, clip count, total size
  |  character_audio           -- individual clip metadata
  |
  v
Response: { ok: true, data: { manifest: CharacterAudioManifest } }
```

## Key Types

- `CharacterAudioManifest` (engine `types.ts`) -- character_id, clip_count, total_size, version, clips[]
- `AudioClip` (engine `types.ts`) -- id, category, label, transcript, asset_key, file_size, duration_ms, affinity_unlock
- `GetCharacterAudioManifestResponse` (engine `api-types.ts`) -- API response wrapper

## Database Tables

- `character_audio` -- one row per audio clip, stores metadata (not the audio file itself)
- `character_audio_versions` -- one row per character, aggregated clip count + total size + version hash

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/audio.ts` | Route handler (GET /manifest/:characterId) |
| `worker/src/middleware/auth.ts` | JWT verification |
| `worker/src/lib/db.ts` | `query()` and `queryOne()` helpers |
| `worker/src/index.ts` | Route mounting at `/api/audio` |
| `worker/src/db/migration-audio.sql` | Schema for character_audio + character_audio_versions tables |
| `packages/engine/src/types.ts` | `AudioClip`, `AudioCategory`, `CharacterAudioManifest` types |
| `packages/engine/src/api-types.ts` | `GetCharacterAudioManifestResponse` type |
| `packages/engine/src/audio.ts` | Pure helper functions for client-side manifest processing |
| `packages/engine/src/__tests__/audio.test.ts` | Unit tests for audio helpers |

## Edge Cases

- Character has no audio content: returns manifest with `clip_count: 0`, empty `clips[]`, empty `version`
- Character ID does not exist: returns empty manifest (no 404 -- graceful degradation)
- Audio files themselves are served separately via the `/assets/*` R2 route in `index.ts`

## Related Flows

- `audio-clips` -- filtered clips with unlock status (more granular than manifest)
- `audio-bundle-status` -- batch status across all owned characters
- `media-audio-bgm` -- client-side BGM playback (separate from character audio)
- `media-audio-sfx` -- client-side SFX playback
