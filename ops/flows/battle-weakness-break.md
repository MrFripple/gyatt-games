# Flow: battle-weakness-break

> Element-specific shield system on enemies. Break the shield for a stun and element-specific debuff.

## Summary

Enemies (and bosses) can have weakness shields with an element type. Matching-element attacks do 2x shield damage; non-matching do 0.5x. When the shield breaks (HP reaches 0):
1. Enemy is stunned for 1 turn
2. Element-specific debuff is applied

## Break Debuffs by Element

| Element | Debuff | Effect | Duration |
|---------|--------|--------|----------|
| Decay | Poison | 5% HP/turn DoT | 3 turns |
| Frost | Freeze | -30% SPD | 2 turns |
| Flame | Burn | 8% HP/turn DoT | 2 turns |
| Shadow | Blind | -50% ATK (miss chance) | 2 turns |
| Holy | Weakness | -25% DEF | 3 turns |

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/battle-engine.ts` | `resolveWeaknessBreak()`, `setupWeaknessShields()` |
| `packages/engine/src/battle-types.ts` | `WeaknessShield`, `StatusEffect`, `FullStageData.enemyWeaknessShields` |
| `packages/engine/src/battle.ts` | Damage calculation feeding into shield damage |
| `packages/engine/src/__tests__/battle-engine.test.ts` | Weakness break tests (matching/non-matching element, break trigger, debuffs per element) |

## Related Flows

- `battle-execute` -- weakness break resolved within the main battle loop
- `battle-chain-attack` -- `on_weakness_break` can trigger chain attacks
