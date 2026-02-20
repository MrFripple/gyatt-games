# Flow: battle-replay

> Deterministic battle replay using seeded pseudo-random number generator.

## Summary

Battles are deterministic when given the same seed. The server generates a seed at battle start (`campaign-stage-start`); the client uses it for the battle simulation; the server can replay using the same seed for validation.

## RNG: mulberry32

The `createSeededRng()` function implements the mulberry32 algorithm -- a fast, deterministic PRNG that produces the same sequence for the same seed.

- NOT cryptographically secure (gacha pulls use `secureRandom()` instead)
- Used ONLY for battle simulation determinism
- Produces floats in [0, 1)

## Seed Generation

Seeds are generated server-side using `crypto.getRandomValues()` to create a 32-bit integer. This is cryptographically secure seed selection, even though the PRNG itself is not.

## Participating Files

| File | Role |
|------|------|
| `packages/engine/src/rng.ts` | `createSeededRng()`, `generateBattleSeed()` |
| `worker/src/routes/campaign.ts` | Server-side seed generation and storage |
| `packages/engine/src/battle-engine.ts` | `simulateBattle()` takes `rng` parameter |
| `packages/engine/src/__tests__/rng.test.ts` | Determinism, distribution, edge case tests |

## Related Flows

- `battle-execute` -- uses the seeded RNG
- `campaign-stage-start` -- generates and stores the seed
- `campaign-stage-complete` -- validates seed matches
