# Bug: Audio manifest endpoint returns empty manifest for nonexistent characters

## Severity -- **Low**
The `/api/audio/manifest/:characterId` endpoint returns a 200 OK with an empty manifest for any characterId, even completely invalid or nonexistent ones. There is no validation that the character exists.

## Symptom
Request: `GET /api/audio/manifest/totally-fake-character-id`

Response (200 OK):
```json
{
  "ok": true,
  "data": {
    "manifest": {
      "character_id": "totally-fake-character-id",
      "clip_count": 0,
      "total_size": 0,
      "version": "",
      "clips": []
    }
  }
}
```

Expected: either a 404 NOT_FOUND error, or at minimum a check that the character exists in the `characters` table before returning an empty manifest.

## Root Cause
In `worker/src/routes/audio.ts:40-61`, the manifest route queries `character_audio_versions` and when no row is found, it returns an empty manifest without checking whether the `characterId` even refers to a real character:

```ts
const version = await queryOne<...>(
  db,
  'SELECT ... FROM character_audio_versions WHERE character_id = ?',
  [characterId],
)
if (!version) {
  return c.json({ ok: true, data: { manifest: { character_id: characterId, ... } } })
}
```

The same issue exists on the `/clips/:characterId` endpoint -- it will return an empty clips array for nonexistent characters.

## Category -- backend

## Fix
Add a character existence check before returning the empty manifest, or accept this as intentional behavior and document it.

- **Size:** Small (1 file, clear fix)
- **Suggested approach:** Add a query to check `characters` table exists before the audio version lookup. If the character does not exist, return 404 NOT_FOUND. This matches the pattern used by `GET /api/characters/:id`.

## Relevant Files
- `worker/src/routes/audio.ts:36-91` -- manifest endpoint
- `worker/src/routes/audio.ts:98-155` -- clips endpoint (same issue)
- Related tickets: none

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Authenticate as any user
2. GET `/api/audio/manifest/nonexistent-character-id`
3. Expected: 404 NOT_FOUND
4. Actual: 200 OK with empty manifest echoing back the invalid character_id

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-14
- **Changes made:**
  - `worker/src/routes/audio.ts:40-49` (manifest route) -- Added a `SELECT id FROM characters WHERE id = ?` existence check before the audio version lookup. Returns 404 NOT_FOUND if the character does not exist, matching the pattern used by `GET /api/characters/:id`.
  - `worker/src/routes/audio.ts:116-125` (clips route) -- Added the same character existence check at the start of the clips route, returning 404 NOT_FOUND for nonexistent characters instead of an empty clips array.
- **Verification:** typecheck pass, all 414 tests pass
