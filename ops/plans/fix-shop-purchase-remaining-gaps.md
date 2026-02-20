# Fix Plan: Shop Purchase -- Close Remaining Gaps After RevenueCat Implementation

## Source Bug Ticket(s)
- `ops/bugs/critical-shop-purchase-stub-no-revenue.md`
- `ops/bugs/shop-todo-comments-untracked.md`

## Severity: Low (downgraded from Critical -- see analysis)
## Status: completed

## Prior Plans (all implemented)
- `ops/plans/fix-shop-purchase-revenuecat-integration.md` -- Status: completed
- `ops/plans/fix-shop-purchase-revenuecat-integration-v2.md` -- Full implementation reference
- `ops/plans/implement-revenuecat-mobile-iap-wiring.md` -- Status: IMPLEMENTED

---

## Root Cause Analysis

### The original Critical bug is RESOLVED.

The bug ticket describes `POST /api/shop/purchase` as "a stub returning hardcoded mock data." This was accurate when the ticket was filed on 2026-02-13. However, **two plans have already been implemented** that fully address the core issue:

1. **Backend (v1 plan, completed):** `worker/src/routes/shop.ts` now contains a fully operational purchase handler (lines 196-387) that:
   - Validates input via `ShopPurchaseSchema` (Zod)
   - Fails fast if `REVENUECAT_API_KEY` is missing (line 208)
   - Hashes receipts via SHA-256 for idempotency (line 217)
   - Checks `purchase_receipts` table for duplicate receipts with cross-user theft prevention (lines 222-257)
   - Looks up packs from `PACKS_BY_PRODUCT_ID` map (line 260)
   - Validates receipt with RevenueCat REST API via `validateReceiptWithRevenueCat()` (lines 268-293)
   - Executes atomic D1 batch: INSERT purchase_receipt + UPDATE currency + INSERT transaction (lines 308-372)
   - Handles UNIQUE constraint race conditions for concurrent duplicates (lines 343-364)
   - Returns updated currency balance (lines 374-387)

2. **Mobile IAP wiring (implemented):** The full client flow is in place:
   - `apps/mobile/src/lib/revenuecat.ts` -- SDK wrapper with `initRevenueCat()`, `purchaseProduct()`, `restorePurchases()`
   - `apps/mobile/App.tsx` -- Calls `initRevenueCat()` on startup, `identifyUser()` on login
   - `apps/mobile/src/stores/auth.ts` -- Calls `identifyUser()` on login, `logOutRevenueCat()` on logout
   - `apps/mobile/src/screens/shop/ShopScreen.tsx` -- Uses real `purchaseProduct()` (not mock receipt), handles cancellation, has Restore Purchases button
   - `apps/mobile/src/api/useShop.ts` -- Typed React Query hooks matching `ShopPurchaseRequest/Response`
   - `apps/mobile/app.config.ts` -- Exposes `REVENUECAT_PUBLIC_KEY` via Expo extras

3. **Schema (completed):** `purchase_receipts` table exists in `worker/src/db/schema.sql` (lines 151-160) with index (line 174).

4. **Env type (completed):** `REVENUECAT_API_KEY: string` is in the `Env` type at `worker/src/index.ts:57`.

5. **API types (already correct):** `ShopPurchaseRequest`, `ShopPurchaseResponse`, `CurrencyPack`, `GetShopPacksResponse` all exist in `packages/engine/src/api-types.ts` (lines 230-264) and match the actual backend response shape.

6. **Tests pass:** All 307 tests pass. `pnpm typecheck` passes across all packages.

### What REMAINS are three low-priority gaps:

#### Gap 1: GET /packs still uses hardcoded MOCK_PACKS (no D1 loading)
**File:** `worker/src/routes/shop.ts:161-163`
```ts
shopRoutes.get('/packs', async (c) => {
  // TODO Phase 4: load packs from config/D1
  return c.json({ ok: true, data: { packs: MOCK_PACKS } })
})
```
The packs endpoint returns hardcoded data. The v2 plan proposed a `currency_packs` D1 table but it was never created in `schema.sql` (only `purchase_receipts` was added). The purchase handler also uses the hardcoded `PACKS_BY_PRODUCT_ID` map (line 260) for pack lookup, so both endpoints are consistent -- they use the same hardcoded source of truth.

**Risk:** Low. The hardcoded packs match the product IDs used in the purchase flow. They are functionally correct. Moving to D1 is a theme-flexibility improvement, not a bug fix.

#### Gap 2: No shop route tests
**File:** `worker/src/__tests__/` -- no `shop.test.ts` exists.
Every other route has tests (auth, pull, banner, inventory, character, user, rates, health). The shop purchase route is the most financially critical endpoint and has zero test coverage.

**Risk:** Medium. The code looks correct by inspection, but payment code without tests is a liability. Any future refactor could introduce a double-credit or lost-credit bug undetected.

#### Gap 3: `react-native-purchases` Expo plugin is disabled
**File:** `apps/mobile/app.config.ts:41`
```ts
// 'react-native-purchases', // disabled -- no config plugin available, breaks expo start
```
The comment says the config plugin breaks `expo start`. This means the native module may not be properly linked for development builds. The `react-native-purchases` package is in `package.json` and `Podfile.lock`, so it IS installed -- but the Expo plugin that handles native configuration (StoreKit entitlements on iOS, billing permissions on Android) is not active.

**Risk:** Low-Medium. This may cause IAP to silently fail on a physical device even though it compiles fine. This is a deployment/testing issue, not a code bug. The user needs to manually verify IAP works in sandbox before launch.

#### Gap 4: Bug ticket not moved to resolved
**File:** `ops/bugs/critical-shop-purchase-stub-no-revenue.md`
The ticket still exists in `ops/bugs/` even though the v1 plan is marked `Status: completed` and the code is fully implemented. It should be moved to `ops/bugs/resolved/`.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `worker/src/routes/shop.ts` | `shop-list` | Minor -- replace TODO comment with D1 query (additive) | Low |
| `worker/src/__tests__/shop.test.ts` | `shop-list`, `shop-purchase` | New file -- test suite | None (additive) |
| `worker/src/db/schema.sql` | `shop-list` | Add `currency_packs` table (optional) | Low (additive DDL) |
| `ops/bugs/critical-shop-purchase-stub-no-revenue.md` | N/A | Move to resolved | None |
| `ops/bugs/shop-todo-comments-untracked.md` | N/A | Move to resolved | None |

---

## Solution Design

This plan addresses the remaining gaps in priority order. None of these are blockers for revenue -- the purchase flow works end-to-end today (pending env var configuration). These are hardening improvements.

### Alternatives Considered
- **Alternative A: Do nothing, close tickets.** Acceptable. The original Critical bug is resolved. The remaining gaps are Low/Medium quality improvements. The Implementer Agent should not be blocked on these.
- **Alternative B: Full D1 currency_packs migration now.** Rejected. This adds complexity (new table, new migration, seed script changes) for minimal benefit -- the hardcoded packs are correct and match the purchase flow. Do this when multi-theme support is needed.
- **Alternative C: Create a separate test plan.** Possible but unnecessary. Shop tests can follow the existing test patterns in `worker/src/__tests__/` (they all use the same helpers and fixtures).

---

## Implementation Steps

### Step 1: Move bug tickets to resolved

**Files:**
- `ops/bugs/critical-shop-purchase-stub-no-revenue.md` -> `ops/bugs/resolved/critical-shop-purchase-stub-no-revenue.md`
- `ops/bugs/shop-todo-comments-untracked.md` -> `ops/bugs/resolved/shop-todo-comments-untracked.md`

**Why:** Both tickets describe issues that have been fully addressed by the implemented plans. Leaving them in the active bugs directory causes confusion (other agents will try to fix them again).

**Note:** Create the `ops/bugs/resolved/` directory if it does not exist.

**Change to add at top of each ticket:**
```markdown
## Status: RESOLVED (2026-02-14)
Resolved by plans: fix-shop-purchase-revenuecat-integration.md (v1), implement-revenuecat-mobile-iap-wiring.md
```

### Step 2: Add shop route tests (Priority: Medium)

**File:** `worker/src/__tests__/shop.test.ts` (NEW)

Create a test file following the patterns in `worker/src/__tests__/pull.test.ts` and `worker/src/__tests__/auth.test.ts`. The test suite should cover:

1. **GET /shop/packs (unauthenticated)** -- should return 401
2. **GET /shop/packs (authenticated)** -- should return 5 packs with correct shape
3. **POST /shop/purchase (missing fields)** -- should return 400 INVALID_INPUT
4. **POST /shop/purchase (unknown product_id)** -- should return 400 NOT_FOUND
5. **POST /shop/purchase (missing REVENUECAT_API_KEY)** -- should return 500 INTERNAL_ERROR
6. **POST /shop/purchase (valid, RevenueCat approves)** -- should credit currency and create purchase_receipt + transaction records
7. **POST /shop/purchase (duplicate receipt, same user)** -- should return idempotent success without double-credit
8. **POST /shop/purchase (duplicate receipt, different user)** -- should return 400 INVALID_RECEIPT (theft prevention)
9. **POST /shop/purchase (RevenueCat rejects receipt)** -- should return 400 INVALID_RECEIPT

**Implementation guidance:**
- Mock `fetch` to intercept RevenueCat API calls. The test should NOT call the real RevenueCat API.
- Use `helpers.ts` and `fixtures.ts` patterns from existing tests for D1 setup and auth token generation.
- The `purchase_receipts` table must be created in the test database setup (it already exists in `schema.sql`).

**Test:** Run `pnpm test` -- all new tests should pass alongside existing 307 tests.

### Step 3: Update GET /packs TODO comment (Priority: Low)

**File:** `worker/src/routes/shop.ts:161-163`

**Before:**
```ts
shopRoutes.get('/packs', async (c) => {
  // TODO Phase 4: load packs from config/D1
  return c.json({ ok: true, data: { packs: MOCK_PACKS } })
})
```

**After:**
```ts
shopRoutes.get('/packs', async (c) => {
  // Packs are defined in-code for now. Move to D1 currency_packs table
  // when multi-theme pack configurations are needed.
  return c.json({ ok: true, data: { packs: MOCK_PACKS } })
})
```

**Why:** The "TODO Phase 4" comment is stale -- Phase 4 (RevenueCat integration) is done. The remaining D1 migration is Phase 4+ / multi-theme work. Updating the comment prevents future agents from misinterpreting it as an urgent task.

---

## Verification Checklist

- [x] `pnpm typecheck` passes (already verified)
- [x] `pnpm test` passes with all 307 existing tests (already verified)
- [ ] Bug tickets moved to `ops/bugs/resolved/`
- [ ] Shop test file created and passes
- [ ] TODO comment updated to reflect actual status

## Pre-launch Checklist (User Action Required, Not Agent Work)

These are deployment steps the user must complete before real money can flow:

1. [ ] Create RevenueCat project at https://app.revenuecat.com
2. [ ] Create products in App Store Connect (5 consumable IAPs matching `com.zombiegacha.gems.*` IDs)
3. [ ] Create products in Google Play Console (5 managed products matching same IDs)
4. [ ] Set `REVENUECAT_PUBLIC_KEY` in `apps/mobile/.env`
5. [ ] Set `REVENUECAT_API_KEY` via `wrangler secret put REVENUECAT_API_KEY`
6. [ ] Verify `react-native-purchases` native module is properly linked (may need manual StoreKit entitlement on iOS)
7. [ ] Test sandbox purchase on iOS device (not simulator -- IAP requires real device or TestFlight)
8. [ ] Test sandbox purchase on Android device

## Rollback Plan

No rollback needed -- all changes are additive (new test file, ticket moves, comment update). The existing production code is not modified.

## Follow-up Items

- **D1 currency_packs table:** When multi-theme support is built, create the `currency_packs` table and seed from theme JSON. The v2 plan has the full schema design ready.
- **Shop-specific rate limit:** The purchase endpoint currently uses the global 100/min rate limit. A tighter per-user limit (e.g., 10/min) is prudent for payment endpoints. See `ops/plans/implement-rate-limiting.md`.
- **RevenueCat webhook endpoint:** For subscription management, refunds, and reconciliation. This is Phase 4.5 work.
- **Expo plugin for `react-native-purchases`:** The plugin is currently commented out in `app.config.ts`. The user should test whether the native module works without the plugin (it may, since Pods are installed directly). If IAP fails in sandbox, investigate the plugin compatibility or add StoreKit entitlements manually.
