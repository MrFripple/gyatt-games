# Flow: idle-claim

> Claim passively accumulated idle rewards (gold + XP) based on time offline and highest stage cleared.

## Trigger

Player returns to the game and taps "Claim" on the idle rewards screen, or it auto-claims on login.

## Request

```
POST /api/idle/claim
Authorization: Bearer <jwt>
```

## Response

```json
{
  "ok": true,
  "data": {
    "gold": 2160,
    "xp": 1152,
    "hours_accumulated": 8.5,
    "was_capped": false
  }
}
```

## Reward Formula

```
gold_per_hour = highest_stage_number * 15
xp_per_hour = highest_stage_number * 8
max_accumulation = 12 hours
multiplier = account_level_multiplier(level)
```

### Account Level Multipliers

| Level | Multiplier |
|-------|-----------|
| 1-19 | 1.0x |
| 20-29 | 1.5x |
| 30-49 | 2.0x |
| 50+ | 3.0x |

### Example

Stage 12 cleared, 8 hours offline, account level 25:
- Gold: 12 * 15 * 8 * 1.5 = 2,160
- XP: 12 * 8 * 8 * 1.5 = 1,152

## Data Flow

```
Mobile (IdleRewardsScreen)
  └─ POST /api/idle/claim
      └─ worker/src/routes/idle.ts (idleRoutes.post('/claim'))
          ├─ Parallel queries:
          │   ├─ user_idle_state (last_claim_at, highest_stage_number)
          │   └─ user_progress (account_level)
          ├─ calculateIdleRewards(lastClaimAt, now, stageNum, accountLevel)
          └─ Atomic transaction:
              ├─ UPDATE user_idle_state SET last_claim_at = NOW()
              ├─ UPDATE users SET gold = gold + reward
              └─ INSERT transactions (audit log)
```

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/idle.ts` | Route handler, `calculateIdleRewards()`, account level multiplier |
| `worker/src/lib/db.ts` | `queryOne()`, `transaction()`, `generateId()` |
| `packages/engine/src/api-types.ts` | `IdleClaimResponse` |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `user_idle_state` |

## Related Flows

- `idle-preview` -- preview without claiming
- `campaign-stage-complete` -- updates `user_idle_state.highest_stage_number` on new highest clear
- `currency-earn` -- gold credited as reward
