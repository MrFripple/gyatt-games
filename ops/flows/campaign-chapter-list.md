# Flow: campaign-chapter-list

> Fetch user's campaign progress including stage clears, chapter stars, feature unlocks, and stamina state.

## Trigger

Player navigates to the Campaign screen or refreshes campaign progress.

## Request

```
GET /api/campaign/progress
Authorization: Bearer <jwt>
```

## Response

```json
{
  "ok": true,
  "data": {
    "highest_stage_cleared": "1-10",
    "highest_chapter_cleared": 1,
    "account_level": 5,
    "speed_tier_unlocked": 2,
    "stages": [
      { "stage_id": "1-1", "best_stars": 3, "clear_count": 5, "first_cleared_at": "2026-01-15T..." }
    ],
    "chapter_stars": { "ch-1": 28 },
    "unlocked_features": ["campaign", "gacha", "speed_2x", "idle_rewards", "auto_repeat", "tower"],
    "stamina": {
      "current": 98,
      "max": 120,
      "regen_rate_minutes": 5,
      "next_regen_at": "2026-02-15T12:05:00Z"
    }
  }
}
```

## Data Flow

```
Mobile (CampaignScreen)
  └─ GET /api/campaign/progress
      └─ worker/src/routes/campaign.ts (campaignRoutes.get('/progress'))
          ├─ Parallel queries:
          │   ├─ user_progress (highest stage, chapter, account level)
          │   ├─ user_stage_progress (per-stage stars, clear counts)
          │   └─ users (stamina, stamina_updated_at)
          ├─ computeCurrentStamina() for real-time stamina
          ├─ Compute chapter star totals from stage progress
          └─ Compute unlocked features from highest_stage_cleared
```

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/campaign.ts` | Route handler, progress aggregation |
| `worker/src/lib/stamina.ts` | `computeCurrentStamina()`, `STAMINA_CONFIG` |
| `packages/engine/src/api-types.ts` | `CampaignProgressResponse` |
| `packages/engine/src/stage.ts` | `getUnlockedFeatures()` (server duplicates) |
| `packages/engine/src/battle-types.ts` | `ChapterData`, `StageProgress` |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `user_progress`, `user_stage_progress` |

## Related Flows

- `campaign-stage-start` -- populates the progress data this flow reads
- `campaign-stage-complete` -- updates progress after battles
- `campaign-milestone-claim` -- reads chapter star totals from this same data
- `stamina-regen` -- stamina computed on-read here
