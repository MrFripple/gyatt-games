# Bug: Character detail response leaks internal SQL alias fields

## Severity -- **Medium**
The character detail API response includes raw SQL alias fields (`audio_clip_count`, `audio_total_size`, `audio_version`, `owned` as integer, `quantity`) alongside the properly structured response fields, violating the `GetCharacterDetailResponse` contract.

## Symptom
A GET request to `/api/characters/:id` returns extra fields not defined in `GetCharacterDetailResponse`:

```json
{
  "ok": true,
  "data": {
    "character": {
      "id": "zw-c-001",
      "name": "Rotlyn",
      "owned": false,
      "quantity": 0,
      "audio_clip_count": 12,
      "audio_total_size": 245760,
      "audio_version": "a1b2c3...",
      "audio": {
        "clip_count": 12,
        "total_size": 245760,
        "version": "a1b2c3..."
      }
    }
  }
}
```

The `audio_clip_count`, `audio_total_size`, and `audio_version` fields are internal SQL aliases that should not appear in the API response. The integer `owned` field (0 or 1) is overwritten by the boolean, but the pattern is fragile.

## Root Cause
In `worker/src/routes/character.ts:151-164`, the response uses `...character` spread which includes ALL fields from the D1 query result, including the internal aggregate aliases:

```ts
return c.json({
  ok: true,
  data: {
    character: {
      ...character,  // spreads audio_clip_count, audio_total_size, audio_version too
      owned: character.owned === 1,
      audio: {
        clip_count: character.audio_clip_count,
        total_size: character.audio_total_size,
        version: character.audio_version,
      },
    },
  },
})
```

## Category -- backend

## Fix
Destructure the query result to exclude internal fields before spreading into the response.

- **Size:** Small (1 file, clear fix)
- **Suggested approach:**
  ```ts
  const { owned, quantity, audio_clip_count, audio_total_size, audio_version, ...charData } = character
  return c.json({
    ok: true,
    data: {
      character: {
        ...charData,
        owned: owned === 1,
        quantity,
        audio: {
          clip_count: audio_clip_count,
          total_size: audio_total_size,
          version: audio_version,
        },
      },
    },
  })
  ```

## Relevant Files
- `worker/src/routes/character.ts:151-164` -- the response construction
- `packages/engine/src/api-types.ts:228-238` -- the `GetCharacterDetailResponse` contract
- Related tickets: none

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Register a user and get an access token
2. GET `/api/characters/zw-c-001` with the auth token
3. Inspect the JSON response body
4. Expected: response matches `GetCharacterDetailResponse` exactly (no extra fields)
5. Actual: response contains extra `audio_clip_count`, `audio_total_size`, `audio_version` fields

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-14
- **Changes made:**
  - `worker/src/routes/character.ts:151-165` -- Destructured the query result to separate internal SQL alias fields (`owned`, `quantity`, `audio_clip_count`, `audio_total_size`, `audio_version`) from the rest of the character data before spreading into the response. The `...charData` rest now excludes the raw SQL aliases, while `owned` is converted to boolean and `quantity` is explicitly included. The `audio` nested object is built from the extracted aliases as before.
- **Verification:** typecheck pass, all 414 tests pass
