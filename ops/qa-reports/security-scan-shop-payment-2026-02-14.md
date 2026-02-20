# Security Scan Report: Shop & Payment System

**Date:** 2026-02-14
**Scope:** All shop/payment code — worker routes, mobile integration, state, types, tests
**Scanner:** Security Scanner Agent (Claude Opus 4.6)

---

## CRITICAL Findings

None.

---

## HIGH Findings

### H1. Receipt field has no max-length constraint in Zod schema

**File:** `/zombie/worker/src/lib/validation.ts:113`
**Code:**
```ts
receipt: z.string().min(1, 'receipt is required'),
```

**Risk:** The `receipt` field only has a `.min(1)` constraint — no `.max()`. A malicious client could send a multi-megabyte string as the receipt value. This string is then:
1. Passed to `hashReceipt()` which encodes it and runs SHA-256 — CPU cost scales with size
2. Sent to RevenueCat API in the subscriber lookup comparison
3. Stored in memory during the request lifecycle

An attacker with a valid auth token could send many requests with enormous receipt strings to exhaust Worker CPU time or cause memory pressure, especially under the 5/min rate limit (5 requests x large payload = meaningful resource consumption).

**Fix:** Add a reasonable max-length constraint. RevenueCat transaction identifiers are typically 36-character UUIDs or similar short strings:
```ts
receipt: z.string().min(1, 'receipt is required').max(512, 'receipt too long'),
```

### H2. product_id field has no max-length constraint in Zod schema

**File:** `/zombie/worker/src/lib/validation.ts:112`
**Code:**
```ts
product_id: z.string().min(1, 'product_id is required'),
```

**Risk:** Same pattern as H1. The `product_id` is used in the RevenueCat URL path via `encodeURIComponent` and in the D1 `INSERT INTO purchase_receipts`. While D1 has implicit limits and RevenueCat would reject nonsensical product IDs, there is no server-side length bound. More critically, the `product_id` is echoed in the error response on line 271:

```ts
error: { code: 'NOT_FOUND', message: `Unknown product: ${product_id}` },
```

An attacker sending a very long `product_id` would get it echoed back in the error message. While this is JSON (not HTML, so no XSS), it increases response size and could be used for response-based DoS.

**Fix:** Add max-length and consider not echoing user input:
```ts
product_id: z.string().min(1, 'product_id is required').max(128, 'product_id too long'),
```
And change the error message:
```ts
error: { code: 'NOT_FOUND', message: 'Unknown product' },
```

### H3. REVENUECAT_API_KEY not present in .dev.vars — local purchase testing impossible

**File:** `/zombie/worker/.dev.vars`
**Current contents:**
```
JWT_SECRET=local-dev-secret-change-in-production
ENVIRONMENT=development
ALLOWED_ORIGINS=http://localhost:5173
```

**Risk:** The `REVENUECAT_API_KEY` is not in `.dev.vars`, which means:
1. Local `POST /purchase` always returns 500 ("Purchase validation is not available")
2. The SECURITY.md production checklist does not mention `wrangler secret put REVENUECAT_API_KEY`
3. Developers may be tempted to hardcode a test key somewhere or skip validation during development

**Impact:** This is more of a deployment readiness gap than an active vulnerability. However, it increases the risk of secrets being mishandled during the inevitable "why doesn't purchase work locally" debugging session.

**Fix:**
1. Add a placeholder to `.dev.vars`: `REVENUECAT_API_KEY=your-revenuecat-secret-key-here`
2. Add to SECURITY.md production checklist: `- [ ] wrangler secret put REVENUECAT_API_KEY`
3. Document in worker/CLAUDE.md env vars table

---

## MEDIUM Findings

### M1. Race condition window between RevenueCat validation and D1 batch

**File:** `/zombie/worker/src/routes/shop.ts:276-349`

**Risk:** There is a time window between step 6 (RevenueCat validation, line 278) and step 8 (D1 batch INSERT, line 349) where two concurrent requests with the same valid receipt could both pass RevenueCat validation but only one would succeed at the D1 batch. This is **handled correctly** — the UNIQUE constraint catches it and the catch handler returns idempotent success. However, both requests still make a RevenueCat API call, which:
1. Doubles external API usage
2. Could hit RevenueCat rate limits under high concurrency

The idempotency check at step 4 (line 229) catches most duplicates, but a truly simultaneous pair of requests could both miss the SELECT.

**Mitigation in place:** The D1 UNIQUE constraint + catch handler properly prevents double-crediting. This is a performance concern, not a correctness bug.

**Suggestion:** Consider adding a short-lived in-memory lock (e.g., a `Map` or Cloudflare Durable Object) on the receipt hash between steps 3 and 8 to prevent redundant RevenueCat calls.

### M2. Idempotent race response returns `credited: creditAmount` instead of actual credited amount

**File:** `/zombie/worker/src/routes/shop.ts:355-371`

**Code (in the UNIQUE constraint catch handler):**
```ts
return c.json({
  ok: true,
  data: {
    currency_balance: { ... },
    credited: creditAmount,  // <-- this is the local variable from THIS request
  },
})
```

**Risk:** When a concurrent duplicate receipt hits the UNIQUE constraint catch handler, the response uses `creditAmount` from the current request's pack lookup, not the actual amount that was credited by the winning request. If an attacker crafts a request with the same receipt but a different `product_id`, `creditAmount` could be wrong in the response (though no actual currency manipulation occurs since the batch rolled back). This is a data integrity issue in the response, not an exploitable vulnerability.

**Fix:** Query `purchase_receipts` in the catch handler to get the actual `amount_credited`:
```ts
const existing = await queryOne<{ amount_credited: number }>(
  db, 'SELECT amount_credited FROM purchase_receipts WHERE receipt_hash = ?', [receiptHash]
)
return c.json({
  ok: true,
  data: {
    currency_balance: { ... },
    credited: existing?.amount_credited ?? creditAmount,
  },
})
```

### M3. Step 9 balance calculation uses stale pre-batch user data

**File:** `/zombie/worker/src/routes/shop.ts:382-385`

**Code:**
```ts
const newBalance = {
  free: currencyType === 'free' ? user.free_currency + creditAmount : user.free_currency,
  premium: currencyType === 'premium' ? user.premium_currency + creditAmount : user.premium_currency,
}
```

**Risk:** The `user` object was fetched at step 7 (line 303) before the D1 batch. If another request (e.g., a gacha pull deducting currency) runs between step 7 and step 8, the returned balance will be stale — it will not reflect the concurrent deduction. This could cause the mobile client to display an incorrect balance until the next query invalidation.

**Severity is medium because:** No actual currency is created or destroyed incorrectly — the D1 `UPDATE users SET premium_currency = premium_currency + ?` is correct and atomic. The issue is only in the response data. The mobile client will self-correct on the next user query.

**Fix:** After the batch succeeds, re-query the user's current balance:
```ts
const updatedUser = await queryOne<{ free_currency: number; premium_currency: number }>(
  db, 'SELECT free_currency, premium_currency FROM users WHERE id = ?', [userId]
)
```

### M4. Error message in ShopScreen may leak internal error details

**File:** `/zombie/apps/mobile/src/screens/shop/ShopScreen.tsx:116`

**Code:**
```ts
failPurchase(
  err instanceof Error ? err.message : 'Purchase failed',
)
```

**Risk:** If the native IAP flow throws an unexpected error (e.g., a RevenueCat SDK internal error with debug info), the raw `err.message` is stored in the shop store's `purchaseError` and could be displayed to the user. In practice, RevenueCat SDK errors are usually user-friendly, but there's no sanitization layer.

**Fix:** Map known error codes to user-friendly messages and use a generic fallback for unknown errors:
```ts
const message = err instanceof Error ? err.message : 'Purchase failed'
const userMessage = message.includes('userCancelled') ? '' :
  message.includes('NETWORK') ? 'Network error, please try again' :
  'Purchase failed. Please try again.'
failPurchase(userMessage)
```

---

## LOW / INFO Findings

### L1. Math.random() used in rate-limit cleanup (non-security context)

**File:** `/zombie/worker/src/middleware/rate-limit.ts:98`

**Code:**
```ts
if (Math.random() < 0.01) {
```

**Risk:** `Math.random()` is used to probabilistically trigger rate limit cleanup. This is explicitly NOT a security context — it's a performance optimization to avoid running a DELETE on every request. The SECURITY.md rules about `Math.random()` apply to game logic (pulls, rarity rolls), not infrastructure utilities.

**Verdict:** Acceptable use. No change needed.

### L2. RevenueCat userId in URL path is the internal user ID

**File:** `/zombie/worker/src/routes/shop.ts:127`

**Code:**
```ts
`https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(userId)}`
```

**Risk:** The `userId` (from JWT) is used as the RevenueCat subscriber ID. This is correct and properly `encodeURIComponent`-encoded to prevent URL injection. However, if the RevenueCat `appUserID` on the mobile side (set via `Purchases.logIn(userId)`) ever diverges from the backend JWT `userId`, validation will fail silently.

**Current mitigation:** The mobile `identifyUser(userId)` call in the auth flow (via `auth.ts` store) keeps them in sync.

**Suggestion:** Add a comment in `shop.ts` noting this dependency.

### L3. D1 database_id for dev environment is committed in wrangler.toml

**File:** `/zombie/worker/wrangler.toml:54`

**Code:**
```toml
database_id = "e3d42ad3-58e6-4bab-8a5a-d45560f4e475"
```

**Risk:** The D1 database ID for the `dev` environment is committed to git. D1 database IDs are not secrets (they cannot be used for unauthorized access without Cloudflare account credentials), but they are infrastructure identifiers that expose the internal resource topology.

**Note:** The user's global CLAUDE.md memory has an explicit rule about not committing infrastructure IDs. The production `database_id` is correctly set to `TODO_REPLACE_AFTER_CREATION`.

**Fix:** Replace with a placeholder or move to a non-committed config:
```toml
database_id = "TODO_REPLACE_WITH_DEV_DB_ID"
```

### L4. Default API URL hardcoded in mobile client

**File:** `/zombie/apps/mobile/src/api/client.ts:26`

**Code:**
```ts
const DEFAULT_API_URL = 'https://zombie-gacha-api-dev.gyattgames.workers.dev'
```

**Risk:** The dev API URL is hardcoded as a fallback. This is a dev convenience, not a secret. However, if the Expo config fails to load, production builds could accidentally hit the dev API.

**Suggestion:** In production builds, fail closed instead of falling back to dev:
```ts
const DEFAULT_API_URL = __DEV__
  ? 'https://zombie-gacha-api-dev.gyattgames.workers.dev'
  : '' // Force Expo config in production
```

### L5. No test for RevenueCat API server error (5xx)

**File:** `/zombie/worker/src/__tests__/shop.test.ts`

**Gap:** The tests cover:
- Auth required
- Missing fields (Zod validation)
- Unknown product_id
- Valid purchase + currency credit
- Idempotent duplicate receipt
- Receipt theft (different user)
- Invalid receipt (RevenueCat no match)

But they do NOT test:
- RevenueCat returning 500/503 (should return INTERNAL_ERROR, not crash)
- RevenueCat returning 400-level errors (should return INVALID_RECEIPT)
- Concurrent duplicate receipt (UNIQUE constraint race)
- Missing REVENUECAT_API_KEY (should return 500)

**Fix:** Add these test cases:
```ts
it('returns 500 when RevenueCat is unavailable', ...)
it('returns 500 when REVENUECAT_API_KEY is not configured', ...)
it('handles UNIQUE constraint race as idempotent success', ...)
```

### L6. SECURITY.md production checklist missing REVENUECAT_API_KEY

**File:** `/zombie/SECURITY.md:125-131`

**Current checklist:**
```
- [ ] `wrangler secret put JWT_SECRET`
- [ ] `wrangler secret put ALLOWED_ORIGINS`
- [ ] `ENVIRONMENT` set to `production`
- [ ] `.dev.vars` is NOT deployed
- [ ] D1 database created
- [ ] Run `pnpm typecheck` and `pnpm test`
```

**Missing:** `wrangler secret put REVENUECAT_API_KEY`

**Fix:** Add to the checklist:
```
- [ ] `wrangler secret put REVENUECAT_API_KEY` (RevenueCat secret API key for IAP validation)
```

---

## Good Practices Observed

### GP1. Server-side receipt validation architecture is sound
The entire purchase flow correctly delegates real-money validation to RevenueCat's server-side API. The mobile client never sends raw App Store/Play Store receipts — it sends the RevenueCat `transactionIdentifier`, and the server verifies it exists in the subscriber's history. This is the recommended architecture from RevenueCat's documentation.

### GP2. Receipt idempotency is correctly implemented
The SHA-256 hash of the receipt + UNIQUE PRIMARY KEY on `purchase_receipts.receipt_hash` + atomic D1 batch is the textbook correct approach. The receipt claim INSERT is the first statement in the batch (matching the pattern documented in SECURITY.md for idempotency keys inside transactions). Duplicate receipts return cached success without double-crediting.

### GP3. Receipt theft prevention works
The handler correctly checks `existingReceipt.user_id !== userId` when a receipt hash already exists (line 241). User A cannot use User B's receipt to credit themselves.

### GP4. All D1 queries use parameterized `.bind()`
No SQL injection risk — every database query uses prepared statements with `.bind()` parameter binding. No string concatenation in any SQL query across the entire shop route.

### GP5. Pack definitions are server-authoritative
Currency amounts and prices are defined in `MOCK_PACKS` on the server (shop.ts:37-83). The client cannot send a desired currency amount. The server looks up the pack by `product_id` and uses the server-side `pack.amount`. A compromised client sending `product_id: 'com.zombiegacha.gems.60'` will always get exactly 60 gems, regardless of what else it sends.

### GP6. Rate limiting is in place
The `shopPurchaseRateLimit` middleware (5 requests/minute per user) is applied before the purchase handler. This prevents brute-force receipt reuse attempts and limits RevenueCat API abuse.

### GP7. Auth guard protects all shop routes
`shopRoutes.use('*', authGuard)` on line 31 ensures both GET /packs and POST /purchase require valid JWT authentication. The auth middleware properly validates Bearer tokens via HMAC-SHA256.

### GP8. RevenueCat API key is properly managed as a secret
The `REVENUECAT_API_KEY` is declared in the Env type, referenced via `c.env.REVENUECAT_API_KEY`, and is NOT present in `wrangler.toml`, `.dev.vars`, or any git-tracked file. The route fails fast with a 500 if the key is missing (line 215-221).

### GP9. Mobile RevenueCat key is the public SDK key
The mobile app correctly uses `REVENUECAT_PUBLIC_KEY` (via Expo config extra), which is the client-side public key intended for the SDK. The server-side secret key is separate. The `.env` file's comment correctly notes "safe to commit -- this is the *public* key."

### GP10. Error responses do not leak SQL or internal details
All D1 batch errors are caught and logged internally (`console.error`), with generic error codes returned to the client (`INTERNAL_ERROR`, `INVALID_RECEIPT`). The RevenueCat validation error is also sanitized — the raw status/message from RevenueCat is never exposed to the client.

### GP11. Mobile client is purely a display layer for currency
The shop store (`stores/shop.ts`) manages only UI state (purchase phase, selected pack, tab navigation). Currency balances come from the user store, which is updated from server responses (`setCurrencyBalance(data.currency_balance)`). There is no client-side currency manipulation.

### GP12. Type safety spans the full stack
`ShopPurchaseRequest` and `ShopPurchaseResponse` are defined in the shared `api-types.ts` and used by both the worker route and the mobile API hook. This prevents request/response shape drift between client and server.

### GP13. Transaction audit logging
Every purchase creates a `transactions` table entry with `type: 'purchase'`, the credited amount, and `reference_id: receiptHash` for full traceability. This provides an audit trail for revenue reconciliation.

### GP14. Test coverage includes critical attack vectors
The test suite covers: auth requirements, input validation, valid purchase flow, idempotent duplicate receipt, and receipt theft prevention (different user same receipt).

---

## Summary

| Severity | Count | Key Issues |
|----------|-------|------------|
| CRITICAL | 0 | -- |
| HIGH | 3 | Receipt/product_id no max-length; REVENUECAT_API_KEY not in .dev.vars |
| MEDIUM | 4 | Stale balance response; race response data; error message leak; RevenueCat double-call |
| LOW/INFO | 6 | Missing tests; missing checklist item; dev DB ID in git; Math.random ok |

**Overall Assessment:** The shop/payment system is well-architected with strong security fundamentals. The receipt validation flow, idempotency, atomicity, and auth patterns are all correctly implemented following the project's documented security rules. The findings are primarily hardening improvements (input length limits, response data accuracy, test coverage gaps) rather than exploitable vulnerabilities. No real-money theft or double-spend vectors were identified.
