# Clean Code Sweep Report

> Date: 2026-02-14
> Scope: Full sweep with focus on recently-added audio system files

## Summary
- **Files scanned:** 35 (all worker/src/*.ts, all packages/engine/src/*.ts)
- **Trivial issues fixed:** 1
- **Tickets filed:** 1
- **Overall code health:** Good

## Trivial Fixes Applied
- `zombie/packages/engine/src/api-types.ts` -- added missing `BANNER_LIMIT_REACHED` to `ErrorCode` union type. The pull route (`worker/src/routes/pull.ts:154`) uses this error code and it appears in `zombie/CLAUDE.md`'s error code list, but it was omitted from the TypeScript type definition.

## Tickets Filed
| Ticket | Category | Title |
|--------|----------|-------|
| `ops/bugs/bare-json-parse-in-engine-banner.md` | code-quality | Bare JSON.parse in engine getBannerPool function |

## Findings by Category

### Dead Code
**None found in audio system files.** All exports are used:
- `audio.ts` engine functions (`filterUnlockedClips`, `filterClipsByCategory`, `calculateBundleSize`, `getCategoriesForContext`, `SUMMON_PRELOAD_CATEGORIES`, `BATTLE_PRELOAD_CATEGORIES`) are tested in `audio.test.ts` and exported via `index.ts` for mobile app consumption. The worker does not use them (it uses SQL-level filtering instead), which is the correct architecture.
- `AudioClip`, `AudioCategory`, `CharacterAudioManifest` types are all referenced by `api-types.ts` response types and by worker route code.
- `AudioCategorySchema` in `validation.ts` is used by `routes/audio.ts`.
- All worker route imports are used.
- The `ErrorCode` type is exported but never imported anywhere (worker, mobile, or web). It serves as a documentation/contract type. Not flagged as dead code since it has documentation value.

### Duplicate Code
**No actionable duplicates found.** Observations:
- The "character exists" check pattern (SELECT id FROM characters WHERE id = ?) appears twice in `routes/audio.ts` (manifest and clips endpoints). This is the standard pattern used across all route files -- each endpoint validates its own resources independently. Not worth extracting.
- The error response shape `{ ok: false, error: { code, message } }` is repeated in every route handler. This is intentional (no shared error-throwing middleware) and follows the documented convention.
- `safeParseJson(banner.rates_json ?? '', DEFAULT_PULL_RATES)` appears in `pull.ts`, `banner.ts`, and `rates.ts`. This is a valid candidate for extraction to a `parseBannerRates()` helper in `featured-characters.ts` or a new `banner-helpers.ts`, but the duplication is minor (3 occurrences, one-liner) and each call site uses it slightly differently.

### Convention Violations
**Audio system files follow all conventions correctly:**
- Response format: All three audio endpoints use the standard `{ ok: true, data: T }` / `{ ok: false, error: { code, message } }` envelope.
- Auth: `authGuard` middleware is applied globally to all audio routes via `audioRoutes.use('*', authGuard)`.
- Input validation: The category query param is validated via `AudioCategorySchema` (Zod enum). The `characterId` path param is validated via the character existence check.
- Error handling: All three endpoints have try/catch blocks that log errors internally and return generic `INTERNAL_ERROR` responses. No raw D1 errors are re-thrown.
- D1 queries: All use `.bind()` parameterization. No string concatenation in SQL.
- Engine purity: `packages/engine/src/audio.ts` contains only pure functions -- no I/O, no DB, no HTTP.
- `@flow` annotations: Present on all new/modified files (`audio.ts` route, `audio.ts` engine, `types.ts`, `api-types.ts`, `index.ts`, `character.ts`).

**One convention issue found outside audio files:**
- `packages/engine/src/banner.ts:58`: Uses bare `JSON.parse()` with a try/catch fallback. Functionally safe but inconsistent with the `safeParseJson()` convention. Ticket filed.

### Best Practice Issues
**No issues found.** The audio system code is well-structured:
- All functions are under 50 lines.
- No deeply nested conditionals.
- Clear early returns for 404 cases.
- Good JSDoc comments on route handlers.
- The `index.ts` asset serving changes (audio content-type detection + aggressive caching for audio files) are clean and well-commented.
- The `character.ts` audio summary addition uses a single JOIN query rather than a separate query, which is efficient.

### Dependency Hygiene
**No issues.** The audio system required no new dependencies. All existing dependencies are used.

## Observations

**Positive patterns:**
- The audio system implementation is clean, well-documented, and follows all established conventions. The separation between engine (pure functions for mobile) and worker (SQL-based filtering for API) is correct.
- The worker's `character.ts` addition (audio summary in character detail) is implemented efficiently as a LEFT JOIN rather than a separate query.
- The `index.ts` R2 asset serving changes correctly handle audio content types and use appropriate cache headers (immutable for audio, 1-day for images).
- The `AudioCategorySchema` Zod enum in `validation.ts` keeps the category validation DRY and centralized.
- Test coverage for the engine audio functions is thorough (8 test cases covering all functions and edge cases).

**Areas to watch:**
- The `ErrorCode` type in `api-types.ts` is not actually referenced by any consumer. If it's meant to be the contract for mobile error handling, the mobile API client should import and use it. Otherwise it will drift from the actual error codes used by routes (as demonstrated by the missing `BANNER_LIMIT_REACHED`).
- The `getBannerPool` function in `packages/engine/src/banner.ts` is documented as intentionally NOT used by the worker (which prefers SQL-level filtering). It exists for the mobile app or future consumers. If no consumer ever uses it, it should be removed.
