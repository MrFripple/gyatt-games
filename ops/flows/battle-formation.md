# Flow: battle-formation

> 2x2 formation grid with front/back row targeting rules and position-based defense bonuses.

## Summary

The battle uses a 2x2 formation grid:

```
 Front Left  | Front Right
 Back Left   | Back Right
```

- **Front row**: Tanks, melee. Absorb damage first.
- **Back row**: DPS, healers. Protected while front row lives.
- **Front row DEF bonus**: +15% DEF for units in front positions.

## Targeting Rules

- Enemies MUST target front row first (if any front unit is alive)
- Only when all front row units are dead can back row be targeted
- AoE attacks bypass this restriction
- Player attacks can target any alive enemy (enemies do not use formation grid)

## Auto-Assignment

When no explicit position is given:
- Tanks go to `front_left`
- All other classes go to `back_left`

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/formation.ts` | `getFormationRow()`, `createFormationUnits()`, `autoAssignPosition()`, `getValidPlayerTargets()`, `getValidEnemyTargets()` |
| `packages/engine/src/battle-types.ts` | `FormationPosition`, `FormationRow`, `FormationUnit` |
| `packages/engine/src/battle-engine.ts` | Uses targeting functions in main battle loop |
| `packages/engine/src/__tests__/formation.test.ts` | Formation and targeting tests |

## Related Flows

- `battle-execute` -- formation targeting used in every turn
- `formation-synergy` -- synergy bonuses applied to formation units
- `battle-team-formation` -- team building UI that sets positions
