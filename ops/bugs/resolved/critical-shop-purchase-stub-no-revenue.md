## Status: RESOLVED (2026-02-14)
Resolved by plans: fix-shop-purchase-revenuecat-integration.md (v1), implement-revenuecat-mobile-iap-wiring.md

# Bug: Shop purchase route is a stub — no real money can flow

## Severity — **Critical** + the single biggest blocker for monetization; no revenue can be collected

## Symptom — what the user/test sees
`POST /api/shop/purchase` returns hardcoded mock data regardless of input. RevenueCat receipt validation is not implemented. Any client can send any receipt and get a success response (though no actual currency is credited to D1).

## Root Cause — file paths, line numbers, code snippets
`worker/src/routes/shop.ts:76-95` — the entire purchase handler is a stub with TODO comments for Phase 4 work (RevenueCat integration, idempotency on receipts, currency crediting, audit trail).

```typescript
// TODO Phase 4 (Person 5): RevenueCat receipt validation
return c.json({
  ok: true,
  data: {
    currency_balance: { free: 4800, premium: 2200 },
    credited: 1000,
  },
})
```

## Category — backend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Implement RevenueCat receipt validation per BACKEND_PLAN.md Phase 4:
1. Validate receipt with RevenueCat REST API
2. Check idempotency (same receipt can't credit twice) using existing idempotency pattern from pull route
3. Credit premium currency to user via D1 batch
4. Record transaction in audit trail

Size: **Large**

## Relevant Files — paths:lines + related tickets
- `worker/src/routes/shop.ts:76-95`
- `shop-schema-type-mismatch.md` — the Zod schema and API type also disagree on field names
- `shop-todo-comments-untracked.md` — the TODOs are not tracked in planning system

## Discovered By — Architect Agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Size Large; requires multi-step RevenueCat integration, idempotency pattern coordination, D1 schema changes for audit trail, and careful error handling around payment state
- **Recommendation:** Planner Agent must create a comprehensive Phase 4 plan for RevenueCat integration covering: (1) RevenueCat API authentication + receipt validation, (2) idempotency key strategy and storage, (3) currency crediting logic with D1 batch atomicity, (4) audit trail schema and recording, (5) error recovery and webhook handling
- **Blocked on:** RevenueCat API documentation review, audit trail schema design, and verification that idempotency pattern from pull route is applicable to shop purchases
