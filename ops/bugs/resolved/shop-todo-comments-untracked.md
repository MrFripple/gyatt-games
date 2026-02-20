## Status: RESOLVED (2026-02-14)
Resolved by plans: fix-shop-purchase-revenuecat-integration.md (v1), implement-revenuecat-mobile-iap-wiring.md

# Code Quality: TODO comments in shop routes not tracked as tickets

## Severity — **Low**
Best practice — TODO comments for Phase 4 work are embedded in code but not tracked in the planning system.

## Issue
`worker/src/routes/shop.ts:72` and `shop.ts:83-87` contain TODO comments for Phase 4 work (D1 pack loading, RevenueCat integration) that are not tracked in `ops/plans/` or `ops/bugs/`.

## Category — code-quality

## Locations
- `worker/src/routes/shop.ts:72` — TODO for D1 pack loading
- `worker/src/routes/shop.ts:83-87` — TODO for RevenueCat integration

## Recommended Fix
- **Size:** Small
- **Approach:** Create corresponding plans in `ops/plans/` for the Phase 4 shop work. These TODOs represent significant feature work, not quick fixes.

## Discovered By
Clean Code Sweeper Agent — 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Meta-ticket pointing to untracked work items. This is not a bug itself but a process issue. The Phase 4 shop work (pack loading from D1, RevenueCat integration) needs formal plans in the planning system
- **Recommendation:** Route to Planner Agent to review all shop TODO comments and create corresponding plan files in `ops/plans/`. Affected tickets: `critical-shop-purchase-stub-no-revenue.md` (RevenueCat) + additional plan for D1 pack loading
- **Blocked on:** Planner Agent reviewing shop.ts TODOs and creating formal Phase 4 shop implementation plans
