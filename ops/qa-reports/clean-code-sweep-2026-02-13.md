# Clean Code Sweep Report

> Date: 2026-02-13
> Scope: Full codebase sweep — `zombie/worker/`, `zombie/packages/engine/`, `zombie/tools/`

## Summary
- **Files scanned:** 39 TypeScript source files (16 worker, 17 engine including tests, 6 tools)
- **Trivial issues found:** 2
- **Tickets filed:** 9
- **Overall code health:** **Good** — the codebase follows conventions consistently with only a handful of violations. Architecture is clean, concerns are well-separated, and security patterns are applied correctly throughout.

## Trivial Fixes Needed
- `worker/src/routes/pull.ts:28` — unused `execute` import (remove from import)
- `worker/src/routes/shop.ts:81` — unused `body` variable (prefix with `_`)

## Tickets Filed

| Ticket | Category | Title |
|--------|----------|-------|
| `inventory-patch-missing-zod-validation.md` | convention | Inventory PATCH uses raw c.req.json() without Zod |
| `bare-json-parse-engine-banner.md` | convention | Bare JSON.parse() in engine banner.ts |
| `shop-schema-type-mismatch.md` | convention | ShopPurchaseSchema fields don't match API type |
| `dead-code-mock-data.md` | dead-code | mock-data.ts exports entirely unused (193 lines) |
| `dead-code-r2-helpers.md` | dead-code | R2 helper functions entirely unused (41 lines) |
| `duplicate-fetch-featured-characters.md` | duplicate | Duplicate featured character fetch logic in banner + rates routes |
| `duplicate-pagination-constants.md` | duplicate | Duplicate pagination constants in engine and worker |
| `unused-engine-exports.md` | dead-code | Several engine exports unused outside tests |
| `shop-todo-comments-untracked.md` | best-practice | TODO comments in shop routes not tracked as tickets |

## Observations

### Positive patterns

1. **Security conventions followed rigorously.** All gacha randomness uses `secureRandom()`. No `Math.random()` in worker or engine. Engine's `rng` parameter has no default, forcing callers to be explicit.

2. **Atomicity is excellent.** Every currency operation uses `db.batch()`. Pull route's batch design is well-thought-out with idempotency key claimed first as synchronization point.

3. **Zod validation is consistent** across all endpoints except the inventory PATCH.

4. **Code comments are outstanding.** Every file has header docs, route handlers have detailed JSDoc blocks.

5. **Engine test coverage is solid.** All 6 engine modules have test files with thorough edge case coverage.

6. **`safeParseJson` pattern consistently used** in worker routes for D1 data parsing.

7. **Response format is consistent** across all routes: `{ ok: true, data: T }` / `{ ok: false, error: { code, message } }`.

### Areas for attention

1. **Shop routes are stubs.** Schema/type mismatch should be fixed before mobile integration.

2. **mock-data.ts is dead weight.** All routes now use real D1 queries.

3. **Engine exports more than consumed.** Mobile app will use many, but changes to "unused" exports could unexpectedly break builds.

4. **No worker-level tests.** Engine has comprehensive vitest coverage but Hono routes have zero test files.
