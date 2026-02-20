# Plan: Fix Shop Purchase — RevenueCat Integration

## Source Bug Ticket
`ops/bugs/critical-shop-purchase-stub-no-revenue.md`

## Status: completed

## Severity: Critical

## Root Cause
The purchase handler at `worker/src/routes/shop.ts:79-93` is a stub returning HTTP 501. No RevenueCat API call, no currency crediting, no transaction logging, no idempotency protection.

## Blast Radius

| File | Change Type | Risk |
|------|-------------|------|
| `worker/src/routes/shop.ts` | Replace stub with full implementation | High — payment logic |
| `worker/src/lib/validation.ts` | Add idempotency schema for purchases | Low — additive |
| `worker/src/db/schema.sql` | Add purchase_receipts table | Low — additive |
| `worker/src/index.ts` | Add REVENUECAT_API_KEY to Env type | Low — additive |
| `wrangler.toml` | Add REVENUECAT_API_KEY secret binding | Low — config |

## Implementation Steps

### Step 1: Add purchase_receipts table to schema

File: `worker/src/db/schema.sql`

```sql
CREATE TABLE IF NOT EXISTS purchase_receipts (
  receipt_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  product_id TEXT NOT NULL,
  amount_credited INTEGER NOT NULL,
  currency_type TEXT NOT NULL CHECK (currency_type IN ('free', 'premium')),
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  revenuecat_transaction_id TEXT,
  created_at TEXT DEFAULT (datetime('now'))
);
```

### Step 2: Add REVENUECAT_API_KEY to Env type

File: `worker/src/index.ts` — add to Env type:
```ts
REVENUECAT_API_KEY: string
```

### Step 3: Implement the purchase handler

File: `worker/src/routes/shop.ts` — replace lines 79-93 with:

1. Hash receipt for idempotency (SHA-256 via crypto.subtle)
2. Check purchase_receipts for existing receipt_hash (idempotent return)
3. Look up pack by product_id
4. Validate receipt with RevenueCat REST API (`POST https://api.revenuecat.com/v1/receipts`)
5. Atomic D1 batch: insert purchase_receipt + credit currency + log transaction
6. Handle UNIQUE constraint race condition (concurrent duplicate = idempotent success)
7. Return updated currency balance

Add helper:
```ts
async function hashReceipt(receipt: string): Promise<string> {
  const data = new TextEncoder().encode(receipt)
  const hash = await crypto.subtle.digest('SHA-256', data)
  return Array.from(new Uint8Array(hash), (b) => b.toString(16).padStart(2, '0')).join('')
}
```

## Blocked On
- RevenueCat API key: `wrangler secret put REVENUECAT_API_KEY`
- Person 5 should review RevenueCat response parsing

## Verification Checklist
- [ ] `pnpm typecheck` passes
- [ ] `pnpm test` passes
- [ ] POST /api/shop/purchase no longer returns 501
- [ ] Valid receipt returns credited currency
- [ ] Duplicate receipt returns same success (idempotent)
- [ ] Invalid receipt returns INVALID_RECEIPT 400
- [ ] Currency balance increases correctly
- [ ] Transaction record created

## Rollback
Revert shop.ts to 501 stub. purchase_receipts table is additive.
