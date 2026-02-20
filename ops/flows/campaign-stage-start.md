# Flow: campaign-stage-start

> Start a campaign battle — validates team, deducts stamina, creates battle session, returns battle data with seed.

## Trigger

Player taps "Start Battle" on a stage in the campaign screen after selecting a team of 4 characters.

## Request

```
POST /api/campaign/start
Authorization: Bearer <jwt>
```

```json
{
  "stage_id": "1-5",
  "team_ids": ["char-1", "char-2", "char-3", "char-4"],
  "formation": {
    "char-1": "front_left",
    "char-2": "front_right",
    "char-3": "back_left",
    "char-4": "back_right"
  },
  "idempotency_key": "uuid-v4"
}
```

## Response

```json
{
  "ok": true,
  "data": {
    "battle_id": "...",
    "seed": 1234567890,
    "player_team": [...],
    "enemies": [...],
    "boss": { ... },
    "stage_info": {
      "turn_limit": 20,
      "turn_soft_limit": 15,
      "waves": 1,
      "recommended_power": 500
    },
    "synergy_bonuses": [...],
    "stamina_spent": 6,
    "stamina_remaining": 114
  }
}
```

## Data Flow

```
Mobile (CampaignScreen)
  └─ POST /api/campaign/start
      └─ worker/src/routes/campaign.ts (campaignRoutes.post('/start'))
          ├─ Validate input via CampaignStartSchema (worker/src/lib/validation.ts)
          ├─ Check idempotency key cache
          ├─ Load stage data from stages table
          ├─ Check prerequisites (previous stage cleared) via stageIdToNumber()
          ├─ Verify user owns all 4 team characters (JOIN inventory + characters)
          ├─ Compute current stamina via computeCurrentStamina() (worker/src/lib/stamina.ts)
          ├─ Check stamina >= stage.stamina_cost
          ├─ Build player team with level scaling (stat_at_level formula)
          ├─ Generate battle seed via crypto.getRandomValues()
          ├─ Calculate synergy bonuses (element counts + balanced comp)
          └─ Atomic transaction:
              ├─ Claim idempotency key
              ├─ Deduct stamina (UPDATE users SET stamina = ...)
              └─ Create battle_sessions row (status = 'in_progress')
```

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/campaign.ts` | Route handler, team building, synergy calc |
| `worker/src/lib/validation.ts` | `CampaignStartSchema`, `safeParseJson()`, `formatZodError()` |
| `worker/src/lib/stamina.ts` | `computeCurrentStamina()`, `STAMINA_CONFIG` |
| `worker/src/lib/db.ts` | `query()`, `queryOne()`, `transaction()`, `generateId()` |
| `worker/src/middleware/auth.ts` | `authGuard` (JWT verification) |
| `packages/engine/src/api-types.ts` | `CampaignStartRequest`, `CampaignStartResponse` |
| `packages/engine/src/battle-types.ts` | `StageData`, `FormationPosition`, `SynergyBonus` |
| `packages/engine/src/stage.ts` | `stageIdToNumber()`, `canAttemptStage()` (server duplicates these) |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `stages`, `battle_sessions`, `user_stage_progress` |

## Error Codes

| Code | Trigger |
|------|---------|
| `INVALID_INPUT` | Zod validation failure, stage ID format wrong, missing team members |
| `NOT_FOUND` | Stage not found, user not found |
| `STAGE_LOCKED` | Previous stage not cleared |
| `INSUFFICIENT_STAMINA` | Not enough stamina (includes concurrent race detection via CHECK constraint) |
| `INTERNAL_ERROR` | Transaction failure |

## Security Notes

- Stamina deducted atomically in transaction (CHECK constraint prevents going negative)
- Idempotency key claimed inside transaction (prevents double stamina deduction)
- Battle seed generated server-side via `crypto.getRandomValues()` (not `Math.random()`)
- Team character ownership verified via DB join (not trusted from client)
- Stage prerequisites computed server-side from `user_stage_progress`

## Related Flows

- `stamina-deduct` -- stamina consumption mechanics
- `formation-synergy` -- team synergy bonus calculation
- `campaign-stage-complete` -- battle result submission after this flow
- `battle-execute` -- client-side battle simulation using the seed from this flow
