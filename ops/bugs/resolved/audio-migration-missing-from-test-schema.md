# Bug: Audio migration tables missing from test database setup

## Severity -- **Critical**
Character detail endpoint returns 500 in all tests because the `character_audio_versions` table does not exist in the test database, breaking the LEFT JOIN added in Step 11.

## Symptom
Two existing character route tests now fail:
- `GET /api/characters/:id > returns character detail with ownership status` -- expected status 200, got 500
- `GET /api/characters/:id > returns 404 for nonexistent character` -- expected status 404, got 500

The 500 response body is `{"ok":false,"error":{"code":"INTERNAL_ERROR","message":"Failed to fetch character"}}` because the SQL query references `character_audio_versions` which does not exist in the test D1 instance.

## Root Cause
The test helper `applySchema()` in `worker/src/__tests__/helpers.ts:43` only applies `schema.sql` and `seed.sql`. The new `migration-audio.sql` file is never applied to the test database.

The character detail route (`worker/src/routes/character.ts:131-141`) now includes a `LEFT JOIN character_audio_versions av ON c.id = av.character_id` which references a table that only exists if `migration-audio.sql` has been run.

```ts
// worker/src/__tests__/helpers.ts:43-46
export async function applySchema(db: D1Database): Promise<void> {
  await execStatements(db, schemaSqlRaw)
  await execStatements(db, seedSqlRaw)
  // migration-audio.sql is NEVER applied
}
```

## Category -- backend

## Fix
Import and execute `migration-audio.sql` in the `applySchema` function in `worker/src/__tests__/helpers.ts`.

- **Size:** Small (1 file, clear fix)
- **Suggested approach:**
  1. Add `import audioMigrationSqlRaw from '../db/migration-audio.sql'` to `helpers.ts`
  2. Add `await execStatements(db, audioMigrationSqlRaw)` after the seed.sql execution in `applySchema()`
  3. Alternatively, merge the audio tables into `schema.sql` directly so all tables live in one file and no migration is missed

## Relevant Files
- `worker/src/__tests__/helpers.ts:19-46` -- missing migration import and execution
- `worker/src/db/migration-audio.sql` -- the migration that needs to be applied
- `worker/src/routes/character.ts:131-141` -- the LEFT JOIN that requires the table to exist
- Related tickets: none

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Run `pnpm test` from the zombie root
2. Observe 2 failures in `worker/src/__tests__/character.test.ts`
3. Both failures are 500 errors because `character_audio_versions` table does not exist
4. Expected: character detail tests pass (200 for existing character, 404 for nonexistent)
5. Actual: both return 500 INTERNAL_ERROR

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-14
- **Changes made:**
  - `worker/src/__tests__/helpers.ts:21` -- Added `import audioMigrationSqlRaw from '../db/migration-audio.sql'`
  - `worker/src/__tests__/helpers.ts:44-46` -- Added `await execStatements(db, audioMigrationSqlRaw)` between schema.sql and seed.sql execution in `applySchema()`, so the audio migration runs in correct FK order (after characters table exists)
  - `worker/src/__tests__/helpers.ts:56` -- Added `character_audio` and `character_audio_versions` to the `resetDatabase()` table list so audio data is cleaned between tests
- **Verification:** typecheck pass, all 414 tests pass (including the 2 previously-failing character.test.ts tests)
