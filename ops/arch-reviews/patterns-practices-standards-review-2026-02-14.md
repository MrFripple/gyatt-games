# Architecture Review: Patterns, Best Practices, and Documentation Standards

> Date: 2026-02-14
> Reviewer: Architect Agent
> Scope: Pattern consistency, best practices, documentation gaps
> Overall Health: Good

## Executive Summary

The codebase demonstrates strong foundational patterns -- the response envelope, security rules, engine/worker separation, and atomic batch strategy are all well-implemented and consistent. However, there are meaningful pattern inconsistencies across route files (error handling wrapping, try/catch usage, response typing), a few best-practice gaps (particularly around the `ErrorCode` union type not matching actual usage, and the engine's `banner.ts` still using bare `JSON.parse`), and several undocumented conventions that exist only in code. This review catalogs every inconsistency found and proposes documentation updates to formalize the conventions that have emerged organically.

## Scorecard

| Dimension | Rating | Notes |
|-----------|--------|-------|
| Pattern Consistency | B | Strong core patterns; inconsistent error wrapping and response typing across routes |
| Best Practices | B+ | Security and atomicity are excellent; minor anti-patterns in a few spots |
| Documentation Standards | B- | Good high-level docs; missing formalization of many code-level conventions |

---

## Part 1: Pattern Consistency Findings

### P1. Inconsistent Error Handling Wrapping Across Routes

**Files affected:**
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/banner.ts` (lines 32, 94) -- whole handler in try/catch
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/character.ts` (lines 36, 121) -- whole handler in try/catch
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/rates.ts` (line 25) -- whole handler in try/catch
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/user.ts` (lines 65, 173) -- daily-login and stats in try/catch; but `GET /me` has NO try/catch
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/inventory.ts` -- NO try/catch on any handler
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/auth.ts` -- NO try/catch on any handler
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/pull.ts` -- try/catch only around the batch, not the whole handler
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/shop.ts` -- try/catch only around specific operations (batch, RevenueCat)

**The inconsistency:** Some routes wrap the entire handler body in try/catch and return `INTERNAL_ERROR` on any unhandled exception. Others rely on the global error handler in `index.ts` (line 128). Both approaches work, but the mix makes it unclear what the intended pattern is.

**Recommendation:** Pick one approach and document it. The global error handler in `index.ts` already catches everything and returns a sanitized error, so the route-level try/catches are technically redundant for read-only endpoints. However, for mutation endpoints (pull, purchase, daily-login), targeted try/catch around the batch operation is genuinely useful because it enables specific error code mapping (CHECK constraint -> INSUFFICIENT_CURRENCY, UNIQUE constraint -> idempotent return). The recommended standard:
- **Read-only GET endpoints:** No try/catch needed -- let the global handler catch unexpected failures.
- **Mutation endpoints:** Try/catch around the D1 batch (or the specific error-prone operation) with specific error mapping. Not around the whole handler.

This would mean removing the outer try/catch from `banner.ts`, `character.ts`, `rates.ts`, and the `GET /stats` handler in `user.ts`.

---

### P2. Inconsistent Response Data Wrapping

**Files affected:** All route files in `/Users/work2021/gyatt-games/zombie/worker/src/routes/`

The `data` field in success responses uses different nesting patterns across endpoints:

| Route | Response Shape | Wrapper Key |
|-------|---------------|-------------|
| `auth.ts` register | `{ ok, data: { user, access_token, refresh_token } }` | Flat |
| `auth.ts` login | `{ ok, data: { user, access_token, refresh_token } }` | Flat |
| `auth.ts` refresh | `{ ok, data: { access_token, refresh_token } }` | Flat |
| `pull.ts` POST | `{ ok, data: { results, currency_balance } }` | Flat |
| `pull.ts` GET history | `{ ok, data: { pulls, total, page, limit } }` | Flat |
| `banner.ts` GET / | `{ ok, data: { banners: [...] } }` | **Wrapped in `banners` key** |
| `banner.ts` GET /:id | `{ ok, data: { banner: {...} } }` | **Wrapped in `banner` key** |
| `inventory.ts` GET / | `{ ok, data: { items, total, page, limit } }` | Flat (items) |
| `inventory.ts` GET /:id | `{ ok, data: { item: {...} } }` | **Wrapped in `item` key** |
| `inventory.ts` PATCH /:id | `{ ok, data: { item: {...} } }` | **Wrapped in `item` key** |
| `character.ts` GET / | `{ ok, data: { characters, total, page, limit } }` | Flat (characters) |
| `character.ts` GET /:id | `{ ok, data: { character: {...} } }` | **Wrapped in `character` key** |
| `user.ts` GET /me | `{ ok, data: { user: {...} } }` | **Wrapped in `user` key** |
| `user.ts` POST /daily-login | `{ ok, data: { reward, streak, currency_balance } }` | Flat |
| `user.ts` GET /stats | `{ ok, data: { total_pulls, legendary_pulls, ... } }` | Flat |
| `shop.ts` GET /packs | `{ ok, data: { packs: [...] } }` | **Wrapped in `packs` key** |
| `shop.ts` POST /purchase | `{ ok, data: { currency_balance, credited } }` | Flat |
| `rates.ts` GET / | `{ ok, data: { banners: [...] } }` | **Wrapped in `banners` key** |

**The pattern that has emerged (but is undocumented):**
- **List endpoints** (`GET /`): Wrap the array in a named key (`banners`, `items`, `characters`, `packs`), alongside pagination fields.
- **Detail endpoints** (`GET /:id`): Wrap the single object in a named key (`banner`, `item`, `character`, `user`).
- **Action endpoints** (`POST /pull`, `POST /daily-login`, `POST /purchase`): Flat -- result fields directly on `data`.

This is a reasonable pattern, but it is not documented anywhere. The `api-types.ts` file defines the response types but CLAUDE.md and worker/CLAUDE.md only show the bare `{ ok: true, data: result }` pattern.

**Recommendation:** Document the response nesting convention in worker/CLAUDE.md under "Response Envelope".

---

### P3. Inconsistent Use of API Response Types from Engine

**Files affected:** All route files

Some routes import and use the response types from `@zombie-gacha/engine` to annotate their response data:
- `auth.ts` (line 79): `const data: RegisterResponse = { ... }`
- `auth.ts` (line 118): `const data: LoginResponse = { ... }`
- `auth.ts` (line 167): `const data: RefreshResponse = { ... }`
- `pull.ts` (line 325): `const responseData: PullResponse = { ... }`
- `rates.ts` (line 39): `const data: GetRatesResponse = { ... }`

But other routes do NOT annotate their response data against the engine types:
- `banner.ts` -- returns inline objects, never references `GetBannersResponse` or `GetBannerDetailResponse`
- `inventory.ts` -- never references `GetInventoryResponse` or `GetInventoryItemResponse`
- `character.ts` -- never references `GetCharactersResponse` or `GetCharacterDetailResponse`
- `user.ts` -- never references `GetUserResponse`, `DailyLoginResponse`, or `UserStatsResponse`
- `shop.ts` -- never references `GetShopPacksResponse` or `ShopPurchaseResponse`

**Why this matters:** The engine response types are the integration contract with the mobile app. Without compile-time checking, a route can drift from its contract and the TypeScript compiler will not catch it. For example, if someone renames a field in `GetBannersResponse`, the compiler will flag the auth routes but NOT the banner routes.

**Recommendation:** Every route should annotate its success response data against the corresponding engine type. Add this to worker/CLAUDE.md as a required pattern.

---

### P4. Inconsistent Pagination Response Shape

**Files affected:**
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/pull.ts` (history): `{ pulls, total, page, limit }`
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/inventory.ts`: `{ items, total, page, limit }`
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/character.ts`: `{ characters, total, page, limit }`

All three use the same shape -- this is consistent. Good. The only variance is the collection key name (`pulls`, `items`, `characters`), which is intentional and appropriate.

However, `banner.ts GET /` returns `{ banners: [...] }` with NO pagination -- it returns all active banners in one response. This is correct because banners are a small set (typically 3-5), but it is undocumented that list endpoints that return "all items" omit pagination.

**Recommendation:** Document: "Paginated endpoints return `{ [items_key], total, page, limit }`. Endpoints that return all items (banners, rates, shop packs) omit pagination fields."

---

### P5. ErrorCode Union Type Does Not Match Actual Usage

**File:** `/Users/work2021/gyatt-games/zombie/packages/engine/src/api-types.ts` (lines 56-66)

The `ErrorCode` type defines:
```
AUTH_REQUIRED | INVALID_INPUT | INSUFFICIENT_CURRENCY | BANNER_EXPIRED |
BANNER_NOT_FOUND | NOT_FOUND | RATE_LIMITED | ALREADY_CLAIMED |
INVALID_RECEIPT | INTERNAL_ERROR
```

But the codebase uses error codes NOT in this union:
- `BANNER_LIMIT_REACHED` in `/Users/work2021/gyatt-games/zombie/worker/src/routes/pull.ts` line 154

And the `ErrorCode` type is never actually used to constrain error responses. Every error response hardcodes the code as a string literal:
```ts
return c.json({ ok: false, error: { code: 'INSUFFICIENT_CURRENCY', message: '...' } }, 400)
```

The `ApiResponse` type defines `error.code` as `string`, not `ErrorCode`:
```ts
// api-types.ts line 53
| { ok: false; error: { code: string; message: string } }
```

So `ErrorCode` is defined but never enforced at the type level.

**Recommendation:**
1. Add `BANNER_LIMIT_REACHED` to the `ErrorCode` union.
2. Change `ApiResponse` to use `ErrorCode` instead of `string` for the code field: `{ code: ErrorCode; message: string }`.
3. This will give compile-time safety that routes only return known error codes, and the mobile app can exhaustively switch on them.

---

### P6. Two Different Approaches to Hono Type Parameters

**Observation (positive):** Every route file consistently uses `new Hono<{ Bindings: Env; Variables: Variables }>()`. This is perfectly consistent. No finding here -- just confirming.

---

### P7. Inconsistent Import Style for Engine Package

**Files affected:** All route files

Some files merge multiple imports from `@zombie-gacha/engine` into separate `type` and value import lines:
```ts
// auth.ts
import type { RegisterResponse, LoginResponse, RefreshResponse } from '@zombie-gacha/engine'
import { TOKEN_EXPIRY } from '@zombie-gacha/engine'
import type { User } from '@zombie-gacha/engine'
```

This creates THREE import lines from the same package, with the type imports split across two lines. Other files use two imports (one type, one value) or just one.

**Recommendation:** Establish a convention: one `import type { ... }` and one `import { ... }` from `@zombie-gacha/engine`, combining all type imports into the first and all value imports into the second. Add to worker/CLAUDE.md.

---

### P8. Inconsistent `c.req.json()` Error Handling

**Files affected:** All routes that parse request bodies

The pattern is consistent (Zod `safeParse` + `formatZodError`), but if `c.req.json()` itself throws (malformed JSON body), it will throw an unhandled error caught only by the global error handler. Routes do `await c.req.json()` inside `safeParse`, which means a malformed body (not valid JSON) will throw before Zod sees it.

**Files affected:**
- `auth.ts` lines 45, 88, 127
- `pull.ts` line 104
- `shop.ts` line 201
- `inventory.ts` line 214

Each does: `const parsed = Schema.safeParse(await c.req.json())`

If the body is not valid JSON (e.g., empty body, binary data), `c.req.json()` throws a `SyntaxError` that is caught by the global error handler and returned as `INTERNAL_ERROR` (500). This is arguably the wrong status code -- it should be 400.

**Recommendation:** Wrap `c.req.json()` in a try/catch or use a helper function:
```ts
async function parseJsonBody(c: Context): Promise<unknown | null> {
  try { return await c.req.json() } catch { return null }
}
```
Then feed the result to Zod. If null, return 400 INVALID_INPUT. This could be a reusable utility in `lib/validation.ts`. Document in worker/CLAUDE.md.

---

## Part 2: Best Practice Findings

### B1. Engine `banner.ts` Uses Bare `JSON.parse` (Violates SECURITY.md Rule)

**File:** `/Users/work2021/gyatt-games/zombie/packages/engine/src/banner.ts` line 58

```ts
featuredIds = JSON.parse(banner.featured_character_ids)
```

While this is wrapped in a try/catch with a fallback (so it does not crash), SECURITY.md states:
> "Never use bare JSON.parse() on data from D1 or external sources."

The engine's `getBannerPool` function has a try/catch around it, but this does not match the stated convention. The worker's pull route correctly uses `safeParseJson()` instead.

The engine comment at lines 44-48 documents that the worker reimplements this with `safeParseJson`, so the engine version is only used by tests and the mobile app. Still, it sets a bad example.

**Recommendation:** Replace `JSON.parse` with a try/catch-and-fallback pattern in `banner.ts`, or import/reimplement `safeParseJson` in the engine package (since the engine has no dependency on the worker's `validation.ts`).

---

### B2. `Math.random()` in Rate Limiter Cleanup (Minor)

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/middleware/rate-limit.ts` line 98

```ts
if (Math.random() < 0.01) {
```

SECURITY.md says "NEVER use Math.random() for game logic." This is NOT game logic -- it is a probabilistic cleanup trigger for rate limit table hygiene. Using `Math.random()` here is completely appropriate. However, it is the only `Math.random()` call in the entire worker codebase, which may trip automated security scans or confuse future auditors.

**Recommendation:** Add an inline comment: `// Math.random is fine here — this is NOT game logic, just cleanup probability`. This prevents false positives in security audits.

---

### B3. Rate Limiter Uses Two Sequential D1 Queries Instead of One

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/middleware/rate-limit.ts` lines 62-71

The rate limiter does:
1. `INSERT ... ON CONFLICT DO UPDATE SET count = count + 1` (upsert + increment)
2. `SELECT count FROM rate_limits WHERE ...` (read back)

The count could be read from the first query's result using D1's `RETURNING` clause (if supported) or by using `INSERT ... RETURNING count`. Alternatively, the pattern could use a single statement: `INSERT ... ON CONFLICT DO UPDATE SET count = count + 1 RETURNING count`.

However, D1's support for `RETURNING` is unclear, and the current approach works correctly. The extra read is a minimal overhead since it hits the same row that was just written (likely still in SQLite's page cache).

**Recommendation:** No change needed. This is a minor optimization opportunity, not a bug.

---

### B4. `ApiResponse` Type Used Only in Global Error Handler

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/index.ts` line 130

The `ApiResponse` type from the engine is imported and used exactly once -- in the global error handler. No route handler actually uses `ApiResponse<T>` to type its return value. All routes return `c.json(...)` without type annotations on the response.

**Recommendation:** This ties into P3 above. Routes should annotate responses to catch contract drift. At minimum, consider adding a helper function:
```ts
function ok<T>(c: Context, data: T, status = 200) {
  return c.json({ ok: true, data } as const, status)
}
function err(c: Context, code: ErrorCode, message: string, status: number) {
  return c.json({ ok: false, error: { code, message } } as const, status)
}
```
This would centralize the envelope construction and could enforce the ErrorCode type.

---

### B5. Duplicate SHA-256 Hashing Implementations

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/auth.ts` lines 38-42 (`hashRefreshToken`)
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/shop.ts` lines 95-99 (`hashReceipt`)

Both functions do the exact same thing: SHA-256 hash a string, return hex. They are independently implemented in two different route files.

**Recommendation:** Extract a shared `sha256Hex(input: string): Promise<string>` function into `lib/validation.ts` (or a new `lib/crypto.ts`) and import it in both files.

---

### B6. Hex Encoding Implemented Three Times

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/lib/password.ts` line 22 (`bufToHex`)
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/auth.ts` line 34 (inline in `generateRefreshToken`)
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/shop.ts` line 98 (inline in `hashReceipt`)
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/auth.ts` line 41 (inline in `hashRefreshToken`)

The same `Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, '0')).join('')` pattern appears in 4 places.

**Recommendation:** Export `bufToHex` from `lib/password.ts` (or move to a shared `lib/crypto.ts`) and reuse it.

---

### B7. `canAfford` Function Exists in Engine But Is Not Used by Worker

**File:** `/Users/work2021/gyatt-games/zombie/packages/engine/src/currency.ts` lines 20-22

The engine exports `canAfford(balance, cost)` which returns `balance >= cost`. The worker's pull route does `if (balance < cost)` inline (pull.ts line 190). The `currency.ts` file even has a comment acknowledging this (lines 17-19).

This is defensible (the inline check is trivial and adding an import for a single comparison is arguably over-abstraction). However, it represents a philosophical inconsistency: the engine exports `calculatePullCost` (which IS imported by the worker), but not `canAfford` (which is not).

**Recommendation:** This is a judgment call. Either remove `canAfford` from the engine (it adds no value if nobody uses it) or import it in the worker for consistency. Leaning toward keeping it for the mobile app's benefit (the `@see` comment says the worker made a deliberate choice).

---

### B8. `VALID_RARITIES`, `VALID_ELEMENTS`, `VALID_CLASSES` Defined in Multiple Files

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/inventory.ts` line 82: `const VALID_RARITIES = new Set<string>(RARITY_ORDER)`
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/character.ts` line 28: `const VALID_RARITIES = new Set<string>(RARITY_ORDER)`
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/character.ts` lines 29-30: `VALID_ELEMENTS`, `VALID_CLASSES` hardcoded

`VALID_RARITIES` is derived from `RARITY_ORDER` in two places. `VALID_ELEMENTS` and `VALID_CLASSES` are hardcoded strings in `character.ts` that should ideally be derived from the engine's `Element` and `CharacterClass` types.

**Recommendation:** Create shared validation sets in `lib/validation.ts`:
```ts
export const VALID_RARITIES = new Set<string>(RARITY_ORDER)
export const VALID_ELEMENTS = new Set<string>(['decay', 'frost', 'flame', 'shadow', 'holy'])
export const VALID_CLASSES = new Set<string>(['tank', 'dps', 'support', 'healer'])
```
Import in both route files. Better yet, export these from the engine's `constants.ts` as `ELEMENT_VALUES` and `CLASS_VALUES` so they stay in sync with the types.

---

## Part 3: Documentation Gaps

### D1. Missing Convention: Route Handler Error Wrapping Strategy

**Where to add:** `worker/CLAUDE.md` under "Critical Patterns"

**Proposed text:**
```markdown
### 7. Error Handling Strategy (route vs. global)

- **Read-only GET endpoints**: Do NOT wrap in try/catch. The global error handler
  in `index.ts` catches unhandled exceptions and returns a sanitized INTERNAL_ERROR.
  Route-level try/catch on pure reads is redundant.

- **Mutation endpoints** (POST, PATCH, DELETE with D1 writes): Wrap the `batch()`
  call in try/catch to handle specific D1 constraint failures:
  - CHECK constraint failure -> domain-specific error code (e.g., INSUFFICIENT_CURRENCY)
  - UNIQUE constraint failure -> idempotent return or conflict response
  - Other D1 errors -> log internally, return INTERNAL_ERROR
```

---

### D2. Missing Convention: Response Data Nesting

**Where to add:** `worker/CLAUDE.md` and `CLAUDE.md` (root), under the Response Format section

**Proposed text:**
```markdown
### Response Data Nesting

- **List endpoints (GET /)**: `{ ok: true, data: { [plural_noun]: T[], total, page, limit } }`
  Example: `{ ok: true, data: { banners: [...], total: 5, page: 1, limit: 20 } }`
  Endpoints returning small fixed sets (banners, rates, packs) omit pagination fields.

- **Detail endpoints (GET /:id)**: `{ ok: true, data: { [singular_noun]: T } }`
  Example: `{ ok: true, data: { banner: {...} } }`

- **Action endpoints (POST)**: `{ ok: true, data: { ...result_fields } }`
  Example: `{ ok: true, data: { results: [...], currency_balance: {...} } }`
```

---

### D3. Missing Convention: Engine Type Annotations on Route Responses

**Where to add:** `worker/CLAUDE.md` under "Adding a New Route" (step 3 addendum)

**Proposed text:**
```markdown
### Type-Safe Responses

Every route handler SHOULD annotate its response data against the corresponding
engine type from `api-types.ts`. This ensures the route's actual response matches
the contract the mobile app consumes.

```ts
import type { GetBannersResponse } from '@zombie-gacha/engine'
const data: GetBannersResponse = { banners: result }
return c.json({ ok: true, data })
```

If you skip this, the response can drift from the contract without a compile error.
```

---

### D4. Missing Convention: Import Ordering from Engine Package

**Where to add:** `worker/CLAUDE.md` under "Critical Patterns" (new section)

**Proposed text:**
```markdown
### Import Style from @zombie-gacha/engine

Use exactly two imports — one for types, one for values:

```ts
import type { Banner, Character, PityCounter } from '@zombie-gacha/engine'
import { DEFAULT_PULL_RATES, calculatePullCost } from '@zombie-gacha/engine'
```

Do not split type imports across multiple lines.
```

---

### D5. Missing Convention: Request Body JSON Parsing Safety

**Where to add:** `worker/CLAUDE.md` and `SECURITY.md`

Neither document mentions that `c.req.json()` can throw on malformed bodies. The Zod validation pattern shown in docs assumes the JSON parse always succeeds.

**Proposed text (for SECURITY.md, add under "Input Validation" section):**
```markdown
### JSON Body Parsing

`c.req.json()` throws if the request body is not valid JSON. All endpoints
that call `c.req.json()` should wrap it in a try/catch, or use a shared helper
that returns null for malformed bodies so Zod can process it as an empty object:

```ts
let body: unknown
try { body = await c.req.json() } catch { body = {} }
const parsed = schema.safeParse(body)
```
```

---

### D6. Missing from ErrorCode Documentation

**Where to add:** `CLAUDE.md` (root) and `worker/CLAUDE.md` both list error codes:

Root CLAUDE.md (line 112):
```
AUTH_REQUIRED, INVALID_INPUT, INSUFFICIENT_CURRENCY, BANNER_EXPIRED, NOT_FOUND, RATE_LIMITED
```

Worker CLAUDE.md (line 127):
```
AUTH_REQUIRED, INVALID_INPUT, INSUFFICIENT_CURRENCY, BANNER_EXPIRED, BANNER_NOT_FOUND, NOT_FOUND, ALREADY_CLAIMED, RATE_LIMITED, INTERNAL_ERROR
```

Engine api-types.ts ErrorCode union (lines 56-66):
```
AUTH_REQUIRED, INVALID_INPUT, INSUFFICIENT_CURRENCY, BANNER_EXPIRED, BANNER_NOT_FOUND, NOT_FOUND, RATE_LIMITED, ALREADY_CLAIMED, INVALID_RECEIPT, INTERNAL_ERROR
```

**Discrepancies:**
1. Root CLAUDE.md is missing: `BANNER_NOT_FOUND`, `ALREADY_CLAIMED`, `RATE_LIMITED` (present in worker), `INVALID_RECEIPT`, `INTERNAL_ERROR`
2. All three are missing: `BANNER_LIMIT_REACHED` (used in pull.ts but not in any docs or type)
3. Root CLAUDE.md lists `RATE_LIMITED` but omits many others -- it is incomplete

**Recommendation:** Make the `ErrorCode` type in `api-types.ts` the single source of truth. Add `BANNER_LIMIT_REACHED`. Update both CLAUDE.md files to say "See `ErrorCode` type in `packages/engine/src/api-types.ts` for the complete list" rather than maintaining duplicate lists.

---

### D7. Missing Convention: Shared Crypto Utilities

**Where to add:** `worker/CLAUDE.md` file map for `src/lib/`

The file map lists `validation.ts`, `jwt.ts`, `password.ts`, `db.ts`, `featured-characters.ts`, `mappers.ts` -- but SHA-256 hashing and hex encoding are implemented ad-hoc in route files. There should be a documented home for shared crypto utilities.

**Recommendation:** After extracting `sha256Hex` and `bufToHex` (see B5/B6), add to the file map:
```markdown
| `crypto.ts` | `sha256Hex()`, `bufToHex()` | Auth refresh token hashing, shop receipt hashing |
```

Or add them to `validation.ts` since it already contains `secureRandom()`.

---

### D8. Missing Convention: `@flow` Tag Requirements for New Files

**Where to add:** `worker/CLAUDE.md`

The root `CLAUDE.md` documents the `@flow` annotation convention, but `worker/CLAUDE.md` does not mention it. Every source file in the worker already has `@flow` tags (consistent and complete), but the worker-level agent guide does not tell developers to add them.

**Recommendation:** Add to worker/CLAUDE.md under "Adding a New Route":
```markdown
7. Add `@flow` tags to the file-level JSDoc comment (see root CLAUDE.md for convention)
```

---

### D9. Missing Convention: When to Use `db.batch()` vs `execute()`

**Where to add:** `worker/CLAUDE.md` under "Critical Patterns" section 2

The current docs say "use batch for atomic multi-statement operations" but do not address when `execute()` is acceptable. The codebase uses `execute()` in several places:
- `auth.ts` line 149: `execute(db, 'DELETE FROM refresh_tokens WHERE id = ?', ...)` (for expired token cleanup)
- `inventory.ts` line 228: `execute(db, 'UPDATE inventory SET is_favorite = ? ...')`
- `pull.ts` line 401: `execute(db, "DELETE FROM idempotency_keys ...")` (fire-and-forget cleanup)

**Proposed text:**
```markdown
### When to use execute() vs batch()

- **batch()**: Any operation where two or more statements must succeed or fail together.
  Currency changes, token rotation, pull recording -- always batch.

- **execute()**: Single-statement operations where partial failure is acceptable.
  Updating a single column (favorite toggle), fire-and-forget cleanup (expired keys),
  non-critical reads. If the execute fails, the request should still return a
  meaningful response (not crash).
```

---

### D10. Missing: HTTP Status Code Convention

**Where to add:** `worker/CLAUDE.md` (new section)

The codebase uses HTTP status codes consistently, but the convention is undocumented:

| Status | When Used |
|--------|-----------|
| 200 | Successful read or successful mutation |
| 201 | Successful resource creation (register only) |
| 400 | Validation errors, domain errors (insufficient currency, banner expired) |
| 401 | Auth failures (missing/invalid/expired token, wrong password) |
| 404 | Resource not found (banner, character, user, inventory item) |
| 409 | Conflict (duplicate username, already claimed, concurrent race) |
| 429 | Rate limited |
| 500 | Internal errors (suppressed D1 errors, missing config) |

**Recommendation:** Document this table in worker/CLAUDE.md. Note that 409 is used for both "resource already exists" (register duplicate) and "concurrent conflict" (CHECK constraint race) -- this is standard REST practice.

---

## Tech Debt Inventory

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| ErrorCode not enforced in ApiResponse | M | S | Mobile app cannot exhaustively switch on error codes |
| Duplicate SHA-256 / hex implementations (B5, B6) | L | S | Maintainability -- changes must be made in 4 places |
| Missing try/catch on c.req.json() (P8) | M | S | Malformed JSON returns 500 instead of 400 |
| Engine banner.ts uses bare JSON.parse (B1) | L | S | Sets bad example; violates stated SECURITY.md rule |
| VALID_RARITIES/ELEMENTS/CLASSES duplicated (B8) | L | S | Can drift if new elements/classes are added |
| Root CLAUDE.md error codes list is stale (D6) | M | S | New developers get wrong info |
| Route response types not checked against engine (P3) | M | M | Contract drift risk between worker and mobile |
| Inconsistent try/catch wrapping (P1) | L | M | Confusing for new developers; no runtime impact |
| Shop packs hardcoded (TODO on shop.ts:162) | M | M | Blocks content-driven shop configuration |

## Strengths (What Is Done Well)

1. **Atomic batch pattern is rigorously applied.** Every currency mutation uses `db.batch()`. The idempotency key is claimed inside the batch. The CHECK constraint is used as a concurrency guard. This is textbook correct.

2. **Security rules are followed consistently.** `secureRandom()` is used for all game logic. `safeParseJson()` is used for all D1 JSON parsing in the worker. Passwords use PBKDF2 with constant-time comparison. Refresh tokens are hashed before storage. CORS is environment-configured.

3. **Response envelope is consistent.** Every single response across all routes uses the `{ ok: true, data }` / `{ ok: false, error: { code, message } }` envelope with zero exceptions.

4. **Engine/worker separation is clean.** Engine files have zero I/O. The `rng` parameter is required with no default. The worker passes `secureRandom`. This pattern is exactly right.

5. **Test infrastructure is solid.** The `helpers.ts` and `fixtures.ts` provide clean abstractions (`registerUser`, `expectOk`, `expectError`, `seedUser`, `seedBanner`). Tests use the full middleware chain via `SELF.fetch`. Every route has integration tests.

6. **`@flow` annotations are comprehensive.** Every source file has flow tags. The coverage is thorough and consistent.

7. **Code comments explain WHY, not just WHAT.** The pull route has extensive inline documentation explaining atomicity guarantees, batch statement ordering, and error case handling. This is exceptional for AI-agent maintainability.

8. **Shared patterns are extracted well.** The `mappers.ts` file for JOIN row reshaping, `featured-characters.ts` for N+1 prevention, and `validation.ts` for shared concerns show good code reuse instincts.

---

## Action Items

### For Implementer Agent

1. **Add `BANNER_LIMIT_REACHED` to `ErrorCode` union** in `/Users/work2021/gyatt-games/zombie/packages/engine/src/api-types.ts` line 66. Change `error.code` type from `string` to `ErrorCode` in the `ApiResponse` type (line 53).

2. **Extract `sha256Hex()` and `bufToHex()`** into `/Users/work2021/gyatt-games/zombie/worker/src/lib/validation.ts` (or a new `lib/crypto.ts`). Update `auth.ts` and `shop.ts` to import from the shared location.

3. **Add safe JSON body parsing helper** to `/Users/work2021/gyatt-games/zombie/worker/src/lib/validation.ts`:
   ```ts
   export async function parseJsonBody(c: { req: { json(): Promise<unknown> } }): Promise<unknown> {
     try { return await c.req.json() } catch { return {} }
   }
   ```
   Update all routes that call `c.req.json()` to use this helper.

4. **Add response type annotations** to banner, inventory, character, user, and shop routes. Import the corresponding response types from `@zombie-gacha/engine` and annotate the `data` object.

5. **Extract `VALID_RARITIES`, `VALID_ELEMENTS`, `VALID_CLASSES`** to a single shared location (either `lib/validation.ts` or engine `constants.ts`).

6. **Replace bare `JSON.parse` in engine `banner.ts`** (line 58) with a try/catch-and-fallback that matches the pattern used elsewhere.

7. **Add an inline comment** to `rate-limit.ts` line 98 clarifying that `Math.random()` here is intentional and not game logic.

### For Human Decision

1. **Error wrapping strategy (P1):** Should we standardize on "no try/catch for GET routes" and "targeted try/catch around batch() for mutation routes"? Or keep the current mixed approach? The recommendation is to standardize, but this is a convention change affecting 6 files.

2. **Response helper functions (B4):** Should we create `ok()` and `err()` helper functions that enforce types and centralize envelope construction? This would be a moderate refactor across all routes but would permanently prevent contract drift. Alternatively, the lighter approach (just type annotations on response data) may be sufficient.

### Documentation Updates Needed

All documentation changes are detailed in the D1-D10 findings above. In priority order:

1. **D6**: Sync error codes across CLAUDE.md, worker/CLAUDE.md, and api-types.ts (stale docs cause confusion)
2. **D2**: Document response data nesting convention (mobile developers need to know the pattern)
3. **D10**: Document HTTP status code convention (new developers need this reference)
4. **D1**: Document error handling wrapping strategy (prevents inconsistency from growing)
5. **D5**: Document JSON body parsing safety (security-relevant gap)
6. **D3**: Document engine type annotation requirement (prevents contract drift)
7. **D9**: Document execute() vs batch() decision criteria
8. **D4**: Document import ordering convention (code style consistency)
9. **D8**: Add @flow tag requirement to worker/CLAUDE.md
10. **D7**: Document shared crypto utility location after extraction
