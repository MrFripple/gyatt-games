# Bug: Campaign /complete creates two transaction records using the same transactionId for gold

## Severity -- **Low**
In the `/complete` route, the gold reward transaction audit log reuses the `transactionId` variable (line 749), while the brains reward uses `generateId()` (line 741). If both gold and brains rewards are credited in the same battle completion, the gold transaction will use a pre-generated ID that may collide with future IDs, though the risk is negligible given the ID generation strategy. The real issue is inconsistent ID generation patterns.

## Symptom
If a battle awards both gold and brains (e.g., first-clear bonus), two transaction records are inserted. The brains record gets a fresh `generateId()`, but the gold record uses the pre-allocated `transactionId` from line 664. This works but is inconsistent and could cause confusion in audit logs.

## Root Cause
`/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts` lines 664 and 747-750:

```ts
// Line 664
const transactionId = generateId()

// Line 741 (brains)
[generateId(), userId, 'battle_reward', 'free', brainsReward, battle_id]

// Line 749 (gold)
[transactionId, userId, 'battle_reward', 'free', goldReward, battle_id]
```

Both records use `currency_type: 'free'` which is incorrect for gold -- gold is not free_currency. The gold transaction should have a distinct currency_type if the schema supports it, or at minimum use a fresh ID.

Additionally, the gold transaction is logged with `currency_type: 'free'` but gold is a separate currency (the `users.gold` column) -- not `free_currency`. This makes audit trail queries unreliable.

## Category -- backend

## Fix
1. Use `generateId()` for both transactions
2. Use an appropriate currency type for gold (e.g., 'gold' if the enum supports it, or log gold separately)

- **Size:** Small (1 file, 2-3 line changes)

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:664` -- pre-generated ID
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:747-750` -- gold transaction log

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Complete a stage that awards both gold and brains (first-clear of any stage)
2. Query `SELECT * FROM transactions WHERE reference_id = ?` with the battle_id
3. Observe: brains record has correct fresh ID; gold record uses pre-allocated ID; both have `currency_type: 'free'` even though gold is a separate currency.

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `worker/src/routes/campaign.ts:750` -- Replaced pre-allocated `transactionId` with `generateId()` for the gold transaction audit log, matching the pattern used for brains.
  - `worker/src/routes/campaign.ts:669` -- Removed unused `const transactionId = generateId()` declaration.
  - `worker/src/routes/campaign.ts:746` -- Added comment documenting that `currency_type: 'free'` is incorrect for gold but the `cost_type_enum` only supports `'free' | 'premium'`. A schema migration is needed to add a `'gold'` value.
- **Verification:** typecheck pass, all tests pass. Gold transactions now use fresh unique IDs.
- **Remaining:** The `currency_type: 'free'` for gold transactions needs a schema migration to `cost_type_enum` to add `'gold'`. This is outside the scope of a small bug fix.
