# Flow: audio-clips

> Fetch audio clips for a character with unlock status based on the user's affinity level. Supports optional category filtering and returns full download URLs.

## Summary

| Field | Value |
|-------|-------|
| Flow ID | `audio-clips` |
| Category | `audio` |
| Auth Required | Yes (JWT Bearer) |
| HTTP Method | `GET` |
| Endpoint | `/api/audio/clips/:characterId` |
| Query Params | `?category=voice_combat` (optional) |
| Packages | engine, worker |

## Trigger

The mobile app calls this endpoint when the user views a character's audio library, or when the client needs to determine which clips are playable vs locked. Unlike `audio-manifest`, this endpoint adds unlock status (based on the user's affinity/level with the character) and full download URLs.

## Data Flow

```
Mobile App
  |
  | GET /api/audio/clips/:characterId?category=voice_combat
  | Authorization: Bearer <token>
  |
  v
Worker (routes/audio.ts)
  |
  | 1. authGuard verifies JWT, extracts userId
  | 2. Validate optional category param against VALID_CATEGORIES whitelist
  | 3. Query inventory table for user's level with this character (affinity proxy)
  | 4. Query character_audio with optional category filter
  | 5. For each clip, compute:
  |    - url: full download URL from request origin + asset_key
  |    - unlocked: affinity_unlock <= user's level
  |
  v
D1 Database
  |  inventory        -- user's level with this character
  |  character_audio  -- clip metadata
  |
  v
Response: { ok: true, data: { character_id, clips: [{ ...clip, url, unlocked }] } }
```

## Key Types

- `AudioClip` (engine `types.ts`) -- base clip metadata
- `AudioCategory` (engine `types.ts`) -- `'voice_profile' | 'voice_combat' | 'voice_summon' | 'voice_affinity' | 'sfx_combat' | 'sfx_ui'`
- `GetCharacterAudioClipsParams` (engine `api-types.ts`) -- optional category filter
- `GetCharacterAudioClipsResponse` (engine `api-types.ts`) -- clips with url + unlocked fields

## Category Whitelist

The route validates the `category` query parameter against a server-side whitelist:

```
voice_profile, voice_combat, voice_summon, voice_affinity, sfx_combat, sfx_ui
```

Invalid or missing category values are silently ignored (returns all categories).

## Affinity / Unlock Logic

- The user's "affinity level" with a character is proxied by `inventory.level`
- Each clip has an `affinity_unlock` threshold (0 = always available)
- Response marks each clip as `unlocked: true` if `affinity_unlock <= level`
- Users who don't own the character get `affinityLevel = 0` (only level-0 clips unlocked)

## Database Tables

- `character_audio` -- clip metadata, filtered by character_id and optionally category
- `inventory` -- user's level with the character (affinity proxy)

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/audio.ts` | Route handler (GET /clips/:characterId) |
| `worker/src/middleware/auth.ts` | JWT verification |
| `worker/src/lib/db.ts` | `query()` and `queryOne()` helpers |
| `worker/src/index.ts` | Route mounting at `/api/audio` |
| `worker/src/db/migration-audio.sql` | Schema for character_audio table |
| `packages/engine/src/types.ts` | `AudioClip`, `AudioCategory` types |
| `packages/engine/src/api-types.ts` | `GetCharacterAudioClipsParams`, `GetCharacterAudioClipsResponse` types |
| `packages/engine/src/audio.ts` | `filterUnlockedClips()`, `filterClipsByCategory()` helpers |
| `packages/engine/src/__tests__/audio.test.ts` | Unit tests for filter helpers |

## Edge Cases

- User does not own the character: `affinityLevel = 0`, only base clips unlocked
- Invalid category param: silently ignored, returns all categories
- No clips exist for character: returns empty `clips[]`
- Clips are ordered by: category, affinity_unlock, clip_id

## Related Flows

- `audio-manifest` -- full manifest without unlock status (for download planning)
- `audio-bundle-status` -- batch status across all owned characters
- `inventory-list` / `inventory-detail` -- inventory level determines unlock status
