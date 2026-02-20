# Plan: Implement Rate Limiting Middleware

> Created: 2026-02-13
> Status: completed
> Priority: P0 (critical)
> Estimated Size: M

## Summary

Implement per-endpoint rate limiting as a Hono middleware to protect against brute-force attacks on auth, automated pull spam, and general API abuse. This addresses the critical bug ticket `ops/bugs/critical-no-rate-limiting.md` and completes BACKEND_PLAN.md Phase 5.1. The strategy uses a D1-backed sliding window counter, chosen because Cloudflare Workers lack in-memory state across requests and the project already depends on D1 for all persistence.

## Research References

- `ops/research/engagement-retention-mechanics.md` -- stamina systems manage server load (relevant parallel)
- `BACKEND_PLAN.md` Phase 5.1 -- original spec for rate limiting
- `SECURITY.md` -- security checklist all new middleware must follow
- `ops/bugs/critical-no-rate-limiting.md` -- the bug ticket that triggered this plan

## Prerequisites

- D1 database is operational (confirmed: `schema.sql` is applied)
- Auth middleware (`worker/src/middleware/auth.ts`) is implemented (confirmed)
- Hono middleware pattern via `createMiddleware` is established (confirmed)
- `RATE_LIMITED` error code already exists in `packages/engine/src/api-types.ts` ErrorCode union (confirmed)

## Scope

### In Scope
- New `rate_limit_counters` D1 table for tracking request counts
- New `worker/src/middleware/rate-limit.ts` Hono middleware
- Per-endpoint rate limit configuration (auth, pull, shop, general)
- Integration into the route chain in `index.ts` and route files
- D1 migration file for the new table
- Unit and integration tests for the middleware
- Stale counter cleanup mechanism
- Standard `RATE_LIMITED` error response with `Retry-After` header

### Out of Scope
- Cloudflare's paid Rate Limiting product (requires Workers Unbound pricing tier, introduces external dependency outside D1)
- IP-based geo-blocking or WAF rules
- Per-user adaptive throttling (e.g., whale users get higher limits)
- Dashboard/admin endpoint for viewing rate limit metrics
- KV-based rate limiting (adds a new binding dependency; D1 is already available and sufficient)

## Design Decision: Why D1-Backed Counters

Three options were evaluated:

| Option | Pros | Cons | Verdict |
|--------|------|------|---------|
| **Cloudflare Rate Limiting product** | Zero code, edge-native, no D1 overhead | Paid feature ($0.05/10k good requests), external config not in codebase, limited customization (can't key by userId from JWT) | Rejected -- cost + can't key by userId |
| **Cloudflare KV counters** | Fast reads, edge-cached | Eventual consistency (can be bypassed in burst), requires new KV binding, atomic increment not supported natively | Rejected -- eventual consistency defeats the purpose |
| **D1-backed sliding window** | Already have D1, strong consistency, full SQL control, keys by userId or IP, no new bindings | Adds 1-2 queries per request, slight latency cost (~2-5ms per D1 query at edge) | **Selected** -- consistency matters for security, latency cost is acceptable |

**Algorithm: Fixed Window Counter**

A fixed-window counter is chosen over sliding window or token bucket for simplicity:

1. Each request generates a key: `{identifier}:{endpoint_group}:{window_timestamp}`
2. Window timestamp = `Math.floor(Date.now() / windowMs)` -- groups requests into fixed time buckets
3. `INSERT OR IGNORE` the key with count=0, then `UPDATE count = count + 1 WHERE key = ?`
4. If the returned count exceeds the limit, reject with 429
5. Both operations happen in a single D1 batch (atomic increment)

The fixed-window approach has a known edge case: a burst at the boundary of two windows could briefly allow 2x the limit. This is acceptable for our use case (gacha game, not financial API). If tighter control is needed later, the middleware can be upgraded to sliding window without API changes.

**Identifier strategy:**
- Auth endpoints (register/login/refresh): keyed by IP address (`c.req.header('CF-Connecting-IP')`)
- All authenticated endpoints: keyed by `userId` from JWT
- Fallback: keyed by IP if no userId available

## Implementation Steps

### Step 1: Create D1 Migration for rate_limit_counters Table

**Files to create:**
- `worker/src/db/migration-rate-limiting.sql` -- new table

**Details:**

```sql
-- Rate limit counters — tracks request counts per key per time window.
-- Keys are composite: identifier (userId or IP) + endpoint group + window.
-- Stale rows are cleaned up periodically; no data here is precious.

CREATE TABLE IF NOT EXISTS rate_limit_counters (
  key TEXT PRIMARY KEY,        -- '{identifier}:{group}:{window_ts}'
  count INTEGER DEFAULT 0,
  expires_at TEXT NOT NULL      -- ISO timestamp for cleanup queries
);

CREATE INDEX IF NOT EXISTS idx_rate_limit_expires ON rate_limit_counters(expires_at);
```

The `key` column uses a composite string key for simplicity. The `expires_at` column enables efficient cleanup of stale windows. The index on `expires_at` makes the periodic cleanup DELETE fast.

**Also update:** `worker/src/db/schema.sql` -- append the new table definition so fresh installs include it.

### Step 2: Create Rate Limit Configuration Types and Defaults

**Files to create:**
- `worker/src/middleware/rate-limit.ts` -- the middleware file (this step defines config only)

**Details:**

Define the rate limit configuration interface and per-endpoint presets:

```ts
/**
 * Rate limit middleware — D1-backed fixed-window counter.
 *
 * Protects against brute-force auth attacks, automated pull spam,
 * and general API abuse. Each endpoint group has its own limit/window.
 *
 * @flow middleware-rate-limit
 */

/** Configuration for a single rate limit rule */
export interface RateLimitConfig {
  /** Human-readable group name (used in key construction) */
  group: string
  /** Maximum requests allowed per window */
  limit: number
  /** Window duration in milliseconds */
  windowMs: number
  /** How to identify the requester: 'ip' for unauthenticated, 'userId' for authenticated */
  keyBy: 'ip' | 'userId'
}

/** Pre-configured rate limit rules per endpoint group */
export const RATE_LIMITS = {
  /** Auth endpoints (register, login, refresh): 5 req / 60s per IP */
  auth: {
    group: 'auth',
    limit: 5,
    windowMs: 60_000,
    keyBy: 'ip' as const,
  },
  /** Pull endpoint: 10 req / 60s per user (prevents automation) */
  pull: {
    group: 'pull',
    limit: 10,
    windowMs: 60_000,
    keyBy: 'userId' as const,
  },
  /** Shop purchase: 5 req / 60s per user (prevents receipt spam) */
  shopPurchase: {
    group: 'shop-purchase',
    limit: 5,
    windowMs: 60_000,
    keyBy: 'userId' as const,
  },
  /** Daily login: 3 req / 60s per user (already idempotent, this prevents spam) */
  dailyLogin: {
    group: 'daily-login',
    limit: 3,
    windowMs: 60_000,
    keyBy: 'userId' as const,
  },
  /** General API: 100 req / 60s per user (catch-all for all authenticated endpoints) */
  general: {
    group: 'general',
    limit: 100,
    windowMs: 60_000,
    keyBy: 'userId' as const,
  },
} as const satisfies Record<string, RateLimitConfig>
```

The limits are based on BACKEND_PLAN.md Phase 5.1 specs:
- Pull endpoint: 10 req/min per user
- Auth endpoints: 5 attempts/min per IP
- General: 100 req/min per user
- Shop purchase and daily login are added as sensible extensions

### Step 3: Implement the Core Rate Limit Middleware Factory

**Files to modify:**
- `worker/src/middleware/rate-limit.ts` -- add the `createRateLimiter` function

**Details:**

```ts
import { createMiddleware } from 'hono/factory'
import type { Env, Variables } from '../index'

/**
 * Create a Hono middleware that enforces a rate limit using D1 counters.
 *
 * Usage:
 *   pullRoutes.use('*', createRateLimiter(RATE_LIMITS.pull))
 *   authRoutes.use('*', createRateLimiter(RATE_LIMITS.auth))
 */
export function createRateLimiter(config: RateLimitConfig) {
  return createMiddleware<{
    Bindings: Env
    Variables: Variables
  }>(async (c, next) => {
    const db = c.env.DB

    // --- 1. Determine identifier ---
    let identifier: string
    if (config.keyBy === 'userId') {
      // userId is set by authGuard middleware which runs before this.
      // If no userId yet (middleware ordering issue), fall back to IP.
      identifier = c.get('userId') ?? c.req.header('CF-Connecting-IP') ?? 'unknown'
    } else {
      identifier = c.req.header('CF-Connecting-IP') ?? c.req.header('X-Forwarded-For')?.split(',')[0]?.trim() ?? 'unknown'
    }

    // --- 2. Build window key ---
    const windowTs = Math.floor(Date.now() / config.windowMs)
    const key = `${identifier}:${config.group}:${windowTs}`
    const expiresAt = new Date(Date.now() + config.windowMs * 2).toISOString()

    // --- 3. Atomic increment ---
    // INSERT OR IGNORE creates the row if it doesn't exist (count defaults to 0).
    // UPDATE increments the count. Both are in a batch for atomicity.
    // We read the count back to check against the limit.
    try {
      await db.batch([
        db.prepare(
          'INSERT OR IGNORE INTO rate_limit_counters (key, count, expires_at) VALUES (?, 0, ?)'
        ).bind(key, expiresAt),
        db.prepare(
          'UPDATE rate_limit_counters SET count = count + 1 WHERE key = ?'
        ).bind(key),
      ])

      const row = await db.prepare(
        'SELECT count FROM rate_limit_counters WHERE key = ?'
      ).bind(key).first<{ count: number }>()

      const currentCount = row?.count ?? 0

      // --- 4. Check limit ---
      if (currentCount > config.limit) {
        const retryAfterSeconds = Math.ceil(config.windowMs / 1000)
        return c.json({
          ok: false,
          error: {
            code: 'RATE_LIMITED',
            message: `Too many requests. Limit: ${config.limit} per ${retryAfterSeconds}s. Try again later.`,
          },
        }, 429, {
          'Retry-After': String(retryAfterSeconds),
          'X-RateLimit-Limit': String(config.limit),
          'X-RateLimit-Remaining': String(Math.max(0, config.limit - currentCount)),
          'X-RateLimit-Reset': String((windowTs + 1) * Math.ceil(config.windowMs / 1000)),
        })
      }

      // --- 5. Attach rate limit headers to successful responses ---
      // Set headers so the client can track their usage
      c.header('X-RateLimit-Limit', String(config.limit))
      c.header('X-RateLimit-Remaining', String(Math.max(0, config.limit - currentCount)))
      c.header('X-RateLimit-Reset', String((windowTs + 1) * Math.ceil(config.windowMs / 1000)))

    } catch (err) {
      // FAIL OPEN: if rate limiting DB queries fail, let the request through.
      // Rate limiting is a protection layer, not a business-critical gate.
      // Log the error for monitoring but don't block legitimate traffic.
      console.error('Rate limit check failed:', err instanceof Error ? err.message : err)
    }

    await next()
  })
}
```

**Design decisions captured in the code:**

1. **Fail-open**: If the D1 query fails (transient error, cold start, etc.), the request proceeds. Rate limiting is defense-in-depth, not the primary security gate. The pull system already has CHECK constraints and idempotency keys as primary guards.

2. **Atomic increment via batch**: The INSERT OR IGNORE + UPDATE pattern ensures the counter is always incremented correctly, even under concurrency. D1 batch provides sequential execution within a transaction.

3. **Read-after-write**: We read the count after incrementing to get the current value. This is an extra query (~2ms) but avoids the complexity of using `RETURNING` (which D1 may not support reliably in batch mode).

4. **Standard rate limit headers**: `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset` follow RFC 6585 / IETF draft conventions. The `Retry-After` header on 429 responses tells clients when to retry.

### Step 4: Implement Stale Counter Cleanup

**Files to modify:**
- `worker/src/middleware/rate-limit.ts` -- add cleanup function

**Details:**

Add a probabilistic cleanup function that runs occasionally to purge expired counters:

```ts
/**
 * Probabilistic cleanup of expired rate limit counters.
 * Called after each rate-limited request with a 1% chance to trigger.
 * Deletes at most 500 rows per run to avoid blocking.
 *
 * This is a fire-and-forget operation — errors are swallowed.
 */
export function maybeCleanupCounters(db: D1Database): void {
  // 1% chance per request — at 100 req/s, this runs ~1 time per second
  if (Math.random() > 0.01) return

  db.prepare(
    "DELETE FROM rate_limit_counters WHERE expires_at < datetime('now') LIMIT 500"
  ).run().catch(() => {
    // Silently ignore cleanup errors — this is best-effort housekeeping
  })
}
```

This follows the same pattern as the idempotency key cleanup in `pull.ts` (line 388): fire-and-forget with a LIMIT to avoid unbounded deletes.

Note: `Math.random()` is acceptable here because this is NOT game logic (no security impact). It is a probabilistic scheduling decision, not a fairness-sensitive operation. The `secureRandom()` rule from SECURITY.md applies only to pull/game mechanics.

### Step 5: Wire Rate Limiting into Auth Routes

**Files to modify:**
- `worker/src/routes/auth.ts` -- add rate limiter middleware

**Details:**

Auth routes use IP-based rate limiting because the user is not yet authenticated (no userId available from JWT).

Add immediately after the Hono router creation:

```ts
import { createRateLimiter, RATE_LIMITS, maybeCleanupCounters } from '../middleware/rate-limit'

export const authRoutes = new Hono<{ Bindings: Env; Variables: Variables }>()

// Rate limit: 5 requests/minute per IP — brute-force protection
authRoutes.use('*', createRateLimiter(RATE_LIMITS.auth))
```

This protects all three auth endpoints (register, login, refresh) with the same 5 req/min/IP limit.

**Middleware ordering**: The rate limiter runs BEFORE any business logic. For auth routes, there is no `authGuard` middleware (these are public endpoints), so the rate limiter is the first middleware in the chain.

### Step 6: Wire Rate Limiting into Pull Routes

**Files to modify:**
- `worker/src/routes/pull.ts` -- add rate limiter middleware

**Details:**

Pull routes use userId-based rate limiting (user is already authenticated by authGuard).

Add the rate limiter AFTER `authGuard` but BEFORE the route handlers:

```ts
import { createRateLimiter, RATE_LIMITS, maybeCleanupCounters } from '../middleware/rate-limit'

export const pullRoutes = new Hono<{ Bindings: Env; Variables: Variables }>()

pullRoutes.use('*', authGuard)
pullRoutes.use('*', createRateLimiter(RATE_LIMITS.pull))
```

**Order matters**: `authGuard` must run first to populate `userId` in the context. The rate limiter then reads `userId` to build the rate limit key. If authGuard rejects the request (401), the rate limiter never runs (Hono short-circuits).

Also remove the TODO comment on line 12 of the current pull.ts:
```
- Rate limited to prevent automation (Phase 5).
```
Replace with:
```
- Rate limited: 10 requests/minute per user via middleware.
```

Also add `maybeCleanupCounters(db)` call at the end of the POST handler (same pattern as the existing idempotency key cleanup):

```ts
// Opportunistic cleanup of expired rate limit counters
maybeCleanupCounters(c.env.DB)
```

### Step 7: Wire Rate Limiting into Shop and User Routes

**Files to modify:**
- `worker/src/routes/shop.ts` -- add rate limiter to purchase endpoint
- `worker/src/routes/user.ts` -- add rate limiter to daily-login endpoint

**Details:**

**shop.ts** -- Apply rate limiting only to POST /purchase (not GET /packs which is read-only):

```ts
import { createRateLimiter, RATE_LIMITS } from '../middleware/rate-limit'

// Apply to purchase endpoint only (not the read-only packs listing)
shopRoutes.post('/purchase', createRateLimiter(RATE_LIMITS.shopPurchase), async (c) => {
  // ... existing handler
})
```

**user.ts** -- Apply rate limiting to POST /daily-login:

```ts
import { createRateLimiter, RATE_LIMITS } from '../middleware/rate-limit'

// Apply to daily-login endpoint only (not the read-only /me or /stats)
userRoutes.post('/daily-login', createRateLimiter(RATE_LIMITS.dailyLogin), async (c) => {
  // ... existing handler
})
```

### Step 8: Add General Rate Limiter to index.ts

**Files to modify:**
- `worker/src/index.ts` -- add general rate limiter as global middleware

**Details:**

Add a general-purpose rate limiter that covers ALL authenticated endpoints as a catch-all. This runs on every request, providing a baseline protection even for endpoints that don't have specific limits.

```ts
import { createRateLimiter, RATE_LIMITS } from './middleware/rate-limit'

// ... after CORS middleware, before route mounting ...

// General rate limit: 100 req/min per user (catch-all for all endpoints)
// This runs AFTER CORS (so preflight requests aren't counted) and applies
// to all routes. Specific endpoint rate limits (auth, pull, shop) are
// stricter and checked additionally at the route level.
app.use('/api/*', createRateLimiter(RATE_LIMITS.general))
```

**Important**: The general rate limiter uses `keyBy: 'userId'` but it runs before `authGuard`. For unauthenticated requests to `/api/auth/*`, there will be no userId in the context, so the middleware falls back to IP-based keying (as specified in Step 3). For all other routes, authGuard runs at the route level, which means the general limiter's userId lookup will fail and it will fall back to IP. This is acceptable behavior -- the general limiter provides baseline IP-based protection, while endpoint-specific limiters (which run after authGuard) provide userId-based precision.

**Alternative considered and rejected**: Moving the general limiter to run AFTER authGuard globally would require restructuring how routes are mounted. The current approach (fallback to IP) is simpler and provides adequate protection.

### Step 9: Update Env Type (if needed for configurability)

**Files to modify:**
- `worker/src/index.ts` -- add optional rate limit env vars

**Details:**

Add optional environment variables for overriding rate limit defaults in production:

```ts
export type Env = {
  DB: D1Database
  ART_BUCKET: R2Bucket
  JWT_SECRET: string
  ENVIRONMENT: string
  ALLOWED_ORIGINS: string
  /** Optional: override default rate limits (JSON config) */
  RATE_LIMIT_OVERRIDES?: string
}
```

And in `rate-limit.ts`, add a helper to merge env overrides:

```ts
/**
 * Load rate limit config, optionally overriding defaults from env var.
 * Expected format: JSON object mapping group names to { limit, windowMs }.
 *
 * Example env var value:
 *   {"auth":{"limit":3},"pull":{"limit":5}}
 */
export function loadRateLimitConfig(
  base: RateLimitConfig,
  overridesJson?: string,
): RateLimitConfig {
  if (!overridesJson) return base
  try {
    const overrides = JSON.parse(overridesJson)
    const groupOverride = overrides[base.group]
    if (!groupOverride) return base
    return {
      ...base,
      limit: typeof groupOverride.limit === 'number' ? groupOverride.limit : base.limit,
      windowMs: typeof groupOverride.windowMs === 'number' ? groupOverride.windowMs : base.windowMs,
    }
  } catch {
    return base
  }
}
```

This allows production tuning without code changes:
```bash
wrangler secret put RATE_LIMIT_OVERRIDES '{"pull":{"limit":5},"auth":{"limit":3}}'
```

### Step 10: Update @flow Annotations

**Files to modify:**
- `worker/src/middleware/rate-limit.ts` -- add flow tags
- `worker/src/index.ts` -- add `@flow middleware-rate-limit`
- `worker/src/routes/pull.ts` -- add `@flow middleware-rate-limit`
- `worker/src/routes/auth.ts` -- add `@flow middleware-rate-limit`
- `worker/src/routes/shop.ts` -- add `@flow middleware-rate-limit`
- `worker/src/routes/user.ts` -- add `@flow middleware-rate-limit`

**Details:**

Add `@flow middleware-rate-limit` to the JSDoc header of every file that imports or is protected by the rate limiter. The middleware file itself should list all flows it participates in:

```ts
/**
 * Rate limit middleware — D1-backed fixed-window counter.
 *
 * @flow middleware-rate-limit
 * @flow auth-register
 * @flow auth-login
 * @flow auth-refresh
 * @flow pull-execute
 * @flow shop-purchase
 * @flow user-daily-login
 */
```

### Step 11: Write Tests

**Files to create:**
- `worker/src/__tests__/rate-limit.test.ts` -- middleware tests

**Details:**

Tests should cover:

1. **Under-limit requests succeed**: Make N requests where N < limit, all should return 200.
2. **Over-limit requests get 429**: Make N+1 requests, the last should return 429 with `RATE_LIMITED` code.
3. **429 response includes correct headers**: `Retry-After`, `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`.
4. **Different users have independent counters**: User A hitting limit does not affect User B.
5. **Different endpoint groups are independent**: Hitting the pull rate limit does not affect auth.
6. **IP-based keying for auth**: Auth rate limit uses IP, not userId.
7. **Fail-open on D1 error**: If the rate limit table doesn't exist or D1 is down, requests still succeed.
8. **Window rollover**: After the window expires, the counter resets (test with time mocking).

Test pattern using the existing helpers:

```ts
import { describe, it, expect, beforeAll, beforeEach } from 'vitest'
import { env } from 'cloudflare:test'
import { applySchema, resetDatabase, registerUser, authPost, expectError, expectOk } from './helpers'

describe('Rate limiting', () => {
  beforeAll(async () => {
    await applySchema(env.DB)
  })

  beforeEach(async () => {
    await resetDatabase(env.DB)
    // Also clear rate limit counters between tests
    await env.DB.prepare('DELETE FROM rate_limit_counters').run()
  })

  describe('auth endpoints (IP-based, 5 req/min)', () => {
    it('allows 5 login attempts', async () => {
      // Register a user first, then attempt 5 logins -- all should succeed (or return INVALID_INPUT)
      // The key assertion: none should return 429
    })

    it('blocks the 6th login attempt with 429', async () => {
      // Make 6 login requests, the 6th should get RATE_LIMITED
    })
  })

  describe('pull endpoint (userId-based, 10 req/min)', () => {
    it('allows 10 pull requests per user', async () => { /* ... */ })
    it('blocks the 11th pull request', async () => { /* ... */ })
    it('does not cross-contaminate between users', async () => { /* ... */ })
  })

  describe('response headers', () => {
    it('includes X-RateLimit-* headers on success', async () => { /* ... */ })
    it('includes Retry-After header on 429', async () => { /* ... */ })
  })
})
```

Note: The test environment uses `@cloudflare/vitest-pool-workers` which provides a real D1 instance. The rate limit middleware will work against this real D1 in tests, no mocking needed for the DB layer.

Time-based tests (window rollover) may require mocking `Date.now()`. Use `vi.useFakeTimers()` from vitest.

## Database Changes

### New table: `rate_limit_counters`

```sql
CREATE TABLE IF NOT EXISTS rate_limit_counters (
  key TEXT PRIMARY KEY,
  count INTEGER DEFAULT 0,
  expires_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_rate_limit_expires ON rate_limit_counters(expires_at);
```

**Row growth estimate**: At peak (100 DAU, 5 endpoint groups), approximately 500 rows per minute window. With 2x window expiry and probabilistic cleanup, peak table size is ~1000-2000 rows. Well within D1 free tier limits.

**No foreign keys**: The key column is a denormalized composite string (`userId:group:windowTs`), not linked to the users table. This is intentional -- rate limit data is ephemeral and must not cascade-delete or create FK constraints that slow down user operations.

### Migration file

Create `worker/src/db/migration-rate-limiting.sql` with the CREATE TABLE and CREATE INDEX statements above.

Also append the same statements to the bottom of `worker/src/db/schema.sql` so fresh installations include the table.

## API Changes

### No new endpoints

Rate limiting is transparent middleware. Existing endpoints gain:

**New response status:**
- `429 Too Many Requests` with body `{ ok: false, error: { code: "RATE_LIMITED", message: "..." } }`

**New response headers (all endpoints):**
- `X-RateLimit-Limit: <max requests per window>`
- `X-RateLimit-Remaining: <requests left in current window>`
- `X-RateLimit-Reset: <unix timestamp when window resets>`

**New response header (429 only):**
- `Retry-After: <seconds until window resets>`

### Mobile client impact

The mobile API client (`apps/mobile/src/api/`) should handle 429 responses gracefully:
- Display a "please wait" message
- Use the `Retry-After` header to schedule automatic retry
- This is a mobile-team task, not part of this plan's implementation

## Engine Package Changes

No changes to `packages/engine/`. Rate limiting is a Worker-only concern (I/O, HTTP, D1). Pure game logic in the engine package is unaffected.

## Security Considerations

### Addressed threats

1. **Brute-force login attacks**: 5 req/min/IP on auth endpoints prevents credential stuffing. An attacker can try only 5 passwords per minute per source IP.

2. **Automated pull spam**: 10 req/min/user on pull endpoints prevents bots from mass-pulling. Combined with idempotency keys and the CHECK constraint on currency, this creates defense-in-depth.

3. **D1 query cost exhaustion**: General 100 req/min/user limit caps the total query volume any single actor can generate.

4. **Shop receipt spam**: 5 req/min/user prevents automated receipt validation attempts.

### Remaining attack surfaces

1. **Distributed attacks (many IPs)**: IP-based rate limiting for auth can be bypassed with a botnet. Mitigation: Cloudflare's free tier already includes L3/L4 DDoS protection. For L7, consider adding Cloudflare Turnstile (CAPTCHA) for registration as a future enhancement.

2. **User account sharing**: Multiple humans sharing one account's JWT would share the rate limit. This is acceptable -- it actually constrains abuse.

3. **Rate limit bypass via header spoofing**: The middleware uses `CF-Connecting-IP` which is set by Cloudflare's edge and cannot be spoofed by the client (unlike `X-Forwarded-For`). However, in local development (`wrangler dev`), `CF-Connecting-IP` may not be set. The fallback to `X-Forwarded-For` with IP extraction handles this.

### SECURITY.md checklist compliance

- [x] Request body validated with Zod schema -- N/A (middleware, no body)
- [x] All D1 queries use `.bind()` parameterization -- yes, key is bound
- [x] All JSON from D1 parsed with `safeParseJson()` -- N/A (no JSON columns in rate_limit_counters)
- [x] Multi-step mutations use `db.batch()` -- yes, INSERT + UPDATE in batch
- [x] Error responses don't leak SQL details -- yes, generic RATE_LIMITED message
- [x] Route has `authGuard` middleware (unless intentionally public) -- auth routes are intentionally public; pull/shop/user have authGuard

### Fail-open vs fail-closed

The middleware uses **fail-open**: if D1 queries for rate limiting fail (table missing, connection error, etc.), the request proceeds normally. Rationale:

- Rate limiting is a protective layer, not a business gate
- The primary security gates (CHECK constraints, idempotency keys, auth tokens) remain active regardless
- Fail-closed would mean a D1 hiccup blocks all users from the game
- Monitoring should alert on rate-limit query failures so they can be investigated

## Testing Strategy

### Unit tests (in `rate-limit.test.ts`)

| Test Case | What It Verifies |
|-----------|-----------------|
| 5 auth requests succeed, 6th blocked | IP-based rate limiting on auth |
| 10 pull requests succeed, 11th blocked | userId-based rate limiting on pull |
| Different users independent | Counter isolation by userId |
| Different groups independent | Counter isolation by endpoint group |
| 429 response shape | Correct error code, headers |
| Fail-open on DB error | Requests succeed if rate limit table is broken |
| Counter cleanup | Expired rows are deleted (force cleanup, verify row count) |
| Headers on success | X-RateLimit-* headers present on 200 responses |

### Integration tests (extend existing test files)

- Add a rate-limiting test to `pull.test.ts` that verifies the pull endpoint returns 429 after 10 rapid requests
- Add a rate-limiting test to `auth.test.ts` that verifies login returns 429 after 5 rapid attempts

### Edge cases

- Empty `CF-Connecting-IP` header (local dev, proxied requests)
- Concurrent requests in the same window (D1 batch atomicity)
- Window boundary crossing (time-based, may need fake timers)
- Very long IP strings (IPv6 representation)

## Integration Points

### Mobile app (`apps/mobile/`)
- The API client should handle 429 responses by showing a "please wait" message
- Use `Retry-After` header for automatic retry scheduling
- This is Person 3's responsibility; we just need to document the new response code

### CORS
- The `Retry-After` and `X-RateLimit-*` headers need to be listed in CORS `exposeHeaders` if the mobile client reads them via JavaScript. However, since the mobile app uses React Native's `fetch` (not browser fetch), CORS restrictions don't apply. No CORS changes needed.

### Existing error codes
- `RATE_LIMITED` is already defined in `packages/engine/src/api-types.ts` ErrorCode union. No type changes needed.

## Risks & Open Questions

### Risks

1. **D1 write amplification**: Every API request now generates 2-3 additional D1 queries (INSERT OR IGNORE + UPDATE + SELECT). At 100 DAU with ~20 req/user/day, this is ~4000-6000 extra queries/day -- well within D1 free tier (5M reads, 100K writes/day). At 100K DAU, this could approach limits and may need migration to KV or the Cloudflare Rate Limiting product.

2. **Clock skew between Worker instances**: Cloudflare Workers instances share the same D1 database but may have slightly different `Date.now()` values. The fixed-window approach tolerates small skew (up to 1-2 seconds) because windows are 60 seconds wide.

3. **Cold start penalty**: The first request in a new Worker instance incurs D1 connection overhead. The rate limit queries add ~2-5ms per request. This is negligible compared to the pull route's ~20-50ms total.

### Open Questions

1. **Should rate-limited 429 responses count toward the rate limit counter?** Current design: YES (the counter is incremented before the check). This is the standard approach -- it prevents an attacker from making limit+N requests where N are all rejected but "free." If this is undesirable, the implementation can be changed to check-then-increment (but this allows the attacker exactly 1 extra request per window).

2. **Should the general rate limiter (100/min) stack with endpoint-specific limiters?** Current design: YES (they run independently). A user making 10 pull requests also consumes 10 of their 100 general requests. This is the safer approach but means a user who hits the general limit is blocked from all endpoints, not just the one they're spamming.

3. **Production rate limit values**: The defaults (5/min auth, 10/min pull, 100/min general) are from BACKEND_PLAN.md. These should be validated against real usage patterns after launch. The `RATE_LIMIT_OVERRIDES` env var allows tuning without redeployment.

## File Manifest

Files listed in implementation order:

| # | File | Action | Description |
|---|------|--------|-------------|
| 1 | `worker/src/db/migration-rate-limiting.sql` | CREATE | New migration: rate_limit_counters table |
| 2 | `worker/src/db/schema.sql` | MODIFY | Append rate_limit_counters table definition |
| 3 | `worker/src/middleware/rate-limit.ts` | CREATE | Rate limit middleware, config, cleanup helper |
| 4 | `worker/src/index.ts` | MODIFY | Add general rate limiter, update Env type, add @flow tag |
| 5 | `worker/src/routes/auth.ts` | MODIFY | Add auth rate limiter, update @flow tag |
| 6 | `worker/src/routes/pull.ts` | MODIFY | Add pull rate limiter, remove TODO comment, add cleanup call, update @flow tag |
| 7 | `worker/src/routes/shop.ts` | MODIFY | Add purchase rate limiter, update @flow tag |
| 8 | `worker/src/routes/user.ts` | MODIFY | Add daily-login rate limiter, update @flow tag |
| 9 | `worker/src/__tests__/rate-limit.test.ts` | CREATE | Comprehensive rate limit tests |
| 10 | `worker/src/__tests__/helpers.ts` | MODIFY | Add rate_limit_counters to resetDatabase() table list |
