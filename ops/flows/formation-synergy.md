# Flow: formation-synergy

> Team composition synergy bonuses calculated from element and class distribution.

## Summary

Before battle starts, synergy bonuses are calculated based on team composition and applied as stat multipliers. Two categories of synergy exist:

### Element Synergies

| Count | Bonus |
|-------|-------|
| 2 same element | +10% ATK to those units |
| 3 same element | +15% ATK, +10% HP to those units |
| 4 same element (mono) | +20% ATK, +15% HP, +10% DEF to all |

### Class Synergy (Balanced Team)

| Requirement | Bonus |
|-------------|-------|
| 1 Tank + 1 DPS + 1 Healer + 1 Support | +10% ATK, HP, DEF to all |

Element and balanced bonuses can stack (e.g., 2 flame units + balanced team = flame units get both).

## Application

`applySynergyBonuses()` returns new FormationUnit[] with adjusted stats (does not mutate). Bonuses are additive percentages applied as:

```
newStat = floor(baseStat * (1 + totalBonusPercent / 100))
```

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/formation.ts` | `calculateSynergyBonuses()`, `applySynergyBonuses()` |
| `packages/engine/src/battle-types.ts` | `SynergyBonus` |
| `worker/src/routes/campaign.ts` | Server-side synergy calculation for `/start` response |
| `packages/engine/src/__tests__/formation.test.ts` | Synergy bonus calculation and application tests |

## Related Flows

- `battle-formation` -- formation placement determines which units get bonuses
- `battle-execute` -- synergy-boosted stats used throughout battle
- `campaign-stage-start` -- synergy bonuses returned in response for client display
