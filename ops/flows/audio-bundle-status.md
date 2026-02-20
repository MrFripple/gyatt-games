# Flow: audio-bundle-status

> Fetch audio download status for all characters the user owns. Used by the mobile app's download manager to show which characters have audio available and whether the client's local cache is up to date.

## Summary

| Field | Value |
|-------|-------|
| Flow ID | `audio-bundle-status` |
| Category | `audio` |
| Auth Required | Yes (JWT Bearer) |
| HTTP Method | `GET` |
| Endpoint | `/api/audio/bundle-status` |
| Packages | engine, worker |

## Trigger

The mobile app calls this endpoint on its audio download manager screen or during background sync. It returns every character the user owns, along with audio metadata (clip count, total size, version hash). The client compares the server-side version hash against its local cache to determine if a re-download is needed.

## Data Flow

```
Mobile App
  |
  | GET /api/audio/bundle-status
  | Authorization: Bearer <token>
  |
  v
Worker (routes/audio.ts)
  |
  | 1. authGuard verifies JWT, extracts userId
  | 2. JOIN inventory + characters + character_audio_versions
  |    for all characters owned by this user
  | 3. COALESCE audio fields to 0/empty for characters without audio
  | 4. Return list with downloaded: false (client tracks this locally)
  |
  v
D1 Database
  |  inventory                  -- user's owned characters
  |  characters                 -- character names
  |  character_audio_versions   -- audio version metadata (LEFT JOIN)
  |
  v
Response: { ok: true, data: { characters: [{ character_id, character_name, clip_count, total_size, version, downloaded }] } }
```

## Key Types

- `GetAudioBundleStatusResponse` (engine `api-types.ts`) -- response shape with characters array

## Download Status Model

The server always returns `downloaded: false` for every character. The actual download status is tracked locally by the mobile app's download manager. The client:

1. Fetches bundle status from server
2. Compares each character's `version` hash against its local cache
3. Marks characters as "needs download" or "up to date"
4. Shows download progress UI

This design keeps the server stateless about client downloads -- the version hash is the synchronization mechanism.

## Database Tables

- `inventory` -- user's owned characters (filtered by user_id)
- `characters` -- character name for display
- `character_audio_versions` -- LEFT JOINed for audio metadata; characters without audio get `clip_count: 0`, `total_size: 0`, `version: ''`

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/audio.ts` | Route handler (GET /bundle-status) |
| `worker/src/middleware/auth.ts` | JWT verification |
| `worker/src/lib/db.ts` | `query()` helper |
| `worker/src/index.ts` | Route mounting at `/api/audio` |
| `worker/src/db/migration-audio.sql` | Schema for character_audio_versions table |
| `packages/engine/src/types.ts` | `CharacterAudioManifest` type |
| `packages/engine/src/api-types.ts` | `GetAudioBundleStatusResponse` type |
| `packages/engine/src/audio.ts` | `calculateBundleSize()` helper (used client-side) |

## Edge Cases

- User owns no characters: returns empty `characters[]`
- User owns characters but none have audio: all entries have `clip_count: 0`, `total_size: 0`, `version: ''`
- New audio is added for an existing character: version hash changes, client detects stale cache on next sync

## Related Flows

- `audio-manifest` -- per-character manifest with individual clip details
- `audio-clips` -- per-character clips with unlock status
- `inventory-list` -- the inventory that determines which characters appear in bundle status
