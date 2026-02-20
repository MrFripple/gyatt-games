# Fix Plan: Implement Shop Purchase -- RevenueCat Receipt Validation (v2)

## Source Bug Ticket(s)
- `ops/bugs/critical-shop-purchase-stub-no-revenue.md`
- `ops/bugs/shop-todo-comments-untracked.md` (subsumed -- the TODOs at lines 75 and 86-87 describe exactly this work)

## Severity: Critical (monetization blocker -- zero revenue flows today)

## Supersedes
This plan supersedes `ops/plans/fix-shop-purchase-revenuecat-integration.md` (v1). That plan was a skeleton outline. This version provides exact code, covers the full client-to-server-to-RevenueCat-to-DB flow, addresses the packs-from-D1 TODO, and includes error handling for all RevenueCat failure modes.

---

## Root Cause Analysis

**File:** `/Users/work2021/gyatt-games/worker/src/routes/shop.ts`, lines 79-93
**Code:**
```ts
shopRoutes.post('/purchase', async (c) => {
  const parsed = ShopPurchaseSchema.safeParse(await c.req.json())
  if (!parsed.success) {
    return c.json({ ok: false, error: formatZodError(parsed.error) }, 400)
  }
  const _body = parsed.data

  // Phase 4 (Person 5): RevenueCat receipt validation not yet implemented.
  // Return 501 so clients know this isn't functional yet rather than
  // silently accepting any receipt and returning fake currency data.
  return c.json({
    ok: false,
    error: { code: 'NOT_IMPLEMENTED', message: 'Purchase validation is not yet available' },
  }, 501)
})
```

The purchase handler:
1. Validates input (correctly -- `ShopPurchaseSchema` checks `product_id`, `receipt`, `platform`)
2. Returns HTTP 501 immediately -- no receipt validation, no currency credit, no transaction logging

Additionally, the GET /packs endpoint at line 74 uses a hardcoded `MOCK_PACKS` array instead of loading from D1 (the TODO at line 75).

**What the client already does correctly:**
- `apps/mobile/src/screens/shop/ShopScreen.tsx` sends `{ product_id, receipt, platform }` via `usePurchase()` mutation
- `apps/mobile/src/api/useShop.ts` expects `ShopPurchaseResponse` with `{ currency_balance, credited }`
- `apps/mobile/src/stores/shop.ts` manages the purchase state machine (idle -> confirming -> purchasing -> success/error)
- The mobile client currently sends `'mock-receipt-' + Date.now()` as the receipt (line 81 of ShopScreen.tsx) -- this will need to be replaced with a real IAP receipt from `react-native-purchases` (that is a mobile-side task, not part of this backend plan)

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/worker/src/routes/shop.ts` | `shop-purchase`, `shop-list` | Replace stub purchase handler; add D1 pack loading | High -- payment logic |
| `zombie/worker/src/db/schema.sql` | `shop-purchase` | Add `purchase_receipts` and `currency_packs` tables | Low -- additive DDL |
| `zombie/worker/src/index.ts` | `shop-purchase` | Add `REVENUECAT_API_KEY` to `Env` type | Low -- additive |
| `zombie/worker/src/lib/validation.ts` | `shop-purchase` | No changes needed -- `ShopPurchaseSchema` already exists | None |
| `zombie/packages/engine/src/api-types.ts` | `shop-purchase` | No changes needed -- `ShopPurchaseRequest/Response` already correct | None |

**Client files that need NO changes:**
- `apps/mobile/src/api/useShop.ts` -- already sends the correct request shape and handles the correct response shape
- `apps/mobile/src/stores/shop.ts` -- already manages purchase state machine correctly
- `apps/mobile/src/screens/shop/ShopScreen.tsx` -- sends mock receipt today; will need updating when `react-native-purchases` IAP flow is integrated (separate mobile-side task)

---

## Solution Design

Implement the full purchase flow in three layers:

1. **Database schema:** Add `purchase_receipts` table (idempotency + audit trail) and `currency_packs` table (move packs from hardcoded array to D1)
2. **RevenueCat integration:** Validate receipts via RevenueCat REST API v1
3. **Atomic currency credit:** D1 batch with idempotency guard, currency credit, and transaction log

The pattern mirrors the existing pull route (`routes/pull.ts`) which already demonstrates:
- Idempotency via UNIQUE constraint inside a D1 batch
- Atomic currency operations with CHECK constraint protection
- Error handling that catches constraint violations and returns idempotent success

### Alternatives Considered
- **Alternative A: Validate directly with Apple/Google store APIs.** Rejected. RevenueCat is specified in `PLAN.md` and `BACKEND_PLAN.md`. It provides a unified API across both stores, handles subscription management, and provides analytics. Direct store validation is more complex and duplicates RevenueCat's functionality.
- **Alternative B: Webhook-based validation (RevenueCat posts to us).** Rejected for initial implementation. Webhooks are fire-and-forget -- if the webhook delivery fails, the user doesn't get their currency. Receipt validation via REST API gives synchronous confirmation. Webhooks can be added later for subscription management and reconciliation.
- **Alternative C: Keep packs hardcoded.** Partially acceptable for MVP, but loading from D1 enables theme-specific pack configurations and admin-managed pricing. Since we are already touching shop.ts, fixing both TODOs together reduces future churn.

---

## Implementation Steps

### Step 1: Add database tables

**File:** `/Users/work2021/gyatt-games/worker/src/db/schema.sql`

**Append to end of file:**
```sql
-- ---------------------------------------------------------------------------
-- Shop — Currency packs and purchase receipts
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS currency_packs (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  currency_type TEXT NOT NULL CHECK (currency_type IN ('free', 'premium')),
  amount INTEGER NOT NULL CHECK (amount > 0),
  price_cents INTEGER NOT NULL CHECK (price_cents > 0),
  product_id TEXT NOT NULL UNIQUE,
  bonus_label TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS purchase_receipts (
  receipt_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  product_id TEXT NOT NULL,
  pack_id TEXT NOT NULL REFERENCES currency_packs(id),
  amount_credited INTEGER NOT NULL,
  currency_type TEXT NOT NULL CHECK (currency_type IN ('free', 'premium')),
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  revenuecat_transaction_id TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_purchase_receipts_user
  ON purchase_receipts(user_id);
```

**Why:**
- `purchase_receipts.receipt_hash` is the PRIMARY KEY -- the UNIQUE constraint provides the idempotency guard. If two concurrent requests race, the second INSERT fails on the constraint, and the D1 batch rolls back.
- `currency_packs` enables theme-specific pack definitions loaded via the seed script, replacing the hardcoded `MOCK_PACKS` array.
- `sort_order` controls display ordering in the shop UI.
- `is_active` allows soft-disabling packs without deleting rows.

**Also create a migration file for existing databases:**

**File:** `/Users/work2021/gyatt-games/worker/src/db/migration-phase4-shop.sql`
```sql
-- Phase 4: Shop tables
-- Run: npx wrangler d1 execute zombie-gacha-db --local --file=src/db/migration-phase4-shop.sql

CREATE TABLE IF NOT EXISTS currency_packs (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  currency_type TEXT NOT NULL CHECK (currency_type IN ('free', 'premium')),
  amount INTEGER NOT NULL CHECK (amount > 0),
  price_cents INTEGER NOT NULL CHECK (price_cents > 0),
  product_id TEXT NOT NULL UNIQUE,
  bonus_label TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS purchase_receipts (
  receipt_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  product_id TEXT NOT NULL,
  pack_id TEXT NOT NULL REFERENCES currency_packs(id),
  amount_credited INTEGER NOT NULL,
  currency_type TEXT NOT NULL CHECK (currency_type IN ('free', 'premium')),
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  revenuecat_transaction_id TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_purchase_receipts_user
  ON purchase_receipts(user_id);

-- Seed default packs
INSERT OR IGNORE INTO currency_packs (id, name, currency_type, amount, price_cents, product_id, bonus_label, sort_order) VALUES
  ('pack-001', 'Handful of Gems', 'premium', 60,   99,   'com.zombiegacha.gems.60',   NULL,         1),
  ('pack-002', 'Pouch of Gems',   'premium', 330,  499,  'com.zombiegacha.gems.330',  '10% bonus',  2),
  ('pack-003', 'Chest of Gems',   'premium', 1000, 1499, 'com.zombiegacha.gems.1000', '15% bonus',  3),
  ('pack-004', 'Vault of Gems',   'premium', 3500, 4999, 'com.zombiegacha.gems.3500', '20% bonus',  4),
  ('pack-005', 'Dragon''s Hoard',  'premium', 8000, 9999, 'com.zombiegacha.gems.8000', '25% bonus',  5);
```

---

### Step 2: Add REVENUECAT_API_KEY to Env type

**File:** `/Users/work2021/gyatt-games/worker/src/index.ts`

**Before (lines 50-56):**
```ts
export type Env = {
  DB: D1Database
  ART_BUCKET: R2Bucket
  JWT_SECRET: string
  ENVIRONMENT: string
  ALLOWED_ORIGINS: string
}
```

**After:**
```ts
export type Env = {
  DB: D1Database
  ART_BUCKET: R2Bucket
  JWT_SECRET: string
  ENVIRONMENT: string
  ALLOWED_ORIGINS: string
  /** RevenueCat REST API key for IAP receipt validation */
  REVENUECAT_API_KEY: string
}
```

**Why:** The purchase handler needs the RevenueCat API key from environment bindings. This follows the existing pattern (JWT_SECRET, ALLOWED_ORIGINS are also env-bound secrets). The key must be set via `wrangler secret put REVENUECAT_API_KEY`.

---

### Step 3: Rewrite shop.ts with full implementation

**File:** `/Users/work2021/gyatt-games/worker/src/routes/shop.ts`

Replace the entire file with:

```ts
/**
 * Shop routes -- currency packs and IAP purchase validation.
 *
 * GET /packs     -- Available currency packs with prices (from D1)
 * POST /purchase -- Validate IAP receipt via RevenueCat, credit currency
 *
 * OWNERSHIP NOTE: This file is shared between backend (us) and monetization dev (Person 5).
 *
 * @flow shop-list
 * @flow shop-purchase
 */

import { Hono } from 'hono'
import type { Env, Variables } from '../index'
import type { CurrencyPack } from '@zombie-gacha/engine'
import { authGuard } from '../middleware/auth'
import { ShopPurchaseSchema, formatZodError, safeParseJson } from '../lib/validation'

export const shopRoutes = new Hono<{ Bindings: Env; Variables: Variables }>()

shopRoutes.use('*', authGuard)

// ---------------------------------------------------------------------------
// Hardcoded fallback packs (used if D1 table is empty or query fails)
// ---------------------------------------------------------------------------

const FALLBACK_PACKS: CurrencyPack[] = [
  {
    id: 'pack-001',
    name: 'Handful of Gems',
    currency_type: 'premium',
    amount: 60,
    price_cents: 99,
    product_id: 'com.zombiegacha.gems.60',
    bonus_label: null,
  },
  {
    id: 'pack-002',
    name: 'Pouch of Gems',
    currency_type: 'premium',
    amount: 330,
    price_cents: 499,
    product_id: 'com.zombiegacha.gems.330',
    bonus_label: '10% bonus',
  },
  {
    id: 'pack-003',
    name: 'Chest of Gems',
    currency_type: 'premium',
    amount: 1000,
    price_cents: 1499,
    product_id: 'com.zombiegacha.gems.1000',
    bonus_label: '15% bonus',
  },
  {
    id: 'pack-004',
    name: 'Vault of Gems',
    currency_type: 'premium',
    amount: 3500,
    price_cents: 4999,
    product_id: 'com.zombiegacha.gems.3500',
    bonus_label: '20% bonus',
  },
  {
    id: 'pack-005',
    name: "Dragon's Hoard",
    currency_type: 'premium',
    amount: 8000,
    price_cents: 9999,
    product_id: 'com.zombiegacha.gems.8000',
    bonus_label: '25% bonus',
  },
]

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/** SHA-256 hash of receipt string for idempotency key */
async function hashReceipt(receipt: string): Promise<string> {
  const data = new TextEncoder().encode(receipt)
  const hash = await crypto.subtle.digest('SHA-256', data)
  return Array.from(new Uint8Array(hash), (b) => b.toString(16).padStart(2, '0')).join('')
}

/** Validate a receipt with RevenueCat REST API v1 */
async function validateWithRevenueCat(
  apiKey: string,
  receipt: string,
  productId: string,
  platform: 'ios' | 'android',
  userId: string,
): Promise<{
  valid: boolean
  transactionId: string | null
  errorMessage: string | null
}> {
  try {
    const response = await fetch('https://api.revenuecat.com/v1/receipts', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${apiKey}`,
        'X-Platform': platform,
      },
      body: JSON.stringify({
        app_user_id: userId,
        fetch_token: receipt,
        product_id: productId,
      }),
    })

    if (!response.ok) {
      const errorBody = await response.text()
      console.error('RevenueCat validation failed:', response.status, errorBody)
      return {
        valid: false,
        transactionId: null,
        errorMessage: response.status === 401
          ? 'Receipt validation service unavailable'
          : 'Receipt validation failed',
      }
    }

    const data = await response.json() as {
      subscriber?: {
        non_subscriptions?: Record<string, Array<{
          id: string
          purchase_date: string
          store: string
        }>>
      }
    }

    // Check that the product appears in non_subscriptions (one-time purchases)
    const purchases = data.subscriber?.non_subscriptions?.[productId]
    if (!purchases || purchases.length === 0) {
      return {
        valid: false,
        transactionId: null,
        errorMessage: 'Product not found in receipt',
      }
    }

    // Use the most recent purchase transaction ID
    const latestPurchase = purchases[purchases.length - 1]
    return {
      valid: true,
      transactionId: latestPurchase.id,
      errorMessage: null,
    }
  } catch (err) {
    console.error('RevenueCat API error:', err)
    return {
      valid: false,
      transactionId: null,
      errorMessage: 'Receipt validation service unavailable',
    }
  }
}

// ---------------------------------------------------------------------------
// GET /packs — Available currency packs
// ---------------------------------------------------------------------------

shopRoutes.get('/packs', async (c) => {
  try {
    const result = await c.env.DB.prepare(
      `SELECT id, name, currency_type, amount, price_cents, product_id, bonus_label
       FROM currency_packs
       WHERE is_active = 1
       ORDER BY sort_order ASC`,
    ).all<CurrencyPack>()

    if (result.results && result.results.length > 0) {
      return c.json({ ok: true, data: { packs: result.results } })
    }
  } catch (err) {
    console.error('Failed to load packs from D1:', err)
  }

  // Fallback to hardcoded packs if D1 is empty or fails
  return c.json({ ok: true, data: { packs: FALLBACK_PACKS } })
})

// ---------------------------------------------------------------------------
// POST /purchase — Validate IAP receipt and credit currency
// ---------------------------------------------------------------------------

shopRoutes.post('/purchase', async (c) => {
  const parsed = ShopPurchaseSchema.safeParse(await c.req.json())
  if (!parsed.success) {
    return c.json({ ok: false, error: formatZodError(parsed.error) }, 400)
  }

  const { product_id, receipt, platform } = parsed.data
  const userId = c.get('userId')

  // 1. Look up the pack by product_id
  const pack = await c.env.DB.prepare(
    'SELECT id, currency_type, amount FROM currency_packs WHERE product_id = ? AND is_active = 1',
  ).bind(product_id).first<{ id: string; currency_type: 'free' | 'premium'; amount: number }>()

  if (!pack) {
    // Also check fallback packs if D1 table is empty
    const fallbackPack = FALLBACK_PACKS.find((p) => p.product_id === product_id)
    if (!fallbackPack) {
      return c.json({
        ok: false,
        error: { code: 'NOT_FOUND', message: 'Unknown product' },
      }, 404)
    }
    // Use fallback pack data -- but this path should be temporary
    return await processPurchase(c, userId, receipt, platform, product_id, {
      id: fallbackPack.id,
      currency_type: fallbackPack.currency_type,
      amount: fallbackPack.amount,
    })
  }

  return await processPurchase(c, userId, receipt, platform, product_id, pack)
})

/** Core purchase logic extracted for reuse between D1 and fallback pack paths */
async function processPurchase(
  c: any,
  userId: string,
  receipt: string,
  platform: 'ios' | 'android',
  productId: string,
  pack: { id: string; currency_type: 'free' | 'premium'; amount: number },
) {
  // 2. Hash receipt for idempotency
  const receiptHash = await hashReceipt(receipt)

  // 3. Check if this receipt was already processed (idempotent return)
  const existing = await c.env.DB.prepare(
    'SELECT amount_credited, currency_type FROM purchase_receipts WHERE receipt_hash = ?',
  ).bind(receiptHash).first<{ amount_credited: number; currency_type: string }>()

  if (existing) {
    // Receipt already processed -- return success (idempotent)
    const user = await c.env.DB.prepare(
      'SELECT free_currency, premium_currency FROM users WHERE id = ?',
    ).bind(userId).first<{ free_currency: number; premium_currency: number }>()

    return c.json({
      ok: true,
      data: {
        currency_balance: {
          free: user?.free_currency ?? 0,
          premium: user?.premium_currency ?? 0,
        },
        credited: existing.amount_credited,
      },
    })
  }

  // 4. Validate receipt with RevenueCat
  const validation = await validateWithRevenueCat(
    c.env.REVENUECAT_API_KEY,
    receipt,
    productId,
    platform,
    userId,
  )

  if (!validation.valid) {
    return c.json({
      ok: false,
      error: {
        code: 'INVALID_RECEIPT',
        message: validation.errorMessage ?? 'Receipt validation failed',
      },
    }, 400)
  }

  // 5. Atomic D1 batch: insert receipt + credit currency + log transaction
  const currencyColumn = pack.currency_type === 'premium' ? 'premium_currency' : 'free_currency'

  try {
    await c.env.DB.batch([
      // Idempotency guard -- UNIQUE constraint on receipt_hash prevents double-credit
      c.env.DB.prepare(
        `INSERT INTO purchase_receipts (receipt_hash, user_id, product_id, pack_id, amount_credited, currency_type, platform, revenuecat_transaction_id)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      ).bind(
        receiptHash,
        userId,
        productId,
        pack.id,
        pack.amount,
        pack.currency_type,
        platform,
        validation.transactionId,
      ),

      // Credit currency
      c.env.DB.prepare(
        `UPDATE users SET ${currencyColumn} = ${currencyColumn} + ? WHERE id = ?`,
      ).bind(pack.amount, userId),

      // Transaction log
      c.env.DB.prepare(
        `INSERT INTO transactions (id, user_id, type, currency_type, amount, description)
         VALUES (?, ?, 'shop_purchase', ?, ?, ?)`,
      ).bind(
        crypto.randomUUID(),
        userId,
        pack.currency_type,
        pack.amount,
        `Purchased ${pack.id} via ${platform}`,
      ),
    ])
  } catch (err: unknown) {
    // Check if this is a UNIQUE constraint violation (concurrent duplicate)
    const errMessage = err instanceof Error ? err.message : String(err)
    if (errMessage.includes('UNIQUE constraint failed') || errMessage.includes('receipt_hash')) {
      // Race condition -- another request already processed this receipt
      // Return idempotent success
      const user = await c.env.DB.prepare(
        'SELECT free_currency, premium_currency FROM users WHERE id = ?',
      ).bind(userId).first<{ free_currency: number; premium_currency: number }>()

      return c.json({
        ok: true,
        data: {
          currency_balance: {
            free: user?.free_currency ?? 0,
            premium: user?.premium_currency ?? 0,
          },
          credited: pack.amount,
        },
      })
    }

    // Unexpected DB error -- log and return generic error
    console.error('Purchase batch failed:', errMessage)
    return c.json({
      ok: false,
      error: { code: 'INTERNAL_ERROR', message: 'Purchase processing failed' },
    }, 500)
  }

  // 6. Fetch updated balance and return
  const updatedUser = await c.env.DB.prepare(
    'SELECT free_currency, premium_currency FROM users WHERE id = ?',
  ).bind(userId).first<{ free_currency: number; premium_currency: number }>()

  return c.json({
    ok: true,
    data: {
      currency_balance: {
        free: updatedUser?.free_currency ?? 0,
        premium: updatedUser?.premium_currency ?? 0,
      },
      credited: pack.amount,
    },
  })
}
```

**Why this approach:**

1. **Idempotency is defense-in-depth:** The receipt hash is checked BEFORE calling RevenueCat (fast path for retries), AND the INSERT is inside the D1 batch (defense against concurrent requests). This matches the pull route's idempotency pattern.

2. **RevenueCat validation is synchronous:** The client gets immediate confirmation. Webhook-based validation can be added later for subscription management.

3. **Fallback packs are retained:** If the `currency_packs` table is empty (e.g., migration not yet run), the hardcoded array provides a working fallback. The packs endpoint tries D1 first, falls back to hardcoded.

4. **Transaction logging reuses the existing `transactions` table** (already used by pull route and daily login). This provides a unified audit trail.

5. **Currency column is parameterized** via the pack's `currency_type` to support both free and premium currency packs. The column name is interpolated safely (only two possible values from a CHECK constraint) -- it is NOT user input.

6. **Error handling follows SECURITY.md rules:** D1 errors are logged internally and return generic `INTERNAL_ERROR`. RevenueCat errors return `INVALID_RECEIPT` without leaking internal details.

---

## Verification Checklist

- [ ] Run migration: `npx wrangler d1 execute zombie-gacha-db --local --file=src/db/migration-phase4-shop.sql`
- [ ] Set RevenueCat key: `wrangler secret put REVENUECAT_API_KEY` (for local dev, add to `.dev.vars`)
- [ ] `pnpm typecheck` passes
- [ ] `pnpm test` passes
- [ ] GET `/api/shop/packs` returns packs from D1 (5 packs, ordered by sort_order)
- [ ] POST `/api/shop/purchase` with a valid receipt returns `{ ok: true, data: { currency_balance, credited } }`
- [ ] POST `/api/shop/purchase` no longer returns HTTP 501
- [ ] Duplicate receipt returns the same success response (idempotent)
- [ ] Invalid receipt returns `{ ok: false, error: { code: 'INVALID_RECEIPT' } }` with HTTP 400
- [ ] Unknown product_id returns `{ ok: false, error: { code: 'NOT_FOUND' } }` with HTTP 404
- [ ] Currency balance increases by the correct amount after purchase
- [ ] Transaction row is created in `transactions` table
- [ ] Receipt hash row is created in `purchase_receipts` table
- [ ] `ShopPurchaseResponse` shape matches `packages/engine/src/api-types.ts` (`{ currency_balance: { free, premium }, credited }`)

## Rollback Plan

1. Revert `worker/src/routes/shop.ts` to the 501 stub version
2. Revert `worker/src/index.ts` to remove `REVENUECAT_API_KEY` from Env type
3. The `currency_packs` and `purchase_receipts` tables are additive DDL -- they don't affect existing functionality if left in place

## Follow-up Items

- **Mobile IAP integration:** `ShopScreen.tsx` currently sends `'mock-receipt-' + Date.now()`. This must be replaced with the real IAP receipt from `react-native-purchases`. This is Person 5's / Agent 6's responsibility.
- **Webhook reconciliation:** Add a `/api/shop/webhook` endpoint for RevenueCat server-to-server notifications (subscription renewals, refunds, revocations). This is Phase 4.5 work.
- **Pack management:** The `currency_packs` table supports `is_active` toggling and `sort_order`. A future admin endpoint or seed script update can manage pack availability without code changes.
- **Seed script:** Update `tools/seed.ts` or add a shop-specific seed to populate `currency_packs` from theme JSON. Currently the migration file seeds them directly.
- **Close subsumed ticket:** `ops/bugs/shop-todo-comments-untracked.md` is resolved by this plan -- all TODO comments in shop.ts are addressed (D1 pack loading and RevenueCat integration).
- **Rate limiting:** The purchase endpoint should have its own rate limit (e.g., 10/min) to prevent abuse. The global rate limit (100/min) applies, but a tighter per-user limit is prudent for payment endpoints.
