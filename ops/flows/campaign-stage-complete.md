# Flow: campaign-stage-complete

> Submit battle result, validate against seed, calculate star rating, award rewards, update progression.

## Trigger

Battle simulation completes on the client side (victory, defeat, or timeout). Client submits the result.

## Request

```
POST /api/campaign/complete
Authorization: Bearer <jwt>
```

```json
{
  "battle_id": "...",
  "result": "victory",
  "turns_used": 8,
  "allies_survived": 4,
  "seed": 1234567890,
  "event_checkpoints": [
    { "turn": 4, "ally_hp_sum": 3200, "enemy_hp_sum": 100, "total_damage": 2400 }
  ]
}
```

## Response (Victory)

```json
{
  "ok": true,
  "data": {
    "stars": 3,
    "rewards": {
      "gold": 150,
      "brains": 50,
      "first_clear_bonus": { "gold": 100, "brains": 50 },
      "star_3_bonus": { "brains": 25 }
    },
    "is_first_clear": true,
    "new_highest_stage": "1-5",
    "unlocked_features": ["campaign", "gacha", "team_formation", "leveling", "speed_2x", "idle_rewards"],
    "unlocked_speed_tier": 2,
    "stamina": 114,
    "gold": 1250
  }
}
```

## Data Flow

```
Mobile (BattleScreen)
  └─ POST /api/campaign/complete
      └─ worker/src/routes/campaign.ts (campaignRoutes.post('/complete'))
          ├─ Validate input via CampaignCompleteSchema
          ├─ Load battle session (verify status = 'in_progress')
          ├─ Validate seed matches session.seed
          ├─ Plausibility check: allies_survived <= team_size
          ├─ Calculate star rating (server-authoritative)
          ├─ Load stage rewards from stages.rewards_json
          ├─ Check if first clear (from user_stage_progress)
          ├─ Determine gold and brains rewards
          ├─ Check for new highest stage and feature unlocks
          └─ Atomic transaction:
              ├─ Update battle_sessions (status, result, stars, turns_used)
              ├─ Upsert user_stage_progress (best_stars, clear_count)
              ├─ Upsert user_progress (highest_stage_cleared, speed_tier)
              ├─ Upsert user_idle_state (highest_stage_number)
              ├─ Credit gold (UPDATE users SET gold = gold + ...)
              ├─ Credit brains (UPDATE users SET free_currency = free_currency + ...)
              └─ Insert transaction audit logs
```

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/campaign.ts` | Route handler, star rating, reward calculation, progression update |
| `worker/src/lib/validation.ts` | `CampaignCompleteSchema`, `safeParseJson()` |
| `worker/src/lib/db.ts` | `query()`, `queryOne()`, `transaction()`, `generateId()` |
| `packages/engine/src/api-types.ts` | `CampaignCompleteRequest`, `CampaignCompleteResponse` |
| `packages/engine/src/stage.ts` | `stageIdToNumber()`, `getUnlockedFeatures()`, `getSpeedTierUnlocked()` (server duplicates) |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `battle_sessions`, `user_stage_progress`, `user_progress`, `user_idle_state` |

## Star Rating Logic

Server-authoritative. Calculated in `calculateStarRating()`:

| Stars | Condition |
|-------|-----------|
| 3 | No deaths AND turns <= softLimit (75% of turnLimit) |
| 2 | 0-1 deaths AND turns <= turnLimit |
| 1 | Cleared but 2+ deaths |
| 0 | Defeat / timeout (turns >= turnLimit) |

## Error Codes

| Code | Trigger |
|------|---------|
| `INVALID_INPUT` | Validation failure, seed mismatch, allies_survived > team_size |
| `BATTLE_NOT_FOUND` | No battle session with that ID for this user |
| `BATTLE_ALREADY_COMPLETE` | Battle session already has status != 'in_progress' |
| `NOT_FOUND` | User not found |
| `INTERNAL_ERROR` | Transaction failure, stage data missing |

## Security Notes

- Star rating is server-authoritative (not trusted from client)
- Seed is validated against the session (prevents submitting fake results)
- All rewards granted in a single atomic transaction
- Feature unlocks computed from stage clears (server-side, not from client)
- Idle state updated on new highest stage (for idle reward calculation)

## Related Flows

- `campaign-stage-start` -- must complete first to get battle_id and seed
- `currency-earn` -- gold and brains rewards
- `idle-claim` -- idle state updated here for offline progress
- `campaign-chapter-list` -- chapter stars updated
