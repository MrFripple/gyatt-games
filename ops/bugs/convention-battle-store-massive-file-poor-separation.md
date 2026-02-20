# Bug: Battle store is a 730-line monolith mixing types, pure functions, and state

## Severity — **Medium** — Architecture violation, performance risk, security concern

## Symptom
`stores/battle.ts` is 730 lines containing 29 type definitions, 4 pure helper functions, and a Zustand store all in one file. Uses `Math.random()` for damage variance and critical hits — a documented security violation (SECURITY.md prohibits `Math.random()` for game logic).

## Root Cause
Battle system was built in one pass without separation of concerns.

- `apps/mobile/src/stores/battle.ts` (730 lines)
  - Lines 1-180: 29 type/interface definitions (should be in engine package)
  - `calculateDamage`, `selectTarget`, `applyStatusEffects`, `processTurn` — pure functions that should be in engine with `rng` parameter injection
  - `processTurn()` alone is 203 lines with deeply nested conditionals
  - Multiple `Math.random()` calls for game logic

## Category — frontend

## Fix
1. Move types to `packages/engine/src/battle-types.ts`
2. Extract pure functions to engine with `rng` parameter injection (replace `Math.random()`)
3. Decompose `processTurn()` into smaller functions
4. Keep only Zustand state management in the store

**Size: Large** (1 large file -> 3-4 files across 2 packages)

## Relevant Files
- `apps/mobile/src/stores/battle.ts`
- `packages/engine/src/types.ts`
- `packages/engine/src/battle-types.ts` (to create)

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
