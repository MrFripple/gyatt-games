# Architecture Review: Full Codebase (All 8 Dimensions)

> Date: 2026-02-13
> Reviewer: Architect Agent
> Overall Health: **Good** (with targeted Critical fixes required before launch)

## Executive Summary

The Zombie Gacha backend is architecturally sound. The engine/worker separation is exemplary: pure game logic with zero I/O in `packages/engine/`, all persistence and HTTP concerns in `worker/`. The pull system has correct atomicity guarantees via D1 batch, cryptographic RNG enforced at the TypeScript type level (no default `rng` parameter), and a well-designed idempotency mechanism. The API surface is consistent, well-typed via `api-types.ts`, and follows the `{ ok, data } / { ok, error }` envelope throughout. Four Critical issues must be resolved before production: the pull route ignores per-banner custom rates, the register endpoint is non-atomic, the shop/purchase endpoint is a hardcoded stub, and there is zero rate limiting anywhere.

## Scorecard

| Dimension | Rating | Notes |
|-----------|--------|-------|
| Architecture Patterns | **A** | Clean engine/worker split; routes are thin; middleware chain correct |
| Data Architecture | **B+** | Well-normalized with CHECK constraints; FK enforcement absent; good indexes |
| API Design | **A-** | Consistent envelope, proper pagination; banner detail leaks inactive; shop stubbed |
| Security | **B** | Strong RNG + atomicity + idempotency; zero rate limiting is a showstopper |
| Scalability | **B** | Solid for 10k DAU; pulls table growth and idempotency keys are ticking clocks |
| Code Organization | **A** | Logical structure; clean barrel exports; workspace boundaries respected |
| Tech Debt | **B-** | Stubbed shop, no worker tests, dead mock data, no flow annotations |
| Integration & DevEx | **B+** | Excellent type sharing; clear dev commands; flow docs empty |

---

## Critical Issues (must fix before launch)

### C1. Pull route ignores per-banner custom rates
**File:** `worker/src/routes/pull.ts`, line 214
Hardcodes `DEFAULT_PULL_RATES` and `DEFAULT_PITY_CONFIG` for every banner, ignoring `banner.rates_json`. The rates disclosure endpoint (`/api/rates`) correctly parses `rates_json` -- creating a discrepancy between disclosed and actual rates. This is a legal compliance risk.
**Fix:** `safeParseJson(banner.rates_json ?? '', DEFAULT_PULL_RATES)` -- Small, 5 lines.

### C2. Register endpoint is non-atomic
**File:** `worker/src/routes/auth.ts`, lines 62-77
User INSERT and refresh token INSERT are sequential `execute()` calls. If token INSERT fails, account is stuck (exists but can't re-register). Login and refresh routes correctly use `batch()`; only register does not. Violates SECURITY.md rules.
**Fix:** Wrap both INSERTs in `db.batch()` -- 5-line change.

### C3. Shop purchase returns hardcoded fake data
**File:** `worker/src/routes/shop.ts`, lines 76-95
Returns `{ credited: 1000, currency_balance: { free: 4800, premium: 2200 } }` for every request. No RevenueCat validation, no D1 writes.
**Fix:** Implement Phase 4 or return `501 Not Implemented`.

### C4. No rate limiting anywhere
**Files:** All routes; no `middleware/rate-limit.ts` exists.
Pull endpoint can be automated at machine speed. Auth endpoints vulnerable to credential stuffing. BACKEND_PLAN.md Phase 5 specified this but it was never built.
**Fix:** Cloudflare rate limiting rules or D1/KV sliding window. Min targets: pull 10/min/user, auth 5/min/IP.

---

## High-Priority Improvements

### H1. Bare JSON.parse in engine
**File:** `packages/engine/src/banner.ts`, line 44
Violates SECURITY.md. Worker correctly uses `safeParseJson()` for the same field.

### H2. Inventory PATCH skips Zod validation
**File:** `worker/src/routes/inventory.ts`, line 227
Uses raw `c.req.json<>()` -- only mutable endpoint without Zod.

### H3. Daily login crashes on pull_ticket reward Day 30
**File:** `worker/src/routes/user.ts`, lines 99-117
Inserts `currency_type = 'pull_ticket'` into transactions; CHECK constraint only allows `'free'` or `'premium'`.

### H4. Zero worker-level tests
Engine has 6 test files with 50+ cases. Worker has zero. The pull route's D1 batch, idempotency, and error handling are untested.

### H5. CORS returns valid origin for unknowns
**File:** `worker/src/index.ts`, line 50
Returns `allowed[0]` instead of `null` for non-matching origins.

### H6. Idempotency keys accumulate forever (no cleanup mechanism)
Growth: ~100k rows/day at 10k DAU. Schema has `expires_at` but nothing deletes expired rows.

### H7. max_multi_pulls never enforced
Banner type has the field. No code checks it. Beginner banner caps do not work.

---

## Strengths

**S1.** Engine/Worker separation is textbook-correct. Pure functions, required `rng` param with no default.
**S2.** Pull atomicity via `db.batch()` with CHECK + UNIQUE constraints as concurrency guards.
**S3.** Shared type contract via `api-types.ts` with `ApiResponse<T>` envelope.
**S4.** PBKDF2 password hashing with constant-time comparison via native Web Crypto.
**S5.** Correct JWT (HS256, verify before parse, minimal payload, SHA-256 hashed refresh tokens).
**S6.** Comprehensive engine tests (seeded RNG, statistical distribution checks).
**S7.** Consistent SQL injection prevention (`.bind()` everywhere, hardcoded SORT_MAP).
**S8.** Error responses follow security guidelines (no SQL details leaked, production suppression).

---

## Scalability Analysis

### Current Capacity Estimate
Comfortable at **10,000 DAU** on D1 free tier:
- Each pull: ~8 reads + ~15 writes (for a 10-pull)
- At 10K DAU with 5 pulls/user/day: ~400K reads, ~750K writes
- Worker cold starts: Hono bundle <50KB, cold starts under 5ms

### Growth Bottlenecks

| What Breaks First | At What Scale | Why |
|---|---|---|
| `pulls` table size | 1M total pulls (~50K users) | No archival strategy, COUNT(*) gets slow |
| `idempotency_keys` table | Continuous growth | No cleanup mechanism |
| D1 write limit (100K/day free) | ~7K DAU doing 2 pulls/day | Need D1 paid tier |
| `inventory` table scans | Users with 500+ characters | Loads ALL inventory per pull |
| Character pool query | 1000+ characters per theme | Loads all characters into memory per pull |

### Recommended Scale-Up Path
1. **10K-50K DAU:** Cron Trigger for idempotency cleanup. D1 paid tier. Cursor-based pagination.
2. **50K-200K DAU:** Archive old pulls to R2. Cache character pool in KV. Pre-compute ownedSet.
3. **200K+ DAU:** Migrate write-heavy tables to dedicated database (PlanetScale/Neon).

---

## Tech Debt Inventory

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| C1: Banner rates ignored | H | S | Legal compliance, fairness |
| C2: Register non-atomic | H | S | Orphaned accounts |
| C3: Shop stub | H | L | No monetization |
| C4: No rate limiting | H | M | Abuse, credential stuffing |
| H1: Bare JSON.parse | H | S | Crash on corrupted data |
| H2: Inventory no Zod | M | S | Input validation gap |
| H3: Day 30 pull_ticket | M | S | CHECK constraint crash |
| H4: No worker tests | M | L | Regression risk |
| H5: CORS origin leak | M | S | Security posture |
| H6: Idempotency cleanup | M | M | Unbounded table growth |
| H7: max_multi_pulls | M | S | Beginner banner bypass |
| Stubbed web app | L | L | Unused code |
| Dead mock data | L | S | Clutter |
| No flow annotations | L | M | Agent productivity |
| Missing FK enforcement | L | M | Data integrity |
| No DB migrations | L | M | Schema evolution |
| No health check endpoint | L | S | Monitoring |
| No structured logging | L | M | Debugging |
| No CI/CD pipeline | L | M | Deploy safety |
| Battle system client-side | L | L | Cheat surface |
| No admin endpoints | L | L | Operations |
| No metrics/analytics | L | M | Business intelligence |

---

## Action Items

### For Planner Agent
- Plan for rate limiting system (D1/KV sliding window vs Cloudflare rules)
- Plan for shop/purchase implementation (RevenueCat integration)
- Plan for pull archival strategy
- Plan for worker integration test framework

### For Implementer Agent
- Fix C1: Use `banner.rates_json` in pull route
- Fix C2: Wrap register in `db.batch()`
- Fix H1: Replace `JSON.parse` with `safeParseJson` in engine
- Fix H2: Add Zod schema for inventory PATCH
- Fix H3: Handle `pull_ticket` currency type in daily login
- Fix H5: Return `null` for non-matching CORS origins
- Fix H6: Add idempotency key cleanup (scheduled or on-request)
- Fix H7: Enforce `max_multi_pulls` in pull route

### For QA Agent
- Integration tests for pull route (rates, pity, atomicity)
- Verify rates disclosure matches actual pull rates
- Test Day 30 daily login reward
- Test concurrent register attempts
- Audit `apps/web/` scope and state

### For Human Decision
1. **Rate limiting strategy:** Cloudflare built-in vs custom D1/KV counter?
2. **Shop/purchase timeline:** RevenueCat integration priority
3. **D1 FK enforcement:** Enable pragma (performance tradeoff)?
4. **Pull archival timing:** When to start archiving old pulls?
5. **Web app scope:** Keep, remove, or rebuild?
6. **Battle system authority:** Client trust vs server authority?
