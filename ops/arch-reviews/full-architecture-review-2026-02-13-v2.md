# Architecture Review: Full Codebase (v2 -- Comprehensive)

> Date: 2026-02-13
> Reviewer: Architect Agent (Opus 4.6)
> Overall Health: **Good**

## Executive Summary

The Zombie Gacha backend is well-architected for its stage of development. The engine/worker separation is clean and rigorously enforced: all game logic in `packages/engine/` is pure (zero I/O), with the required `rng` parameter and no default value making it impossible to accidentally use `Math.random()` in production. The pull system -- the most critical path in a gacha game -- demonstrates correct atomicity via D1 batch, cryptographic RNG, idempotency protection (UNIQUE constraint as the synchronization point), and CHECK constraints as the final guard against negative currency balances. The API follows a consistent `{ ok, data } / { ok, error }` envelope with Zod validation on all mutable endpoints. Rate limiting is deployed across all route groups. Three issues require attention before production: (1) a TOCTOU vulnerability in the daily-login route allows concurrent double-claiming, (2) the shop/purchase endpoint is a hardcoded stub blocking all revenue, and (3) two test assertions have drifted from seed data. Approximately 57 open bug tickets exist across backend and mobile workstreams. The codebase passes TypeScript strict-mode compilation cleanly.

## Scorecard

| Dimension | Rating | Notes |
|-----------|--------|-------|
| Architecture Patterns | **A** | Exemplary engine/worker split; thin routes; correct middleware chain |
| Data Architecture | **A-** | Well-normalized, CHECK constraints, good index coverage; FK pragma not enforced at runtime |
| API Design | **A-** | Consistent envelope, proper pagination, typed contracts; banner/character routes over-restricted |
| Security | **B+** | Crypto RNG enforced, atomic operations, idempotency; daily-login TOCTOU, Math.random in rate limiter |
| Scalability | **B** | Solid for launch (10-50k DAU); pulls table and D1 rate limiter are first bottlenecks |
| Code Organization | **A** | Logical file structure, shared mappers, @flow annotations, workspace boundaries respected |
| Tech Debt | **B+** | Shop stub is biggest item; low TODO count; 2 test failures; good documentation ratio |
| Integration & DevEx | **A-** | Strong type sharing via engine; good test infrastructure; 160/162 tests passing |

---

## Findings

### Critical Issues (must fix before launch)

#### C1. Daily Login TOCTOU Vulnerability (Concurrent Double-Claim)

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/user.ts` lines 61-161

The daily-login route reads `last_login_date` via a SELECT (line 74), checks if already claimed using the engine's `isAlreadyClaimed()` function (line 87), then performs the reward grant in a separate D1 batch (line 131). There is a time-of-check-to-time-of-use gap between the SELECT and the UPDATE. Two concurrent requests from the same user can both pass the `isAlreadyClaimed` check and both execute the reward batch, doubling the daily reward.

This is a real exploit vector: a malicious client can send two simultaneous POST requests to `/api/user/daily-login` and receive 2x currency.

Compare this with the pull route, which correctly guards against the same pattern by inserting the idempotency key inside the atomic batch (the UNIQUE constraint is the synchronization point). The daily-login route has no equivalent guard.

**Recommended fix:** Add a WHERE clause to the UPDATE statement that re-checks the date atomically:

```sql
UPDATE users
SET daily_login_streak = ?,
    last_login_date = datetime('now'),
    free_currency = free_currency + ?,
    updated_at = datetime('now')
WHERE id = ? AND (last_login_date IS NULL OR date(last_login_date) < date('now'))
```

Then check the D1 result's `changes` property. If `changes === 0`, the concurrent request lost the race -- return `ALREADY_CLAIMED`. This makes the database the arbiter, matching the pattern used in the pull route.

**Severity:** Critical -- directly exploitable for unlimited daily rewards.

#### C2. Shop/Purchase Endpoint Returns 501 -- No Revenue Path

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/shop.ts` lines 79-93

The purchase endpoint returns `501 NOT_IMPLEMENTED`. This correctly rejects requests rather than silently accepting fake receipts, but it blocks all real-money revenue and must be implemented before App Store submission.

Additionally, currency packs are hardcoded as a constant array in the route file (lines 26-72). For launch, packs should be stored in D1 or loaded from theme config so pricing can be adjusted without redeploying the worker.

**Status:** Plan exists at `ops/plans/fix-shop-purchase-revenuecat-integration.md`. Implementation should include:
1. RevenueCat receipt validation in `worker/src/lib/revenuecat.ts`
2. Idempotent crediting using receipt ID as dedup key in the transactions table
3. Pack definitions moved to D1 (new `currency_packs` table)
4. Purchase-specific rate limit (5/min per user)

**Severity:** Critical for business -- cannot generate revenue without this.

#### C3. Foreign Key Enforcement Not Runtime-Guaranteed in D1

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/db/schema.sql` line 1

The schema file includes `PRAGMA foreign_keys = ON;` but this pragma is a per-connection setting in SQLite. D1 may not honor it because:
1. The PRAGMA is in the schema creation file, not in the Worker runtime
2. D1 manages its own connections; no TypeScript code sets this pragma before operations
3. The application layer validates banner/character existence before writes, so the immediate risk is low -- but a bug in the application layer would go uncaught at the DB level

**Recommendation:** Verify Cloudflare D1 documentation on FK enforcement. If not enabled by default, add PRAGMA execution at the start of each batch call or as a per-request middleware.

---

### High-Priority Improvements (fix soon)

#### H1. Math.random in Rate Limiter Cleanup

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/middleware/rate-limit.ts` line 98

```typescript
if (Math.random() < 0.01) {
```

While this controls cleanup frequency (not game logic), `Math.random()` is explicitly banned in SECURITY.md and CLAUDE.md without qualification. The use is functionally benign, but creates a dangerous precedent -- a developer or agent could copy this pattern into game logic. It also fails security audits that grep for `Math.random`.

**Recommended fix:** Replace with `crypto.getRandomValues(new Uint8Array(1))[0] < 3` (approximately 1.2% threshold) or a deterministic approach like `windowStart % 100 === 0`.

#### H2. Two Failing Test Assertions

**Tests:** `worker/src/__tests__/character.test.ts` and `worker/src/__tests__/rates.test.ts`

The character test expects 20 common characters but seed.sql contains only 10 commons (4 rare, 3 epic, 2 legendary, 1 mythic). The rates test expects featured character `zw-c-008` (Shiv) to be rarity `common` but she is `legendary` in seed.sql line 51.

These are test-data drift issues, not code bugs. The seed data was updated but test expectations were not adjusted.

**Recommended fix:**
- `character.test.ts`: Change expected total for `rarity=common` from 20 to 10
- `rates.test.ts`: Change expected rarity for Shiv from `'common'` to `'legendary'`

#### H3. Banner and Character Routes Require Auth Unnecessarily

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/banner.ts` line 27: `bannerRoutes.use('*', authGuard)`
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/character.ts` line 25: `characterRoutes.use('*', authGuard)`

The Worker CLAUDE.md documents banner routes as "No" auth required and character routes as "Optional". The `api-types.ts` type for `GetBannersResponse` already models pity as optional (`pity?: PityCounter | null`), anticipating unauthenticated access.

Requiring auth on banner/character listing prevents unauthenticated users from browsing the game's content -- a common marketing funnel. New users should be able to see banners and characters before registering.

**Recommended fix:** Remove blanket auth guard. Instead, optionally extract userId from the JWT if present, and include pity/owned data only when authenticated.

#### H4. Idempotency Key Scoping is Global, Not Per-User

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/db/schema.sql` line 120

```sql
key TEXT PRIMARY KEY,
```

The idempotency_keys table uses `key` alone as the PRIMARY KEY. The pull route queries with `WHERE key = ? AND user_id = ?` (pull.ts line 162), but the INSERT only inserts into `(key, user_id, ...)`. If two different users independently generate the same idempotency key, the second user's pull batch will fail on the PRIMARY KEY constraint.

While UUID collisions are astronomically unlikely, the architectural intent is per-user idempotency. The table schema should reflect this.

**Recommended fix:** Change to `PRIMARY KEY (key, user_id)`.

#### H5. Rate Limiter Performs Two D1 Operations Per Request

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/middleware/rate-limit.ts` lines 62-71

Every API request makes an INSERT/upsert followed by a SELECT to read the count. This doubles D1 operations for rate limiting alone.

**Recommended fix:** Use D1's `RETURNING` clause:

```sql
INSERT INTO rate_limits (key, window_start, count) VALUES (?, ?, 1)
ON CONFLICT(key, window_start) DO UPDATE SET count = count + 1
RETURNING count
```

#### H6. No Account Deletion Endpoint

Apple and Google app stores require account deletion capability. No `DELETE /api/user/me` or equivalent exists. This is a blocker for App Store submission.

#### H7. No Password Reset or Email Verification

The auth system has register/login/refresh but no password reset flow or email verification. Both are essential for a game with real-money transactions.

---

### Recommendations (nice-to-have)

**R1. Cursor-Based Pagination for Pull History.** BACKEND_PLAN.md mentions this for Phase 5. Offset pagination degrades at large offsets. The existing `idx_pulls_user(user_id, created_at)` index supports cursor-based pagination efficiently.

**R2. Cache Banners and Rates Responses.** Both endpoints query D1 on every request despite changing infrequently. Add `Cache-Control: public, max-age=300` headers.

**R3. Shared Response Envelope Helpers.** Every route manually constructs `c.json({ ok: true, data: ... })`. A pair of helpers like `ok(c, data, status?)` and `err(c, code, message, status)` would reduce boilerplate.

**R4. Theme-Scoped Stats.** `GET /api/user/stats` counts characters across all themes. With multiple themes, completion percentage will be incorrect.

**R5. R2 Asset URL Strategy.** Art URLs in seed data are relative paths (`/assets/characters/...`) served by wrangler's `--assets` flag. No `lib/r2.ts` helper exists. Before production, art URLs should be absolute R2 CDN URLs.

**R6. Deep Health Check.** `/api/health` returns static JSON. Add `?deep=true` for D1 connectivity validation.

**R7. Request Body Size Limit.** No `maxBodySize` is configured on the Hono app. Add `bodyLimit` middleware.

**R8. Missing Error Codes in Type.** `NOT_IMPLEMENTED` (shop.ts) and `BANNER_LIMIT_REACHED` (pull.ts) are not in the `ErrorCode` union type in `api-types.ts`.

**R9. Bare JSON.parse in engine/banner.ts.** The `getBannerPool` function uses `JSON.parse` wrapped in try/catch (line 50). While safe at runtime, SECURITY.md convention requires `safeParseJson()`.

---

### Strengths (what is done well)

**S1. Engine/Worker Separation is Exemplary.**
The `packages/engine/` package contains zero I/O -- every function is pure. The `rng: () => number` parameter is required with no default on `resolvePull`, `rollRarity`, and `selectCharacter`. TypeScript literally prevents calling these without passing a secure RNG. This is the gold standard for testable, secure game logic.

Files: `/Users/work2021/gyatt-games/zombie/packages/engine/src/pull.ts` (line 90), `rarity.ts` (lines 29, 54)

**S2. Pull Transaction Atomicity is Correct.**
The pull route's D1 batch (`/Users/work2021/gyatt-games/zombie/worker/src/routes/pull.ts` lines 323-352) is the most complex and most important code in the system. It correctly:
- Claims the idempotency key FIRST (UNIQUE constraint as sync point, line 327)
- Deducts currency via arithmetic (`free_currency = free_currency - ?`, line 308), not absolute SET
- Relies on CHECK constraint (`free_currency >= 0`) to reject concurrent double-spends
- Interleaves pull record INSERTs with inventory upserts (ON CONFLICT DO UPDATE quantity)
- Writes final pity state after all 10 pulls (not per-pull, which would be incorrect)
- Error handling distinguishes CHECK (currency race -> 409) from UNIQUE (idempotency -> cached) from generic (-> 500, no SQL leak)

**S3. Security Defense-in-Depth.**
Multiple independent layers protect the critical path:
- Zod validation on all inputs (`validation.ts`)
- `safeParseJson()` for all D1 JSON fields (validation.ts line 57)
- PBKDF2 password hashing with 100k iterations, random salt, constant-time comparison (`password.ts`)
- Refresh token hashing via SHA-256 -- raw tokens never stored (auth.ts line 38)
- Atomic token rotation: DELETE old + INSERT new in batch (auth.ts lines 113-116)
- D1 CHECK constraints on `users.free_currency >= 0` and `users.premium_currency >= 0`
- CORS locked to env-configured origins in production (index.ts lines 69-77)
- Error handler suppresses details in production mode (index.ts line 117)
- Rate limiting on all route groups with appropriate per-endpoint limits

**S4. Type Safety Across the Stack.**
`@zombie-gacha/engine` is the single source of truth imported by worker, mobile, and tools. `api-types.ts` defines paired Request/Response types for every endpoint with a discriminated union `ApiResponse<T>`. Domain types in `types.ts` mirror the D1 schema exactly.

**S5. Comprehensive Test Suite.**
162 tests across 19 test files (6 engine, 13 worker). Worker tests run against real D1 instances via `@cloudflare/vitest-pool-workers`. Test infrastructure includes reusable helpers (`helpers.ts`) for user registration, authenticated requests, assertion utilities, and database reset between tests. Integration flow test covers the complete user journey.

**S6. N+1 Query Prevention.**
`loadFeaturedCharacters()` (`/Users/work2021/gyatt-games/zombie/worker/src/lib/featured-characters.ts`) collects all featured character IDs across banners, deduplicates, and fetches in a single `WHERE id IN (?)` query. Used by both banner list and rates routes.

**S7. Security Documentation is Thorough.**
SECURITY.md documents 7 past vulnerabilities with root causes, fixes, and prevention rules. Each vulnerability has a corresponding checklist item.

**S8. @flow Annotation System.**
Every source file carries `@flow` annotations linking it to the flows it participates in. This enables agents and developers to understand blast radius before making changes.

**S9. Password Security.**
PBKDF2 with 100k iterations, random salt, constant-time comparison via native Web Crypto API. No external dependencies.

---

## Scalability Analysis

### Current Capacity Estimate

| Metric | Capacity | Basis |
|--------|----------|-------|
| DAU | 10-50k | D1 free tier limits |
| Pulls/day | ~4,200 ten-pulls | 100k D1 writes/day / ~24 writes per ten-pull |
| Pull history rows | ~25M before storage limit | 5GB D1 free / ~200 bytes per row |
| Cold start | <10ms | Hono ~50KB bundle, minimal deps |
| Concurrent pulls | High | D1 batch + CHECK constraint handles races correctly |

### Growth Bottlenecks

| # | Bottleneck | Trigger Point | Symptom | Mitigation |
|---|-----------|---------------|---------|------------|
| 1 | Pulls table storage | ~25M rows (~5GB) | D1 storage limit reached | Archive pulls older than 90 days |
| 2 | D1 write limit | 100k writes/day | Rate limiting + pulls exceed free tier | D1 paid tier ($5/mo) |
| 3 | Rate limit table bloat | Continuous growth | 1% probabilistic cleanup may lag | Cron Trigger for cleanup |
| 4 | Transactions table | Mirrors pulls growth | Same storage pressure as pulls | Archive with pulls |
| 5 | Offset pagination | >10k rows for a user | OFFSET N scans N rows | Cursor-based pagination |
| 6 | Banner/rates queries | >100 concurrent requests | Unnecessary D1 reads for static data | Cache-Control headers |

### Recommended Scale-Up Path

**Phase A (Launch -- 10k DAU):**
- Move to D1 paid tier
- Add Cron Trigger for rate_limits and idempotency_keys cleanup (daily)
- Add Cache-Control headers to banner, character, and rates endpoints

**Phase B (Growth -- 50k DAU):**
- Implement cursor-based pagination for pull history and inventory
- Archive pulls/transactions older than 90 days
- Move rate limiting to Cloudflare's native Rate Limiting (paid feature)

**Phase C (Scale -- 100k+ DAU):**
- Evaluate Hyperdrive or Turso for hot-path reads
- Consider Durable Objects for per-user state (pity counters, rate limits)
- Implement CDN caching for R2 art assets

---

## Tech Debt Inventory

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| Shop purchase is 501 stub | H | L-M | Blocks all revenue; blocks App Store |
| Daily-login TOCTOU vulnerability | H | S | Exploitable double-claim |
| No account deletion endpoint | H | M | App Store policy violation |
| No password reset / email verification | H | M | No account recovery path |
| 2 failing test assertions | M | S | CI reliability; false negatives |
| Banner/character routes over-restrict auth | M | S | Limits marketing funnel |
| Math.random in rate limiter | M | S | Convention violation, audit risk |
| Rate limiter 2 queries/request | M | S | Unnecessary D1 cost |
| Idempotency key globally unique | M | S | Cross-user key collision (unlikely but incorrect) |
| No admin endpoints | M | M | Cannot manage live service |
| Wrangler database_id is placeholder | M | S | Blocks remote deployment |
| R2 art URL strategy not implemented | M | M | Art serving in production |
| Mock shop packs hardcoded | M | S | Cannot update pricing without redeploy |
| Missing error codes in ErrorCode type | L | S | Type contract incomplete |
| Pulls table no archival plan | L | M | Unbounded growth |
| No request body size limit | L | S | DoS vector via large payloads |
| Bare JSON.parse in engine/banner.ts | L | S | Convention violation (has try/catch) |
| No structured logging | L | M | Production debugging harder |
| FK enforcement at runtime | L | S | Low risk due to app-layer validation |

---

## Action Items

### For Planner Agent

1. **Plan: RevenueCat Shop Integration** -- Verify existing plan at `plans/fix-shop-purchase-revenuecat-integration.md` covers receipt validation, idempotent crediting, refund handling, pack table migration, and purchase rate limiting.
2. **Plan: Account Deletion** -- Required by Apple/Google. Must cascade cleanup, invalidate tokens, preserve anonymized audit records.
3. **Plan: Password Reset and Email Verification** -- Requires email provider selection. Consider Cloudflare Email Workers or Resend.
4. **Plan: Admin API** -- User lookup, ban, currency adjustment, banner management. Requires auth mechanism decision.
5. **Plan: Scale-Up Roadmap** -- Document bottleneck trigger points and remediation steps for each growth phase.

### For Implementer Agent

1. **Fix daily-login TOCTOU** (C1) -- Add WHERE clause guard on UPDATE, check `changes === 0`. Small change, critical impact.
2. **Fix 2 failing test assertions** (H2) -- character.test.ts and rates.test.ts need updated expectations to match seed.sql.
3. **Replace Math.random in rate-limit.ts** (H1) -- Use `crypto.getRandomValues` or deterministic approach.
4. **Make banner/character routes optionally authed** (H3) -- Extract userId conditionally, include pity/owned only when present.
5. **Fix idempotency key PK to composite** (H4) -- Change to `PRIMARY KEY (key, user_id)`.
6. **Optimize rate limiter to single query** (H5) -- Use RETURNING clause.
7. **Add missing error codes to ErrorCode type** (R8) -- `NOT_IMPLEMENTED`, `BANNER_LIMIT_REACHED`.

### For QA Agent

1. **Concurrency test: daily-login double-claim** -- Register user, send 2 concurrent daily-login requests. Only one should succeed.
2. **Concurrency test: pull idempotency** -- Send 2 concurrent pulls with same idempotency key. Verify only 1 deduction, both get same result.
3. **Audit rate limiter degradation** -- Rate limiter allows requests when D1 fails (rate-limit.ts lines 88-92). Verify acceptable.
4. **Regression: verify all 162 tests pass** after implementer fixes the 2 failing tests.
5. **Mobile type alignment** -- Verify `apps/mobile/src/api/` imports match current `api-types.ts` contracts.

### For Human Decision

1. **Should idempotency_key be required on pull requests?** Making it optional means mobile retries without a key could double-pull. The mobile client should always send one, but enforcing it is a breaking API change.
2. **Rate limiter substrate** -- D1-based rate limiting adds write pressure to every request. Is Cloudflare's native rate limiting or Durable Objects a better fit for launch?
3. **Banner visibility for unauthenticated users** -- Should banners be browsable without login? Affects marketing and App Store screenshots. CLAUDE.md says no auth; current code requires it.
4. **Admin authentication mechanism** -- Separate JWT claim, shared secret header, or IP allowlist?
5. **Email provider for password reset** -- Cloudflare Email Workers, Resend, Mailgun, or other?
6. **D1 paid tier timeline** -- At ~4,200 ten-pulls/day the free tier write limit is reached. Plan upgrade trigger.
7. **Foreign key enforcement** -- Verify whether D1 enables FK enforcement by default. If not, decide whether to enforce at the application layer or via runtime PRAGMA.
