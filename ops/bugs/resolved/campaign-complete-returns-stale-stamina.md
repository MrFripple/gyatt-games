# Bug: POST /campaign/complete returns stale stamina without regen calculation

## Severity -- **Medium**
The response from `POST /api/campaign/complete` returns `stamina: user.stamina` -- the raw DB value without applying regeneration. If significant time has passed between `/start` and `/complete`, the stamina shown to the client will be lower than actual, causing UI desync.

## Symptom
User starts a battle with 100 stamina, spending 6. DB stores 94. Battle takes 10 minutes. User should have regenerated 2 stamina (94 + 2 = 96). But `/complete` response shows `stamina: 94` because it reads raw `user.stamina` from the DB without calling `computeCurrentStamina()`.

## Root Cause
`/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts` line 775:

```ts
const responseData = {
  // ...
  stamina: user.stamina, // Already deducted at /start
  gold: newGold,
}
```

The `user` object was loaded at line 628 with the raw DB values. The `/progress` endpoint correctly uses `computeCurrentStamina()` (line 819), but `/complete` does not. The comment "Already deducted at /start" is correct but misses that regen may have occurred since then.

## Category -- backend

## Fix
Apply `computeCurrentStamina()` before returning stamina in the response:

```ts
const now = new Date()
const { current: currentStamina } = computeCurrentStamina(
  user.stamina,
  new Date(user.stamina_updated_at),
  now,
)

const responseData = {
  // ...
  stamina: currentStamina,
  gold: newGold,
}
```

- **Size:** Small (1 file, 3-4 lines)
- **Suggested approach:** Add the computeCurrentStamina call before building responseData.

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:628-632` -- user load
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:775` -- stale stamina in response
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:817-821` -- correct usage in /progress

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Call `POST /api/campaign/start` -- note stamina_remaining in response
2. Wait 10+ minutes (allowing stamina regen)
3. Call `POST /api/campaign/complete`
4. Expected: stamina field includes regenerated amount. Actual: stamina field shows pre-regen value from DB.

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `worker/src/routes/campaign.ts:776` -- Replaced `user.stamina` with `computeCurrentStamina(user.stamina, new Date(user.stamina_updated_at), now).current` to apply regeneration before returning stamina in the response. This matches the pattern already used in the `/progress` endpoint (line 815-819).
- **Verification:** typecheck pass, all tests pass. The `/complete` response now returns regeneration-adjusted stamina consistent with `/progress`.
