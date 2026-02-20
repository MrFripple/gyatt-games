# QA Report: Character Audio Asset System

> Date: 2026-02-14
> Plan tested: ops/plans/implement-character-audio-assets.md
> Status: FAIL

## Summary
The audio asset system implementation is structurally complete and closely follows the plan across all 12 steps. Types, API routes, migration, engine helpers, barrel exports, and route mounting are all present and correctly wired. However, the implementation introduced a **critical regression** in the character detail endpoint (2 existing tests now fail because the audio migration is not applied in the test database), and worker-level integration tests for the audio routes were not created. Security posture is good -- all endpoints require auth, queries are parameterized, and errors are handled without leaking internals.

## Tests Run
- [x] Typecheck (`pnpm typecheck`) -- PASS (all 5 workspace packages)
- [x] Unit tests (`pnpm test`) -- PARTIAL (99 engine tests pass, 167/170 worker tests pass, 3 failures)
- [x] Security checklist audit -- PASS (see details below)
- [x] Code review (patterns, conventions) -- PARTIAL (response shape issue, dead code)
- [x] Edge case analysis -- PASS with minor findings

## Test Failures (pre-existing code broken by this change)
1. `character.test.ts > GET /api/characters/:id > returns character detail with ownership status` -- 500 instead of 200
2. `character.test.ts > GET /api/characters/:id > returns 404 for nonexistent character` -- 500 instead of 404
3. `pull.test.ts > updates pity counter` -- pre-existing failure, unrelated to audio

Failures 1 and 2 are directly caused by the audio implementation (LEFT JOIN to a table that does not exist in the test DB). Failure 3 is pre-existing and unrelated.

## Findings

### Bugs Filed
| Ticket | Severity | Title |
|--------|----------|-------|
| `ops/bugs/audio-migration-missing-from-test-schema.md` | Critical | Audio migration tables not applied in test database setup |
| `ops/bugs/character-detail-response-leaks-internal-fields.md` | Medium | Character detail response includes raw SQL alias fields |
| `ops/bugs/audio-routes-no-worker-integration-tests.md` | Medium | Audio API routes have zero worker integration tests |
| `ops/bugs/audio-category-schema-unused.md` | Low | AudioCategorySchema defined in validation.ts but never used |
| `ops/bugs/audio-manifest-no-character-existence-check.md` | Low | Manifest/clips endpoints return 200 for nonexistent characters |
| `ops/bugs/assets-route-accept-ranges-nonfunctional.md` | Low | Accept-Ranges: bytes advertised but range requests not handled |

### Passes

**Security checklist (all audio endpoints):**
- All 3 audio routes use `authGuard` via `audioRoutes.use('*', authGuard)` -- PASS
- All D1 queries use `.bind()` parameterization (no string concatenation for values) -- PASS
- Dynamic WHERE clause in clips route uses parameterized conditions array, not string interpolation of user input -- PASS
- Error responses return generic `INTERNAL_ERROR` messages, no D1/SQL details leak -- PASS
- No JSON from D1 needs parsing (audio data is returned as typed query results, no JSON columns) -- PASS (N/A)
- No mutations in audio routes (all GET endpoints, read-only) -- no `db.batch()` needed -- PASS
- No RNG usage in audio routes -- PASS (N/A)
- Bundle-status scopes to `userId` from JWT context (`WHERE i.user_id = ?`) -- PASS
- No `Math.random()` usage -- PASS

**Type safety:**
- All new types in `types.ts` (`AudioCategory`, `AudioClip`, `CharacterAudioManifest`) are well-typed with no `any` -- PASS
- All new types in `api-types.ts` properly import from `types.ts` -- PASS
- Engine `audio.ts` functions are pure (no I/O, no DB) -- PASS
- Barrel export added to `packages/engine/src/index.ts` -- PASS
- `@flow` annotations added to all new files and updated in modified files -- PASS

**Plan step verification:**
- Step 1 (Audio types in types.ts) -- implemented exactly as planned
- Step 2 (API types in api-types.ts) -- implemented exactly as planned, including `GetCharacterDetailResponse` update
- Step 3 (Migration SQL) -- implemented exactly as planned with CHECK constraints and indexes
- Step 4 (Engine audio helpers) -- implemented exactly as planned, all 4 functions + 2 constants
- Step 5 (Audio API routes) -- implemented exactly as planned, all 3 endpoints present
- Step 6 (R2 asset route update) -- implemented with audio Content-Type detection and caching
- Step 7 (R2 storage layout) -- specification only, no code needed
- Step 8 (ThemeConfig audio field) -- implemented in types.ts
- Step 9 (Seed script spec) -- specification only, Person 4 work
- Step 10 (AI pipeline spec) -- specification only, Person 4 work
- Step 11 (Character detail route update) -- implemented with LEFT JOIN
- Step 12 (Zod validation) -- AudioCategorySchema added but not used by routes

**Engine test quality:**
- 17 tests across 5 describe blocks covering all 4 helper functions + 2 constants
- Edge cases covered: empty arrays, exact threshold, max level, zero affinity
- Tests are deterministic (no RNG involved)

**Convention compliance:**
- Response format `{ ok: true, data: T }` / `{ ok: false, error: { code, message } }` used consistently -- PASS
- Error codes use defined set (`INTERNAL_ERROR`, `NOT_FOUND`, `AUTH_REQUIRED`) -- PASS
- Engine functions are pure -- PASS
- No hardcoded secrets or infrastructure IDs -- PASS

### Warnings (not bugs, but worth noting)
- The `downloaded: false` hardcoded value in bundle-status response (audio.ts:192) means the server never tracks download state. This is by design (client tracks locally), but the `GetAudioBundleStatusResponse` type includes `downloaded: boolean` which will always be `false` from the server. Consider documenting this more explicitly or removing the field from the server response and having the client enrich it.
- The clips endpoint returns audio URLs and unlock status for characters the user does NOT own. This is intentional per the plan (codex/gallery use case), but could be surprising -- locked clips still have their `url` field populated, meaning a client could download locked audio. The plan acknowledges this is low-risk since "R2 paths are not predictable without the manifest" and unlocking voice lines early "has zero economic impact."
- The category filter on `/clips/:characterId` silently ignores invalid category values (falls through to returning all clips). This is acceptable UX but differs from a strict validation approach that would return 400 for invalid categories.
- The `audio` field on `GetCharacterDetailResponse` is marked optional (`audio?:`) but the implementation always includes it (even when all values are 0/null). This is fine -- optional means the client should handle absence, and always including it is forward-compatible.

## Recommendations
1. **Priority 1:** Fix the test migration issue (`audio-migration-missing-from-test-schema.md`). This is blocking -- it causes 2 pre-existing tests to fail, which means CI would fail. Consider merging audio tables into `schema.sql` to avoid migration ordering issues in tests.
2. **Priority 2:** Fix the response shape leak (`character-detail-response-leaks-internal-fields.md`). While not breaking, it returns fields not in the API contract and could confuse mobile consumers.
3. **Priority 3:** Create worker integration tests for the audio routes. The engine tests provide good coverage of pure logic, but the API layer (auth, SQL, response shapes) is untested.
4. **Low priority:** Wire up `AudioCategorySchema` or remove it. Remove `Accept-Ranges` header or implement range request support.
