# Fix Plan: Mobile Battle Domain Bugs (Consolidated)

## Status: completed

## Source Bug Tickets
- `ops/bugs/critical-battle-uses-math-random.md`
- `ops/bugs/high-battle-store-uses-math-random.md` (confirmed duplicate of above)
- `ops/bugs/medium-battle-wave-advance-no-enemy-spawn.md`
- `ops/bugs/low-battlehud-battlemode-typed-as-string.md`
- `ops/bugs/low-use-skill-ignores-target-id.md`

## Severity: Critical (highest individual severity)

## Duplicate Confirmation

Tickets #1 (`critical-battle-uses-math-random.md`) and #2 (`high-battle-store-uses-math-random.md`) are **confirmed duplicates**. Both reference the exact same line of code: `apps/mobile/src/stores/battle.ts:61` (the `Math.random()` call in `calculateDamage`). Both were escalated by the Bug Fixer Agent on the same date for the same reason (outside workspace boundaries). Fix once, close both.

---

## Root Cause Analysis

### Bug A: Math.random() in calculateDamage (Critical)
**File:** `apps/mobile/src/stores/battle.ts`, line 61
**Code:**
```ts
const variance = 0.95 + Math.random() * 0.1
```
`Math.random()` is a predictable PRNG (xorshift128+ in V8). Project `SECURITY.md` explicitly bans it for game logic. The battle simulation uses this for damage variance (0.95x to 1.05x). While currently client-side-only, the project security rules make no exception for client-side code, and the engine package already established the pattern of injecting `rng` as a required parameter.

### Bug B: Wave advance with no enemy spawn (Medium)
**File:** `apps/mobile/src/stores/battle.ts`, lines 625-631
**Code:**
```ts
} else if (!enemiesAlive) {
  if (state.currentWave < state.totalWaves) {
    newWave = state.currentWave + 1
  } else {
    newPhase = 'victory'
  }
}
```
When all enemies die and waves remain, the wave counter increments but no new enemies are spawned into the `enemies` array. On the next `processTurn()` call, `foes.length === 0` for all ally units, so every ally skips its turn via `continue`. Enemies are also empty, so nothing happens. The battle stays in `'battling'` phase indefinitely -- a soft-lock.

**Critical data model insight:** The theme JSON (`stages.json`) has a single `enemies` array per stage, not per-wave enemy lists. Multi-wave stages (e.g., stage `1-8` with `waves: 2`) define enemies once. The fix must re-spawn enemies from the same `stage.enemies` and `stage.boss` data for subsequent waves, since per-wave definitions do not exist in the data model.

**Recommended approach:** Store the `StageData` reference in battle state (it is already passed to `startBattle()` but not persisted). On wave advance, re-create enemy `BattleUnit[]` from `stage.enemies`/`stage.boss` with fresh HP. This matches how most gacha games handle multi-wave content with a single enemy pool definition.

### Bug C: BattleHUD battleMode typed as string (Low)
**File:** `apps/mobile/src/components/campaign/BattleHUD.tsx`, line 249
**Code:**
```ts
battleMode: string
```
The `BattleHUDProps` interface types `battleMode` as `string` instead of the `BattleMode` union type (`'full_auto' | 'semi_auto' | 'manual'`). The caller (`BattleScreen.tsx`) passes the correctly-typed value from `useBattleStore`, so no runtime error occurs. However, TypeScript cannot narrow comparisons on line 307 (`battleMode !== 'full_auto'`), meaning a typo there would not be caught.

### Bug D: useSkill ignores targetId (Low)
**File:** `apps/mobile/src/stores/battle.ts`, line 643
**Code:**
```ts
useSkill: (unitId, skillIndex, _targetId) => {
  const state = get()
  const unit = state.allyUnits.find((u) => u.id === unitId)
  if (!unit || !unit.isAlive) return
  if (skillIndex < 0 || skillIndex >= unit.skills.length) return
  if (unit.skills[skillIndex].currentCooldown > 0) return
  get().processTurn()
},
```
The `_targetId` parameter is accepted but prefixed with underscore (explicitly unused). `processTurn()` then auto-selects targets using its own heuristics (tanks target highest-ATK enemy, others target lowest-HP). In manual mode, the player's target selection is discarded.

**Design analysis:** The current `processTurn()` function processes ALL units in speed order in a single call. It does not support "use this specific skill on this specific target for this specific unit." To properly honor `targetId`, we need to either (a) store the player's chosen target+skill in state and have `processTurn` read it for ally units, or (b) split `processTurn` to handle a single unit's action separately. Option (a) is the minimal fix.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/stores/battle.ts` | battle-execute, battle-team-formation | Modify `calculateDamage`, `startBattle`, `processTurn`, `useSkill`, add state fields | Medium |
| `apps/mobile/src/components/campaign/BattleHUD.tsx` | battle-execute | Change prop type from `string` to `BattleMode` | Low |
| `apps/mobile/src/__tests__/stores/battle.test.ts` | battle-execute, battle-team-formation | Update tests for new RNG parameter, wave spawn, targetId | Low |

**Files that import from battle.ts but need NO changes** (verified -- they import types or use store selectors that are unaffected):
- `screens/campaign/BattleScreen.tsx` -- consumes `battleMode` as `BattleMode` type already (correctly typed from store selector)
- `screens/campaign/TeamFormationScreen.tsx` -- team formation only
- `screens/campaign/ChapterSelectScreen.tsx` -- navigation only
- `screens/campaign/StageGridScreen.tsx` -- navigation only
- `screens/campaign/StageDetailScreen.tsx` -- display only
- `components/campaign/AutoBattleToggle.tsx` -- already imports `BattleMode` type correctly
- `components/campaign/StageNode.tsx` -- uses `StageType` only
- `components/campaign/ElementBadge.tsx` -- uses `Element` only
- `components/campaign/TeamSlot.tsx` -- uses `TeamCharacter` only

---

## Solution Design

Fix all five bugs in a single pass through the two affected files (`battle.ts` and `BattleHUD.tsx`), plus test updates. The changes are ordered to avoid intermediate type errors.

**Approach rationale:** All bugs are in the same domain (battle system), concentrated in the same primary file (`battle.ts`). Fixing them together avoids multiple edit passes and ensures the wave-advance fix (which touches `processTurn`) accounts for the targetId fix (which also touches `processTurn`).

### Alternatives Considered
- **Alternative A (Bug A): Add `rng` as a required parameter to `calculateDamage` (matching engine pattern).** Rejected for mobile context. The engine pattern requires dependency injection because the caller is a Cloudflare Worker with access to `crypto`. In React Native, `crypto.getRandomValues()` is available globally, so we can call it directly inside `calculateDamage` without changing the function signature. This avoids touching every call site (lines 569 and 590 in `processTurn`). If the function is ever moved to the engine package, the `rng` injection pattern should be adopted at that point.
- **Alternative B (Bug B): Add per-wave enemy definitions to StageData.** Rejected. This would require changing the theme JSON schema (`stages.json`, `stages_ch2_ch3.json`, `events.json`), the `StageData` TypeScript interface, and every consumer. The existing data model defines enemies once per stage. The standard gacha pattern is to re-spawn the same enemy composition per wave, optionally with stat scaling. This is the correct minimal fix.
- **Alternative C (Bug D): Refactor `processTurn` to handle single-unit actions.** Rejected as over-engineering for the current scope. The minimal fix stores `pendingAction` in state and has `processTurn` check it for ally units before applying auto-targeting.

---

## Implementation Steps

### Step 1: Replace Math.random() with crypto.getRandomValues() in calculateDamage

**File:** `apps/mobile/src/stores/battle.ts`
**Lines:** 52-63

**Before:**
```ts
export function calculateDamage(
  atk: number,
  def: number,
  skillMultiplier: number,
  attackerElement: Element,
  defenderElement: Element,
): number {
  const defReduction = 1 - def / (def + 500)
  const elementMod = getElementMultiplier(attackerElement, defenderElement)
  const variance = 0.95 + Math.random() * 0.1
  return Math.round(atk * skillMultiplier * defReduction * elementMod * variance)
}
```

**After:**
```ts
/** Generate a cryptographically secure random number in [0, 1) */
function secureRandom(): number {
  const array = new Uint32Array(1)
  crypto.getRandomValues(array)
  return array[0] / 4294967296
}

export function calculateDamage(
  atk: number,
  def: number,
  skillMultiplier: number,
  attackerElement: Element,
  defenderElement: Element,
): number {
  const defReduction = 1 - def / (def + 500)
  const elementMod = getElementMultiplier(attackerElement, defenderElement)
  const variance = 0.95 + secureRandom() * 0.1
  return Math.round(atk * skillMultiplier * defReduction * elementMod * variance)
}
```

**Why:** Replaces the banned `Math.random()` with `crypto.getRandomValues()`. The `secureRandom()` helper is a local utility matching the naming convention from the worker package. Dividing by `4294967296` (2^32) instead of `4294967295` (2^32 - 1) ensures the range is `[0, 1)` to match `Math.random()` semantics exactly. React Native (Expo) supports `crypto.getRandomValues()` via the global `crypto` object (available on both iOS and Android via JSC/Hermes).

**Test:** Existing tests mock `Math.random()` -- they will need to be updated (see Step 5). After the change, verify `calculateDamage` still returns values in the expected range. The variance range [0.95, 1.05) is unchanged.

---

### Step 2: Add stageData to battle state and store it in startBattle

**File:** `apps/mobile/src/stores/battle.ts`

**2a. Add `stageData` field to the `BattleState` interface (after line 241, before the `// -- Battle controls --` comment):**

**Before (lines 237-242):**
```ts
  turnLog: TurnLogEntry[]

  // -- Battle controls --
```

**After:**
```ts
  turnLog: TurnLogEntry[]
  stageData: StageData | null

  // -- Battle controls --
```

**2b. Initialize `stageData: null` in the store (after line 343, the `turnLog: [],` line):**

**Before (line 343):**
```ts
  turnLog: [],
```

**After:**
```ts
  turnLog: [],
  stageData: null,
```

**2c. Store the stage reference in `startBattle` (add `stageData: stage` to the `set()` call at line 435):**

**Before (lines 435-443):**
```ts
    set({
      battlePhase: 'battling',
      currentWave: 1,
      totalWaves: stage.waves,
      currentTurn: 0,
      allyUnits,
      enemyUnits,
      turnLog: [],
    })
```

**After:**
```ts
    set({
      battlePhase: 'battling',
      currentWave: 1,
      totalWaves: stage.waves,
      currentTurn: 0,
      allyUnits,
      enemyUnits,
      turnLog: [],
      stageData: stage,
    })
```

**2d. Clear `stageData` in `resetBattle` (add `stageData: null` to the `set()` call at line 450):**

**Before (lines 450-459):**
```ts
  resetBattle: () => {
    set({
      battlePhase: 'idle',
      currentWave: 1,
      currentTurn: 0,
      allyUnits: [],
      enemyUnits: [],
      turnLog: [],
    })
  },
```

**After:**
```ts
  resetBattle: () => {
    set({
      battlePhase: 'idle',
      currentWave: 1,
      currentTurn: 0,
      allyUnits: [],
      enemyUnits: [],
      turnLog: [],
      stageData: null,
    })
  },
```

**Why:** We need the original `StageData` reference available during `processTurn` so we can re-spawn enemies when waves advance. Currently `startBattle` consumes the stage data but does not persist it.

---

### Step 3: Extract enemy creation into a reusable helper and spawn enemies on wave advance

**File:** `apps/mobile/src/stores/battle.ts`

**3a. Extract a `createEnemyUnits` helper function (place it after the `calculateDamage` function, before the `SkillData` interface):**

```ts
/**
 * Create BattleUnit[] from stage enemy/boss data.
 * Used by startBattle and on wave advance.
 */
function createEnemyUnits(stage: StageData): BattleUnit[] {
  const units: BattleUnit[] = []

  if (stage.boss) {
    units.push({
      id: `boss-${stage.id}`,
      name: stage.boss.name,
      element: stage.boss.element as Element,
      class: 'dps',
      rarity: 'legendary',
      artFile: '',
      maxHp: stage.boss.hp,
      currentHp: stage.boss.hp,
      atk: stage.boss.atk,
      def: stage.boss.def,
      spd: stage.boss.spd,
      level: 1,
      skills: [{
        name: 'Attack',
        type: 'basic',
        description: 'Basic attack',
        multiplier: 1.2,
        cooldown: 0,
        currentCooldown: 0,
      }],
      isAlly: false,
      isAlive: true,
      statusEffects: [],
    })
  }

  stage.enemies.forEach((enemy, i) => {
    units.push({
      id: `enemy-${stage.id}-${i}`,
      name: enemy.name,
      element: enemy.element as Element,
      class: 'dps',
      rarity: 'common',
      artFile: '',
      maxHp: enemy.hp,
      currentHp: enemy.hp,
      atk: enemy.atk,
      def: enemy.def,
      spd: enemy.spd,
      level: 1,
      skills: [{
        name: 'Attack',
        type: 'basic',
        description: 'Basic attack',
        multiplier: 1.0,
        cooldown: 0,
        currentCooldown: 0,
      }],
      isAlly: false,
      isAlive: true,
      statusEffects: [],
    })
  })

  return units
}
```

**3b. Refactor `startBattle` to use the helper.** Replace the inline enemy creation block (lines 377-433) with:

**Before (lines 377-433):**
```ts
    const enemyUnits: BattleUnit[] = []

    if (stage.boss) {
      enemyUnits.push({
        // ... 24 lines of boss creation
      })
    }

    stage.enemies.forEach((enemy, i) => {
      enemyUnits.push({
        // ... 23 lines of enemy creation
      })
    })
```

**After:**
```ts
    const enemyUnits = createEnemyUnits(stage)
```

**3c. Add enemy spawning on wave advance in `processTurn`.** Modify the wave-advance block (currently lines 625-631 in `processTurn`):

**Before:**
```ts
    } else if (!enemiesAlive) {
      if (state.currentWave < state.totalWaves) {
        newWave = state.currentWave + 1
      } else {
        newPhase = 'victory'
      }
    }
```

**After:**
```ts
    } else if (!enemiesAlive) {
      if (state.currentWave < state.totalWaves && state.stageData) {
        newWave = state.currentWave + 1
        // Spawn fresh enemies for the new wave
        const freshEnemies = createEnemyUnits(state.stageData)
        // Assign unique IDs per wave to avoid key collisions
        for (const enemy of freshEnemies) {
          enemy.id = `${enemy.id}-w${newWave}`
        }
        enemies.length = 0
        enemies.push(...freshEnemies)
      } else {
        newPhase = 'victory'
      }
    }
```

**Why:** This fixes the soft-lock. When enemies are cleared and waves remain, fresh enemies are created from the stored `stageData`. Enemy IDs include the wave number to avoid React key collisions in the UI. The `enemies` array is mutated in place since `processTurn` already works with a shallow-copied array and writes it back to state via `set()`.

**Edge case:** If `stageData` is somehow null during a multi-wave battle (should be impossible given the flow, but defensive), the code falls through to `victory` rather than soft-locking. This is safe -- an unexpected early victory is better than an infinite loop.

---

### Step 4: Fix useSkill to honor targetId

**File:** `apps/mobile/src/stores/battle.ts`

**4a. Add `pendingAction` to the `BattleState` interface (after the `turnLog` field):**

```ts
  pendingAction: { unitId: string; skillIndex: number; targetId: string } | null
```

**4b. Initialize `pendingAction: null` in the store defaults (near `turnLog: [],`):**

```ts
  pendingAction: null,
```

**4c. Clear `pendingAction` in `resetBattle`:**

Add `pendingAction: null,` to the `resetBattle` `set()` call.

**4d. Rewrite `useSkill` to store the pending action:**

**Before (lines 643-650):**
```ts
  useSkill: (unitId, skillIndex, _targetId) => {
    const state = get()
    const unit = state.allyUnits.find((u) => u.id === unitId)
    if (!unit || !unit.isAlive) return
    if (skillIndex < 0 || skillIndex >= unit.skills.length) return
    if (unit.skills[skillIndex].currentCooldown > 0) return
    get().processTurn()
  },
```

**After:**
```ts
  useSkill: (unitId, skillIndex, targetId) => {
    const state = get()
    const unit = state.allyUnits.find((u) => u.id === unitId)
    if (!unit || !unit.isAlive) return
    if (skillIndex < 0 || skillIndex >= unit.skills.length) return
    if (unit.skills[skillIndex].currentCooldown > 0) return

    // Store the player's chosen action so processTurn can honor it
    if (targetId) {
      set({ pendingAction: { unitId, skillIndex, targetId } })
    }

    get().processTurn()
  },
```

**4e. In `processTurn`, check `pendingAction` when selecting targets for ally units.** Modify the single-target damage block (currently around lines 584-606):

In the `else` block for single-target damage, add a check for pending action before auto-targeting.

**Before (lines 584-588):**
```ts
      } else {
        // Single-target damage
        const target = current.class === 'tank'
          ? foes.reduce((a, b) => (a.atk > b.atk ? a : b))
          : foes.reduce((a, b) => (a.currentHp < b.currentHp ? a : b))
```

**After:**
```ts
      } else {
        // Single-target damage
        // Honor player's manual target selection if available
        const pending = state.pendingAction
        let target: typeof foes[0]
        if (
          current.isAlly &&
          pending &&
          pending.unitId === current.id &&
          pending.skillIndex === current.skills.indexOf(skill)
        ) {
          const manualTarget = foes.find((f) => f.id === pending.targetId)
          target = manualTarget ?? (current.class === 'tank'
            ? foes.reduce((a, b) => (a.atk > b.atk ? a : b))
            : foes.reduce((a, b) => (a.currentHp < b.currentHp ? a : b)))
        } else {
          target = current.class === 'tank'
            ? foes.reduce((a, b) => (a.atk > b.atk ? a : b))
            : foes.reduce((a, b) => (a.currentHp < b.currentHp ? a : b))
        }
```

**4f. Clear `pendingAction` at the end of `processTurn`'s `set()` call:**

Add `pendingAction: null,` to the `set()` call at the end of `processTurn` (around line 633).

**Why:** This preserves the existing auto-battle behavior (no `pendingAction` is set when `processTurn` is called directly from the timer). In manual mode, when `useSkill` is called with a `targetId`, the action is stored and `processTurn` checks it when that unit's turn comes. If the target is not found in the living foes (e.g., it was killed by a faster unit earlier in the turn), the auto-targeting fallback applies. The `pendingAction` is always cleared at the end of the turn to prevent stale state.

---

### Step 5: Fix BattleHUD battleMode prop type

**File:** `apps/mobile/src/components/campaign/BattleHUD.tsx`

**Before (line 20 and 249):**
```ts
import type { BattleUnit, TurnLogEntry, Element } from '../../stores/battle'
// ...
  battleMode: string
```

**After:**
```ts
import type { BattleUnit, TurnLogEntry, Element, BattleMode } from '../../stores/battle'
// ...
  battleMode: BattleMode
```

**Why:** Strengthens the type to the actual union. The caller (`BattleScreen.tsx`) already passes the correctly-typed value from the store. This change makes the comparison on line 307 (`battleMode !== 'full_auto'`) type-checked, catching typos at compile time.

---

### Step 6: Update tests

**File:** `apps/mobile/src/__tests__/stores/battle.test.ts`

**6a. Update `calculateDamage` tests to mock `crypto.getRandomValues` instead of `Math.random`:**

The existing tests use `vi.spyOn(Math, 'random').mockReturnValue(0.5)`. These need to be replaced with a `crypto.getRandomValues` mock.

**Add a helper at the top of the test file (after imports):**
```ts
/**
 * Mock crypto.getRandomValues to return a deterministic value.
 * Returns a Uint32Array with a value that maps to the desired [0, 1) output.
 * mockSecureRandom(0.5) means secureRandom() returns 0.5.
 */
function mockSecureRandom(value: number) {
  const uint32Value = Math.floor(value * 4294967296)
  vi.spyOn(crypto, 'getRandomValues').mockImplementation((array: ArrayBufferView) => {
    if (array instanceof Uint32Array) {
      array[0] = uint32Value
    }
    return array
  })
}
```

**Replace all `vi.spyOn(Math, 'random').mockReturnValue(X)` calls:**
- `vi.spyOn(Math, 'random').mockReturnValue(0.5)` becomes `mockSecureRandom(0.5)`
- `vi.spyOn(Math, 'random').mockReturnValue(0.0)` becomes `mockSecureRandom(0.0)`
- `vi.spyOn(Math, 'random').mockReturnValue(1.0)` becomes `mockSecureRandom(1.0)`

Note: `mockSecureRandom(1.0)` will map to `Math.floor(1.0 * 4294967296) = 4294967296`, but since `Uint32Array` wraps at 2^32, this becomes 0, meaning `secureRandom()` returns 0. For the max-variance test, use `mockSecureRandom(0.999999)` instead (which maps to `Uint32Array` value `4294963200`, and `4294963200/4294967296 ~= 0.999999`). Alternatively, mock with the raw uint32 value `4294967295` directly for maximum output.

The cleaner approach: change the mock to operate at the uint32 level.

```ts
function mockSecureRandomUint32(uint32Value: number) {
  vi.spyOn(crypto, 'getRandomValues').mockImplementation((array: ArrayBufferView) => {
    if (array instanceof Uint32Array) {
      array[0] = uint32Value
    }
    return array
  })
}
```

Then:
- `mockReturnValue(0.5)` -> `mockSecureRandomUint32(2147483648)` (2^31, maps to 0.5)
- `mockReturnValue(0.0)` -> `mockSecureRandomUint32(0)` (maps to 0.0)
- `mockReturnValue(1.0)` -> `mockSecureRandomUint32(4294967295)` (maps to 4294967295/4294967296 ~= 0.99999999977, close enough to 1.0 for the variance test)

For the `damage variance stays within 0.95-1.05 range` test:
- Min: `mockSecureRandomUint32(0)` -> variance = 0.95 -> dmg = 190 (unchanged)
- Max: `mockSecureRandomUint32(4294967295)` -> variance ~= 1.04999... -> dmg = `Math.round(200 * 1.04999...)` = 210 (unchanged)

**6b. Add test for multi-wave enemy spawning:**

```ts
it('spawns new enemies when advancing to next wave', () => {
  const multiWaveStage: StageData = {
    ...mockStage,
    enemies: [{ name: 'Weak Zombie', element: 'decay', hp: 1, atk: 1, def: 0, spd: 1 }],
    waves: 3,
  }

  useBattleStore.getState().setTeamSlot(0, dpsChar)
  useBattleStore.getState().startBattle(multiWaveStage)
  useBattleStore.getState().processTurn()

  // Should advance to wave 2 with fresh enemies
  const state = useBattleStore.getState()
  expect(state.currentWave).toBe(2)
  expect(state.battlePhase).toBe('battling')
  expect(state.enemyUnits.length).toBeGreaterThan(0)
  expect(state.enemyUnits.every((e) => e.isAlive)).toBe(true)
  expect(state.enemyUnits.every((e) => e.currentHp === e.maxHp)).toBe(true)
})
```

**6c. Add test for useSkill honoring targetId:**

```ts
it('honors targetId when provided in manual mode', () => {
  const twoEnemyStage: StageData = {
    ...mockStage,
    enemies: [
      { name: 'Enemy A', element: 'decay', hp: 9999, atk: 1, def: 0, spd: 1 },
      { name: 'Enemy B', element: 'decay', hp: 9999, atk: 1, def: 0, spd: 1 },
    ],
  }

  useBattleStore.getState().setTeamSlot(0, dpsChar)
  useBattleStore.getState().setBattleMode('manual')
  useBattleStore.getState().startBattle(twoEnemyStage)

  const enemies = useBattleStore.getState().enemyUnits
  const targetEnemy = enemies[1] // Specifically target Enemy B

  useBattleStore.getState().useSkill(
    useBattleStore.getState().allyUnits[0].id,
    0,
    targetEnemy.id,
  )

  // Enemy B should have taken damage, not Enemy A
  const afterState = useBattleStore.getState()
  const enemyA = afterState.enemyUnits.find((e) => e.name === 'Enemy A')!
  const enemyB = afterState.enemyUnits.find((e) => e.name === 'Enemy B')!

  // The DPS ally targets lowest HP by default. Both start at 9999.
  // With manual targeting, Enemy B should be hit instead of the auto-target.
  expect(enemyB.currentHp).toBeLessThan(9999)
})
```

**6d. Update `resetBattle` test to verify `stageData` and `pendingAction` are cleared:**

Add assertions:
```ts
expect(state.stageData).toBeNull()
expect(state.pendingAction).toBeNull()
```

---

## Verification Checklist

- [ ] `Math.random()` no longer appears anywhere in `battle.ts` (search confirms)
- [ ] `pnpm typecheck` passes (BattleHUD prop type change may surface any hidden misuse)
- [ ] `pnpm test` passes with updated mocks (all `vi.spyOn(Math, 'random')` replaced)
- [ ] Multi-wave battle: Start a 3-wave stage, defeat all enemies in wave 1 -> wave counter advances to 2 AND fresh enemies appear with full HP
- [ ] Multi-wave battle: Defeat all enemies in waves 1, 2, and 3 -> victory screen appears
- [ ] Single-wave battle: Unchanged behavior (no regression)
- [ ] Manual mode targeting: Use `useSkill` with a specific `targetId` -> that enemy takes damage (not auto-selected target)
- [ ] Auto/semi-auto mode: `processTurn` continues to auto-select targets (no `pendingAction` interference)
- [ ] `calculateDamage` output range unchanged: values should still fall within [0.95x, 1.05x) of the base damage
- [ ] `BattleHUD` renders correctly with typed `battleMode` prop (skill buttons hidden in `full_auto`, shown in other modes)
- [ ] Enemy IDs per wave are unique (no React key warnings in console)

## Rollback Plan

All changes are in 3 files. If the fix causes issues:
1. Revert `apps/mobile/src/stores/battle.ts` to the previous version
2. Revert `apps/mobile/src/components/campaign/BattleHUD.tsx` to the previous version
3. Revert `apps/mobile/src/__tests__/stores/battle.test.ts` to the previous version

Each bug fix is somewhat independent within `battle.ts`, so partial rollback is possible by reverting specific changes:
- Bug A (Math.random): Revert `secureRandom` function and `calculateDamage` line
- Bug B (wave spawn): Revert `stageData` state field, `createEnemyUnits` helper, and wave-advance block
- Bug C (BattleHUD type): Revert import and prop type in BattleHUD.tsx
- Bug D (targetId): Revert `pendingAction` state field and `useSkill`/`processTurn` changes

## Follow-up Items

- **Close duplicate ticket:** `ops/bugs/high-battle-store-uses-math-random.md` should be closed as duplicate of `critical-battle-uses-math-random.md` once fixed.
- **Per-wave enemy definitions (enhancement):** The current fix re-uses the same enemy composition for every wave. A future enhancement could add an optional `wave_enemies` field to `StageData` in the theme JSON to support distinct enemy compositions per wave. This is a content/design decision, not a bug.
- **Boss wave behavior:** Currently, if a stage has a boss AND enemies AND multiple waves, the boss re-spawns every wave. This may or may not be intended. Consider adding logic to only spawn the boss on the final wave if that is the desired design. This should be a separate ticket.
- **Skill selection in manual mode:** The current fix only addresses target selection. The skill selection itself (`skillIndex` from `useSkill`) is not yet wired into `processTurn` -- the unit still picks its own skill via the auto-battle logic. A future enhancement should honor the player's skill choice in manual mode as well. The `pendingAction` state already stores `skillIndex` for this purpose.
- **Wave transition UI:** When waves advance, there is no visual feedback (e.g., "Wave 2!" announcement). This is a UX enhancement, not part of this bug fix.
- **crypto.getRandomValues polyfill check:** Verify that the Expo/Hermes runtime supports `crypto.getRandomValues` without a polyfill. As of Expo SDK 50+, this is available natively. If using an older SDK, the `expo-crypto` package provides the polyfill.
