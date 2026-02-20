# Flow: battle-ultimate

> Energy meter accumulation and ultimate skill activation during battle.

## Summary

Each player unit has an energy meter (0-100). Energy accumulates from:
1. **Flat per turn**: +10 energy every turn
2. **Dealing damage**: `damage * onDealDamageRate`
3. **Taking damage**: `damage * onTakeDamageRate`

When energy reaches 100, the `ultimate_ready` event fires and the AI will prioritize using the highest-multiplier available skill.

## Energy Rates by Class

| Class | Deal Damage Rate | Take Damage Rate |
|-------|-----------------|-----------------|
| DPS | 0.005 | 0.005 |
| Tank | 0.003 | 0.008 |
| Support | 0.003 | 0.005 |
| Healer | 0.003 | 0.005 |

Tanks gain more energy from taking hits (incentivizes putting them in front row). DPS gains equally from dealing and taking.

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/battle-engine.ts` | `updateEnergy()`, `createInitialEnergy()`, energy tracking in main loop |
| `packages/engine/src/battle-types.ts` | `EnergyState` |
| `packages/engine/src/__tests__/battle-engine.test.ts` | `updateEnergy` tests |

## Related Flows

- `battle-execute` -- energy updated after every damage event
