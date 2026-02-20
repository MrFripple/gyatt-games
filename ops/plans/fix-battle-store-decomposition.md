# Fix Plan: Battle Store Monolith Decomposition (717 lines -> ~420 lines)

## Status: completed

## Source Bug Ticket
- `ops/bugs/convention-battle-store-massive-file-poor-separation.md`

## Severity: Medium (downgraded -- Math.random() already fixed)

---

## Root Cause Analysis

`apps/mobile/src/stores/battle.ts` is a 717-line monolith mixing type definitions, pure game logic functions, and Zustand state management in one file. The original ticket flagged `Math.random()` as a security violation, but **this has already been fixed** -- the current code uses `secureRandom()` with `crypto.getRandomValues()` (per completed plan `fix-mobile-battle-domain-bugs.md`).

The remaining issue is architectural: types and pure functions that belong in the engine package are stuck in the mobile store file.

### What's in battle.ts today
- **Lines 1-180:** 10 interfaces + 4 union types (29 type definitions total)
- **Lines ~180-300:** 4 pure functions (`getElementMultiplier`, `secureRandom`, `calculateDamage`, `createEnemyUnits`)
- **Lines ~300-717:** Zustand store (`useBattleStore`) with `processTurn()` (203 lines)

### Duplication with engine package
- `Element` -- identical union in both `battle.ts` and `engine/types.ts`
- `CharClass` vs `CharacterClass` -- same union, different name (engine uses `CharacterClass`)
- `ELEMENT_ADVANTAGE` vs `DEFAULT_ELEMENT_ADVANTAGE` -- identical map in `engine/constants.ts`

### Consumer analysis
15 files import from `battle.ts`. All use `from '../stores/battle'` or `from '../../stores/battle'`.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `packages/engine/src/battle-types.ts` | battle-execute | **New file** -- all battle type definitions | Low |
| `packages/engine/src/battle.ts` | battle-execute | **New file** -- 4 pure functions | Low |
| `packages/engine/src/index.ts` | N/A | Add 2 barrel export lines | Low |
| `apps/mobile/src/stores/battle.ts` | battle-execute | Replace ~300 lines with imports + re-exports | Medium |
| `apps/mobile/src/screens/campaign/TeamFormationScreen.tsx` | team-formation | Rename `CharClass` -> `CharacterClass` import | Low |

**Zero-breakage migration**: battle.ts will re-export all types and functions from engine, so the 15 consumer files need zero import path changes. Only TeamFormationScreen needs a `CharClass` -> `CharacterClass` rename.

---

## Solution Design

**Approach**: Extract types and pure functions to the engine package. Use re-exports in battle.ts for backwards compatibility. The Zustand store body stays in place unchanged.

### Alternatives Considered
- **Move everything + update all 15 imports** -- Rejected. Higher risk, more files changed, same end result. Re-exports achieve zero-breakage.
- **Just extract types, leave functions** -- Rejected. The pure functions (`calculateDamage`, `getElementMultiplier`, etc.) are deterministic game logic that belongs in the shared engine, not the mobile store.
- **Create a `battle-utils.ts` in mobile** -- Rejected. Doesn't fix the core issue of game logic being trapped in the mobile app instead of the shared engine.

---

## Implementation Steps

### Step 1: Create `packages/engine/src/battle-types.ts`

Move all 10 interfaces and 4 union types from battle.ts:
- `Element` (use existing engine `Element` type)
- `CharacterClass` (rename from `CharClass`)
- `BattleUnit`, `Skill`, `StatusEffect`, `WaveConfig`, `BattleState`
- `BattleMode`, `BattleSpeed`, `BattlePhase`
- All other battle-specific type definitions

Add `@flow battle-execute` annotation.

### Step 2: Create `packages/engine/src/battle.ts`

Move 4 pure functions:
- `getElementMultiplier(attacker, defender)` -- use `DEFAULT_ELEMENT_ADVANTAGE` from engine constants instead of local duplicate
- `secureRandom()` -- crypto-based random number generator
- `calculateDamage(attacker, defender, skill, rng?)` -- deterministic damage calculation
- `createEnemyUnits(stageData)` -- enemy unit factory

All functions get an optional `rng` parameter (defaulting to `secureRandom`) for testability.

Add `@flow battle-execute` annotation.

### Step 3: Update `packages/engine/src/index.ts`

Add barrel exports:
```typescript
export * from './battle-types'
export * from './battle'
```

### Step 4: Refactor `apps/mobile/src/stores/battle.ts`

Replace the first ~300 lines (types + pure functions) with:
```typescript
import {
  type BattleUnit,
  type Skill,
  type StatusEffect,
  // ... all types
  getElementMultiplier,
  secureRandom,
  calculateDamage,
  createEnemyUnits,
} from '@gyatt/engine'

// Re-export for backwards compatibility with all 15 consumers
export type { BattleUnit, Skill, StatusEffect, /* ... */ }
export { getElementMultiplier, secureRandom, calculateDamage, createEnemyUnits }
```

The Zustand store body (`useBattleStore`, `processTurn()`, etc.) stays unchanged.

**Result**: battle.ts drops from ~717 lines to ~420 lines.

### Step 5: Update TeamFormationScreen.tsx

Rename the single `CharClass` import to `CharacterClass`:
```typescript
// Before
import { type CharClass } from '../../stores/battle'
// After
import { type CharacterClass } from '../../stores/battle'
```

Update any usage of `CharClass` to `CharacterClass` in the file.

### Step 6: Verify

- `pnpm typecheck` passes across all packages
- `pnpm test` passes (all 307 battle tests should pass unchanged due to re-exports)
- `grep -r "ELEMENT_ADVANTAGE" apps/mobile/` returns zero hits (uses engine constant now)
- `grep -r "type CharClass " apps/mobile/` returns zero hits (renamed)

---

## Verification Checklist

- [ ] `pnpm typecheck` passes in both `packages/engine` and `apps/mobile`
- [ ] `pnpm test` passes -- all 307 battle tests unchanged
- [ ] Battle screen works: units render, turns process, damage calculates, victory/defeat triggers
- [ ] Team formation screen works: character class filter still functions with renamed type
- [ ] No duplicate `Element` or `ELEMENT_ADVANTAGE` definitions remain in battle.ts
- [ ] Engine package exports are accessible from other consumers if needed

## Rollback Plan

Pure refactor with re-exports. To revert:
1. Delete `packages/engine/src/battle-types.ts` and `packages/engine/src/battle.ts`
2. Remove barrel exports from `packages/engine/src/index.ts`
3. Restore `apps/mobile/src/stores/battle.ts` to the 717-line version
4. Revert `TeamFormationScreen.tsx` CharClass rename

## Follow-up Items

- **Decompose `processTurn()`**: At 203 lines with deeply nested conditionals, it should be broken into smaller functions (`processSkillDamage`, `processStatusEffects`, `checkWaveComplete`, etc.). Separate ticket recommended.
- **Move battle tests**: Once engine has battle functions, add engine-level unit tests for `calculateDamage`, `getElementMultiplier`, `createEnemyUnits`. The existing mobile tests can stay as integration tests.
- **Remove re-exports eventually**: Once all consumers are migrated to import from `@gyatt/engine` directly, the re-exports in battle.ts can be removed.

## Estimated Line Counts After Decomposition

| File | Lines (approx) |
|------|----------------|
| `stores/battle.ts` | ~420 (down from 717) |
| `engine/battle-types.ts` | ~120 |
| `engine/battle.ts` | ~100 |
| **Total** | ~640 (vs 717 original) |

Net reduction is modest because types and functions are preserved, just relocated. The win is architectural: shared engine logic is reusable and testable independently.
