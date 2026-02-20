# Flow: idle-preview

> Preview accumulated idle rewards without claiming them.

## Trigger

Player opens the idle rewards screen or app performs a background check.

## Request

```
GET /api/idle/preview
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

## Data Flow

Same calculation as `idle-claim` but without the atomic transaction. Read-only.

```
Mobile
  └─ GET /api/idle/preview
      └─ worker/src/routes/idle.ts (idleRoutes.get('/preview'))
          ├─ Parallel queries:
          │   ├─ user_idle_state (last_claim_at, highest_stage_number)
          │   └─ user_progress (account_level)
          └─ calculateIdleRewards(lastClaimAt, now, stageNum, accountLevel)
```

## Participating Files

| File | Role |
|------|------|
| `worker/src/routes/idle.ts` | Route handler, `calculateIdleRewards()` |
| `packages/engine/src/api-types.ts` | `IdlePreviewResponse` |

## Related Flows

- `idle-claim` -- claims the previewed rewards
