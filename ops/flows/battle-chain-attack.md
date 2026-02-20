# Flow: battle-chain-attack

> Follow-up attacks triggered by battle events (kills, crits, weakness breaks, ally damage).

## Summary

Chain attacks are additional attacks triggered by battle events. There are two types:

1. **Dual attacks** -- 5% base chance for a random teammate to join any normal attack
2. **Configured chain attacks** -- per-character trigger configs (extensible for future character skills)

## Chain Triggers

| Trigger | Fires When |
|---------|-----------|
| `on_ally_attacked` | Any ally takes damage |
| `on_enemy_killed` | An enemy is killed |
| `on_crit` | A critical hit lands |
| `on_element_advantage` | Attacker has element advantage |
| `on_weakness_break` | Enemy shield breaks |
| `dual_attack` | Random chance on any damage event |

## Mechanics

- Each chain attack config has a `chance` (0.0-1.0) and `maxPerTurn` limit
- Chain counter resets each turn
- Dual attack check happens first (5% base chance)
- Configured chains checked after dual attack
- Triggering unit uses their specified `skillIndex`

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/battle-engine.ts` | `checkChainTriggers()` |
| `packages/engine/src/battle-types.ts` | `ChainAttackConfig`, `ChainTrigger` |
| `packages/engine/src/__tests__/battle-engine.test.ts` | Chain trigger tests |

## Related Flows

- `battle-execute` -- chain checks run after every damage event in the main loop
- `battle-weakness-break` -- `on_weakness_break` is a chain trigger
