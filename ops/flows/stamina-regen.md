# Flow: stamina-regen

> Passive stamina regeneration computed on-read (no cron job).

## Summary

Stamina regenerates at 1 point per 5 minutes (288/day), capped at 120. Instead of a background ticker, stamina is computed on-read from `last_stamina` and `stamina_updated_at`.

## Configuration

| Parameter | Value |
|-----------|-------|
| Max stamina | 120 |
| Regen interval | 5 minutes |
| Free refills/day | 1 |

## Formula

```
elapsed_minutes = floor((now - stamina_updated_at) / 60000)
regen_amount = floor(elapsed_minutes / 5)
current = min(last_stamina + regen_amount, 120)
```

Also computes `nextRegenAt` for client-side countdown display.

## When Computed

- `GET /api/campaign/progress` -- stamina block in response
- `POST /api/campaign/start` -- before stamina deduction check
- Any endpoint that needs current stamina

## Participating Files

| File | Role |
|------|------|
| `worker/src/lib/stamina.ts` | `computeCurrentStamina()`, `STAMINA_CONFIG` |
| `worker/src/routes/campaign.ts` | Uses `computeCurrentStamina()` in `/start` and `/progress` |
| `packages/engine/src/api-types.ts` | `CampaignProgressResponse.stamina` block |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | `users.stamina`, `users.stamina_updated_at` columns |

## Related Flows

- `stamina-deduct` -- deduction after regen computation
- `campaign-stage-start` -- stamina check before battle
- `campaign-chapter-list` -- stamina displayed in progress response
