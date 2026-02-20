# Clean Code Sweep Report v2 — 2026-02-13

## Summary

- **Files scanned:** 39 TypeScript source files (17 worker/src, 16 engine/src, 6 tools)
- **Trivial issues found:** 1
- **New tickets filed:** 3
- **Previously-filed tickets now resolved:** 2
- **Overall code health:** **Good**

---

## Trivial Fix: Fragmented imports in auth.ts

**File:** `zombie/worker/src/routes/auth.ts`

Lines 20 and 25 both import from `@zombie-gacha/engine` but are separated by unrelated imports. The `User` type import on line 25 should be merged into line 20.

**Before:**
```ts
import type { RegisterResponse, LoginResponse, RefreshResponse } from '@zombie-gacha/engine'
import { TOKEN_EXPIRY } from '@zombie-gacha/engine'
import { hashPassword, verifyPassword } from '../lib/password'
import { signJwt } from '../lib/jwt'
import { queryOne, execute, batch, generateId } from '../lib/db'
import type { User } from '@zombie-gacha/engine'
```

**After:**
```ts
import type { RegisterResponse, LoginResponse, RefreshResponse, User } from '@zombie-gacha/engine'
import { TOKEN_EXPIRY } from '@zombie-gacha/engine'
import { hashPassword, verifyPassword } from '../lib/password'
import { signJwt } from '../lib/jwt'
import { queryOne, execute, batch, generateId } from '../lib/db'
```

---

## New Tickets Filed

### 1. Duplicate c_-prefixed character row type definitions
**Ticket:** `ops/bugs/low-duplicate-character-row-type-definitions.md`
**Severity:** Low

Three separate interfaces duplicate the same 11 `c_`-prefixed character column fields:
1. `worker/src/lib/mappers.ts:19-31` — `CharacterRow` (canonical, exported)
2. `worker/src/routes/pull.ts:426-447` — `PullHistoryRow` redeclares all 11 c_ fields inline
3. `worker/src/routes/inventory.ts:56-75` — `InventoryRow` redeclares all 11 c_ fields inline

**Fix:** Use `interface PullHistoryRow extends CharacterRow { ... }`. Size: Small.

### 2. Missing dependencies in tools/package.json
**Ticket:** `ops/bugs/low-tools-missing-dependencies-sharp-transformers.md`
**Severity:** Low

`tools/process-art.ts` imports `sharp` and `@huggingface/transformers` — neither declared in `tools/package.json`.

**Fix:** Add both to dependencies. Size: Small.

### 3. Stale worker/CLAUDE.md file map
**Ticket:** `ops/bugs/low-worker-claude-md-stale-file-map.md`
**Severity:** Low

- References deleted files `r2.ts` and `mock-data.ts`
- Auth column says "No" for banner.ts and "Optional" for character.ts — both actually use `authGuard`
- Missing entries for `featured-characters.ts` and `rate-limit.ts`

**Fix:** Update the CLAUDE.md file map. Size: Small.

---

## Previously-Filed Tickets Now Resolved

1. **`low-types-ws-in-wrong-deps.md`** — `@types/ws` is now correctly in `devDependencies`. Move to `resolved/`.
2. **`low-zod-version-conflict-tools-vs-worker.md`** — Both packages now use `"zod": "^4.3.6"`. Move to `resolved/`.

---

## v1 Sweep Correction

The v1 sweep incorrectly flagged `execute` as unused in `pull.ts:34`. It IS used on line 393 for opportunistic idempotency key cleanup:

```ts
execute(db, "DELETE FROM idempotency_keys WHERE key IN (SELECT key FROM idempotency_keys WHERE expires_at < datetime('now') LIMIT 100)").catch(() => {})
```

---

## Convention Compliance (all passing)

| Convention | Status |
|---|---|
| Response format `{ ok, data }` / `{ ok, error }` | All 8 route files comply |
| Engine functions are pure (no I/O) | All 6 engine modules comply |
| Zod validation on all mutable endpoints | All endpoints validated |
| `safeParseJson` instead of bare `JSON.parse` | All worker routes comply |
| `secureRandom()` for game logic | All gacha code complies |
| `db.batch()` for atomic operations | All multi-step mutations use batch |
| `authGuard` on protected routes | All protected routes guarded |
| `.bind()` parameterization on D1 queries | All queries parameterized |
| No hardcoded secrets | None found |
| `Math.random()` in game logic | None found (rate-limit.ts:98 is for cleanup, not game logic) |

---

## Positive Observations

1. Codebase is in excellent shape overall. Security conventions rigorously followed.
2. Previous sweep tickets largely addressed — dead code removed, duplicate logic extracted, Zod validation added.
3. Worker test coverage went from zero (v1) to comprehensive (13 test files, 162 tests, 160 passing).
4. Engine test suite remains perfect (82/82 passing).
5. Code comments and JSDoc annotations thorough throughout.
6. The 2 failing worker tests (`character.test.ts` rarity filter, `rates.test.ts` featured rarity) are test expectation mismatches with seed data, not source code issues.
