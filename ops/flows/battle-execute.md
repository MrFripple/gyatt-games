# Flow: battle-execute

> Core battle simulation -- turn-based combat with element advantage, skills, crits, weakness break, chain attacks, and boss phases.

## Summary

The battle simulation runs on the client side using a deterministic seeded RNG. The server provides the seed at battle start; the client renders the battle; the server validates the result using the same seed.

## Architecture

```
1. Initialize state (formation, synergy, energy, weakness shields)
2. For each turn:
   a. Sort alive units by SPD (ties: lower rarity first)
   b. For each unit in turn order:
      - Tick status effects (buffs/debuffs expire, DoT ticks)
      - Check if stunned (weakness break stun)
      - Select action (AI for auto, or manual action queue)
      - Resolve action (damage, healing, buffs, debuffs)
      - Check for chain/follow-up triggers
      - Check for kills, weakness breaks
      - Update energy meters
      - Check victory/defeat
   c. Reduce cooldowns
   d. Check boss phase transitions
   e. Check wave completion
3. Calculate star rating
4. Return BattleResult with full event log
```

## Key Mechanics

### Damage Formula
```
damage = (ATK * skill_multiplier) * (1 - DEF / (DEF + 500)) * element_modifier * variance
```
- Variance: 0.95-1.05
- Crit chance: 5% base, 2.0x multiplier
- Front row DEF bonus: +15%

### Element Advantage Wheel
```
decay > frost > flame > shadow > holy > decay
```
- Advantage: 1.3x damage
- Disadvantage: 0.7x damage

### Turn Order
- Sorted by SPD descending
- Tie-break: lower rarity first (F2P friendly), then alphabetical ID

### Energy / Ultimate
- 10 flat energy per turn
- Additional energy from dealing/taking damage (class-specific rates)
- Max energy: 100
- At max energy: highest multiplier skill available for use

### Star Rating
| Stars | Condition |
|-------|-----------|
| 3 | No deaths AND turns <= 75% of turn limit |
| 2 | 0-1 deaths AND within turn limit |
| 1 | Cleared but 2+ deaths |
| 0 | Defeat or timeout |

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/battle-engine.ts` | Core simulation loop, AI, damage resolution, chain checks, boss phases |
| `packages/engine/src/battle.ts` | Element advantage, damage formula, enemy creation |
| `packages/engine/src/battle-types.ts` | All battle type definitions |
| `packages/engine/src/rng.ts` | Seeded RNG (mulberry32) |
| `packages/engine/src/formation.ts` | Formation placement, synergy bonuses, targeting rules |
| `packages/engine/src/stat-calc.ts` | Stat pipeline (level scaling, rank bonus, equipment, affinity) |
| `packages/engine/src/constants.ts` | Element advantage table, rarity tiers |
| `worker/src/routes/campaign.ts` | Server-side battle session management |
| `packages/engine/src/__tests__/battle-engine.test.ts` | Comprehensive battle simulation tests |

## Event Types

The simulation emits a chronological event log for client rendering:

| Event Type | Meaning |
|------------|---------|
| `damage` | Damage dealt |
| `heal` | Healing applied |
| `crit` | Critical hit |
| `kill` | Unit killed |
| `element_advantage` | Attacker had element advantage |
| `weakness_break` | Enemy shield broken |
| `ultimate_ready` | Energy reached 100 |
| `chain_attack` | Triggered follow-up attack |
| `boss_phase_change` | Boss entered new phase |
| `boss_enrage` | Boss ATK multiplier increased |
| `wave_complete` | All enemies in current wave defeated |
| `victory` | Battle won |
| `defeat` | Battle lost or timed out |

## Related Flows

- `campaign-stage-start` -- provides seed, team, and enemy data
- `campaign-stage-complete` -- submits result for server validation
- `battle-weakness-break` -- shield damage and break mechanics
- `battle-chain-attack` -- follow-up attack triggering
- `battle-formation` -- formation row targeting rules
- `battle-ultimate` -- energy meter and ultimate skills
- `battle-replay` -- deterministic replay using same seed
