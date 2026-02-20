# Flow: stamina-deduct

> Atomic stamina deduction when starting a campaign battle.

## Summary

When a player starts a battle, stamina equal to the stage's `stamina_cost` is deducted. The deduction is atomic -- it happens inside the same transaction that creates the battle session and claims the idempotency key.

## Safeguards

1. **Regen-before-check**: `computeCurrentStamina()` is called first to account for passive regen
2. **CHECK constraint**: `users.stamina >= 0` prevents going negative even under concurrent requests
3. **Idempotency**: Key claimed inside transaction prevents double deduction on network retry
4. **No refund on defeat**: By design, stamina is not refunded if the player loses

## Race Condition Handling

If two concurrent requests both pass the stamina check (e.g., both see 12 stamina, both try to deduct 6):
- First transaction succeeds (stamina: 12 -> 6)
- Second transaction either succeeds (stamina: 6 -> 0) or fails with CHECK constraint violation (stamina: 0, cost: 6)
- CHECK constraint failure returns HTTP 409 with `INSUFFICIENT_STAMINA` and "balance changed, please retry"

## Participating Files

| File | Role |
|------|------|
| `worker/src/lib/stamina.ts` | `computeCurrentStamina()`, `STAMINA_CONFIG` |
| `worker/src/routes/campaign.ts` | Stamina check and deduction in `/start` transaction |
| `packages/engine/src/stage.ts` | `getStaminaCost()` |
| `worker/src/db/migrations/002_campaign_battle_system.up.sql` | `users.stamina CHECK (stamina >= 0)` |

## Related Flows

- `stamina-regen` -- regen computed before deduction check
- `campaign-stage-start` -- stamina deducted as part of battle start
