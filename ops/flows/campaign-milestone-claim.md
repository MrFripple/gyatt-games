# Flow: campaign-milestone-claim

> Claim chapter star milestone rewards when accumulated stars in a chapter reach a threshold.

## Trigger

Player taps "Claim" on a star milestone reward in the chapter progress screen.

## Request

```
POST /api/campaign/claim-milestone
Authorization: Bearer <jwt>
```

```json
{
  "chapter_id": "ch-1",
  "milestone_stars": 30
}
```

## Response

```json
{
  "ok": true,
  "data": {
    "rewards": { "brains": 400, "gold": 4000 },
    "currency_balance": {
      "free": 2400,
      "premium": 100,
      "gold": 15000
    }
  }
}
```

## Data Flow

```
Mobile (CampaignScreen)
  └─ POST /api/campaign/claim-milestone
      └─ worker/src/routes/campaign.ts (campaignRoutes.post('/claim-milestone'))
          ├─ Validate input via ClaimMilestoneSchema
          ├─ Check not already claimed (user_chapter_milestones)
          ├─ Sanitize chapter_id to prevent LIKE injection
          ├─ Compute chapter star total from user_stage_progress
          ├─ Verify total_stars >= milestone_stars
          ├─ Determine rewards by milestone tier:
          │   ├─ <= 15 stars: 200 brains, 2000 gold
          │   ├─ <= 30 stars: 400 brains, 4000 gold
          │   ├─ <= 45 stars: 600 brains, 6000 gold, 1 pull ticket
          │   └─ > 45 stars: 1000 brains, 10000 gold, 2 pull tickets
          └─ Atomic transaction:
              ├─ Insert user_chapter_milestones (claim record)
              ├─ Credit brains (UPDATE users SET free_currency += ...)
              ├─ Credit gold (UPDATE users SET gold += ...)
              └─ Insert transaction audit log
```

## Milestone Tiers

| Threshold | Brains | Gold | Pull Tickets |
|-----------|--------|------|-------------|
| 15 stars | 200 | 2,000 | 0 |
| 30 stars | 400 | 4,000 | 0 |
| 45 stars | 600 | 6,000 | 1 |
| 60 stars | 1,000 | 10,000 | 2 |

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/campaign.ts` | Route handler, reward tiers, claim logic |
| `worker/src/lib/validation.ts` | `ClaimMilestoneSchema` |
| `worker/src/lib/db.ts` | `query()`, `queryOne()`, `transaction()`, `generateId()` |
| `packages/engine/src/api-types.ts` | `ClaimMilestoneRequest`, `ClaimMilestoneResponse` |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | Schema: `user_chapter_milestones`, `user_stage_progress` |

## Error Codes

| Code | Trigger |
|------|---------|
| `INVALID_INPUT` | Bad chapter_id format, invalid milestone_stars (must be 15/30/45/60), not enough stars |
| `ALREADY_CLAIMED` | Milestone already claimed (pre-check + UNIQUE constraint race protection) |
| `INTERNAL_ERROR` | Transaction failure |

## Security Notes

- Chapter ID sanitized to digits only before LIKE query (prevents SQL injection via crafted chapter_id)
- Double-claim protection via UNIQUE constraint on (user_id, chapter_id, milestone_stars)
- Rewards granted atomically in transaction

## Related Flows

- `campaign-chapter-list` -- provides chapter star totals shown on the milestone UI
- `campaign-stage-complete` -- each stage completion contributes stars toward milestones
- `currency-earn` -- brains and gold credited as rewards
