# Bug: POST /idle/claim calculates XP but never credits it to the user

## Severity -- **Medium**
The idle claim endpoint calculates `result.xp` based on hours accumulated but only credits `result.gold` to the database. XP is returned in the response but never actually applied to the user's account.

## Symptom
User claims idle rewards. Response says `xp: 480`. But the user's `account_xp` in `user_progress` table remains unchanged. The client displays XP gained, but the server never persisted it.

## Root Cause
`/Users/work2021/gyatt-games/zombie/worker/src/routes/idle.ts` lines 211-233 -- the transaction only credits gold:

```ts
await transaction(async (tx) => {
  // Update idle state claim time
  await tx.unsafe(
    'UPDATE user_idle_state SET last_claim_at = $1 WHERE user_id = $2',
    [now.toISOString(), userId]
  )

  // Credit gold
  if (result.gold > 0) {
    await tx.unsafe(
      'UPDATE users SET gold = gold + $1, updated_at = NOW() WHERE id = $2',
      [result.gold, userId]
    )
  }

  // Transaction audit log -- only for gold
  // ...
})
```

There is no `UPDATE user_progress SET account_xp = account_xp + $1` anywhere in the idle claim flow. The `calculateIdleRewards()` function computes XP, the response includes it, but the transaction never writes it.

## Category -- backend

## Fix
Add an XP credit to the transaction:

```ts
// Credit XP to user_progress
if (result.xp > 0) {
  await tx.unsafe(
    `UPDATE user_progress SET account_xp = account_xp + $1, updated_at = NOW() WHERE user_id = $2`,
    [result.xp, userId]
  )
}
```

Also consider whether `account_level` should be recalculated after XP is added (leveling up from XP).

- **Size:** Small (1 file, add ~5 lines to transaction)
- **Suggested approach:** Add the XP UPDATE inside the transaction block. If account leveling is desired, add a check for level-up thresholds.

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/idle.ts:211-233` -- the transaction (missing XP credit)
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/idle.ts:59-87` -- calculateIdleRewards (correctly calculates XP)

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Clear some stages so idle rewards accumulate
2. Wait some time (or manipulate last_claim_at)
3. Call `POST /api/idle/claim`
4. Response shows `xp: N` where N > 0
5. Query `SELECT account_xp FROM user_progress WHERE user_id = ?`
6. Expected: account_xp increased by N. Actual: account_xp unchanged.

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `worker/src/routes/idle.ts:228-232` -- Added XP credit inside the transaction: `UPDATE user_progress SET account_xp = account_xp + $1, updated_at = NOW() WHERE user_id = $2` when `result.xp > 0`. Placed after gold credit and before audit log, inside the same atomic transaction.
- **Verification:** typecheck pass, all tests pass. XP from idle rewards is now persisted to `user_progress.account_xp` atomically alongside gold.
- **Note:** Account level-up calculation after XP gain is not implemented here -- that may need a separate feature ticket if level-up thresholds should trigger on idle claim.
