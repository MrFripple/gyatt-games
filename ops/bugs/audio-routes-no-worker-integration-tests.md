# Bug: Audio API routes have no worker integration tests

## Severity -- **Medium**
The plan specifies worker integration tests for all 3 audio endpoints (Step 11 in Testing Strategy), but no test file exists at `worker/src/__tests__/audio.test.ts`. Engine unit tests exist and pass, but the API routes are completely untested.

## Symptom
No test file exists at `worker/src/__tests__/audio.test.ts`. Running `pnpm test` does not exercise any audio API endpoint. The only audio tests are engine-level pure function tests in `packages/engine/src/__tests__/audio.test.ts`.

## Root Cause
The implementer created the engine tests (step 10) but did not create the worker integration tests (step 11 in the testing strategy section of the plan).

Missing test coverage includes:
- `GET /api/audio/manifest/:characterId` -- manifest response shape, empty manifest, auth check
- `GET /api/audio/clips/:characterId` -- clips with unlock status, category filter, auth check
- `GET /api/audio/bundle-status` -- owned character audio status, empty inventory, auth check
- `GET /assets/audio/*` -- Content-Type for audio files, cache headers, 404 for missing files

## Category -- backend

## Fix
Create `worker/src/__tests__/audio.test.ts` with integration tests for all three audio endpoints plus the audio asset serving path.

- **Size:** Medium (1 new test file, needs audio test fixtures and possibly audio migration in test setup)
- **Suggested approach:** Follow the existing test patterns in `worker/src/__tests__/character.test.ts`. Seed `character_audio` and `character_audio_versions` test data, then test each endpoint's happy path, error cases, and auth requirements. Must also fix the migration issue (see `audio-migration-missing-from-test-schema.md`) before these tests can work.

## Relevant Files
- `worker/src/__tests__/` -- existing test files to follow as patterns
- `worker/src/routes/audio.ts` -- the routes that need tests
- `ops/plans/implement-character-audio-assets.md:1047-1103` -- the test specification from the plan
- Related tickets: `ops/bugs/audio-migration-missing-from-test-schema.md`

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Look for `worker/src/__tests__/audio.test.ts` -- does not exist
2. Run `pnpm test` -- zero audio API endpoint tests execute
3. Expected: integration tests exist and cover all 3 audio endpoints
4. Actual: no worker-level tests for audio

## Escalation
- **Escalated by:** Bug Fixer Agent -- 2026-02-14
- **Reason:** Size is Medium -- requires creating a new test file with audio test fixtures, seeding audio data, and testing 3+ endpoints with multiple scenarios (happy path, error cases, auth). This is not a small fix.
- **Recommendation:** Route to Implementer Agent or Planner Agent to create a plan for the audio integration test file. The migration-missing-from-test-schema bug has been fixed (audio tables are now available in the test DB), so this ticket is unblocked.
- **Blocked on:** Nothing -- prerequisite migration bug is resolved.
