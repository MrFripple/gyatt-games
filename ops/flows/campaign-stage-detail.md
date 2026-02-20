# Flow: campaign-stage-detail

> View stage details including recommended power, enemy composition, rewards, and stage type.

## Summary

Stage detail information is currently served as part of the stage data returned by `campaign-stage-start`. The stage data (enemies, boss, rewards, turn limits, mechanics) is loaded from the `stages` table which is seeded from theme JSON.

Stage data types are defined in `packages/engine/src/battle-types.ts` (`StageData`, `ChapterData`, `FullStageData`) and API response shapes in `packages/engine/src/api-types.ts`.

## Data Sources

- `stages` table: Core stage content (enemies_json, boss_json, rewards_json, turn_limit, stamina_cost)
- `user_stage_progress` table: Per-user clear history for star display
- Theme JSON: Source of truth for stage content (seeded to DB)

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/campaign.ts` | Loads stage data from DB for `/start` |
| `packages/engine/src/battle-types.ts` | `StageData`, `ChapterData`, `FullStageData`, `EnemyData`, `BossData` |
| `packages/engine/src/api-types.ts` | `CampaignStartResponse` (includes stage_info) |
| `packages/engine/src/stage.ts` | `getStaminaCost()`, `getDefaultTurnLimit()`, `getSoftTurnLimit()` |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `stages` |

## Related Flows

- `campaign-chapter-list` -- lists stages with progress
- `campaign-stage-start` -- returns full stage data for battle initialization
