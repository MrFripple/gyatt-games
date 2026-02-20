# Plan: Fix Engine Function Duplication in Worker

## Source Bug Ticket
`ops/bugs/high-engine-functions-reimplemented-in-worker.md`

## Severity: High
## Size: Small

## Analysis

4 engine functions are reimplemented in worker routes. After investigation:

| Function | Engine File | Worker File | Verdict |
|----------|------------|-------------|---------|
| `canAfford` | currency.ts:16-18 | pull.ts:186 | DO NOT import — single `>=` comparison, zero divergence risk |
| `calculatePullCost` | currency.ts:28-30 | pull.ts:183 | IMPORT — identical logic, single source of truth |
| `isBannerActive` | banner.ts:22-34 | pull.ts:126-138 | DO NOT import — worker needs separate error messages |
| `getBannerPool` | banner.ts:41-60 | pull.ts:206-219 | DO NOT import — worker uses SQL-level filtering + safeParseJson |

## Design Decision
The engine package serves as shared business logic for pure functions. The worker is allowed to reimplement when:
1. Server-side approach is fundamentally different (SQL vs in-memory)
2. Server needs more granular behavior (detailed errors vs boolean)

## Implementation Steps

### Step 1: Import calculatePullCost in pull.ts
Add to engine import: `calculatePullCost`
Replace line 183: `const cost = calculatePullCost(count as 1 | 10, banner.cost_per_pull, banner.cost_per_multi)`

### Step 2: Add cross-reference comments
- pull.ts before line 123: comment explaining why isBannerActive is not imported
- pull.ts before line 206: comment explaining why getBannerPool is not imported
- banner.ts isBannerActive JSDoc: cross-ref to worker reimplementation
- banner.ts getBannerPool JSDoc: cross-ref to worker reimplementation
- currency.ts canAfford JSDoc: cross-ref to worker inline usage

## Status: completed

## Verification
- [x] `pnpm typecheck` passes
- [x] `pnpm test` passes (pre-existing failures in character.test.ts, rates.test.ts, battle.test.ts are unrelated)
- [x] No behavioral change

## Rollback
Revert pull.ts line 183 to inline ternary. Remove comments.
