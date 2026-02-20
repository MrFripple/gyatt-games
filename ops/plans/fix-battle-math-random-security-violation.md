# Fix Plan: Replace Math.random() with Crypto RNG in Battle Store

## Source Bug Ticket(s)
- `ops/bugs/critical-battle-uses-math-random.md`
- `ops/bugs/high-battle-store-uses-math-random.md` (confirmed duplicate -- same line of code, same file)

## Severity: Critical (per SECURITY.md zero-tolerance policy)

## Supersedes
This plan supersedes and replaces the Math.random fix portion (Step 1) of `ops/plans/fix-mobile-battle-domain-bugs.md`. That consolidated plan covers five battle bugs; this plan isolates the security-critical RNG fix for standalone execution. The remaining four bugs in that plan (wave spawn, BattleHUD type, useSkill targetId, and test updates) are independent and can proceed separately.

---

## Root Cause Analysis

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/battle.ts`, line 61
**Code:**
```ts
const variance = 0.95 + Math.random() * 0.1
```

`Math.random()` uses xorshift128+ in V8/Hermes. Given ~600 observed outputs, an attacker can reconstruct the internal PRNG state and predict all future outputs. `SECURITY.md` Section 1 explicitly bans `Math.random()` for all game logic -- no exceptions for client-side code.

**Why this matters beyond policy compliance:**
1. The battle system awards rewards (star ratings, first-clear bonuses, repeatable loot) based on battle outcomes. Predictable damage rolls let attackers guarantee optimal outcomes.
2. If PvP or competitive features are added (the mobile codebase already has `PvPArenaScreen.tsx`), this becomes a real exploit vector.
3. `calculateDamage` is a pure exported function -- any future consumer (e.g., the engine package) inherits the insecure RNG.

**Escalation context:** Bug Fixer Agent correctly escalated because `apps/mobile/src/stores/battle.ts` is owned by Mobile Campaign Agent (Agent 4) and outside bug-fixer workspace boundaries.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/apps/mobile/src/stores/battle.ts` | `battle-execute` | Add `secureRandom()` helper; replace 1 line in `calculateDamage` | Low |
| `zombie/apps/mobile/src/__tests__/stores/battle.test.ts` | `battle-execute` | Update mocks from `Math.random` to `crypto.getRandomValues` | Low |

**Files that import `calculateDamage` or `battle.ts` but need NO changes:**
- `screens/campaign/BattleScreen.tsx` -- calls `processTurn()` which calls `calculateDamage` internally; no API change
- `components/campaign/BattleHUD.tsx` -- UI only, no damage calculation
- All other campaign screens/components -- use types or navigation state only

---

## Solution Design

Replace the single `Math.random()` call with a local `secureRandom()` helper function that uses `crypto.getRandomValues()`. This is the minimal possible diff (1 new function, 1 line changed).

**Why NOT inject `rng` as a parameter (like the engine package does):**
The engine pattern (`rng: () => number` with no default) exists because engine functions are called from the worker, where the secure RNG lives in a different module (`validation.ts`). In React Native, `crypto.getRandomValues()` is globally available (Hermes supports it since React Native 0.70+, and Expo SDK 52 uses Hermes). Injecting it would change the function signature, breaking both call sites (lines 569 and 590) and the test interface, for zero safety benefit. The engine pattern makes sense for cross-package boundaries; this is a single-file internal function.

### Alternatives Considered
- **Alternative A: Add `rng` parameter matching engine pattern.** Rejected. Changes the public API of `calculateDamage`, requires updating both call sites in `processTurn`, and requires all tests to pass an RNG function. Over-engineering for an internal function.
- **Alternative B: Import `secureRandom` from the engine or worker package.** Rejected. The engine package does not export `secureRandom` (the worker does). Importing worker code from mobile violates package boundaries. The function is 3 lines -- duplicating it is cleaner than cross-package coupling.

---

## Implementation Steps

### Step 1: Add secureRandom helper and replace Math.random()

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/battle.ts`

**Before (lines 48-63):**
```ts
/**
 * Damage formula from balance.json:
 *   damage = (ATK * skill_multiplier) * (1 - DEF / (DEF + 500)) * element_modifier * variance
 */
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
  return array[0] / 0x1_0000_0000 // divide by 2^32 for [0, 1) range
}

/**
 * Damage formula from balance.json:
 *   damage = (ATK * skill_multiplier) * (1 - DEF / (DEF + 500)) * element_modifier * variance
 */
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

**Why:** Dividing by `0x1_0000_0000` (2^32) rather than `0xFFFFFFFF` (2^32 - 1) ensures the output range is `[0, 1)` -- identical to `Math.random()` semantics. The naming convention `secureRandom` matches the worker package's helper in `validation.ts`.

**Test:** After this change, the variance range [0.95, 1.05) is mathematically unchanged. The only behavioral difference is unpredictability of the source.

---

### Step 2: Update test mocks

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/__tests__/stores/battle.test.ts`

**Add a mock helper at the top of the test file (after imports):**
```ts
/**
 * Mock crypto.getRandomValues to produce a deterministic value.
 * The uint32 value maps to secureRandom() output as: value / 2^32
 *
 * Common values:
 *   0          -> secureRandom() returns 0.0    -> variance 0.95  (min)
 *   2147483648 -> secureRandom() returns 0.5    -> variance 1.0   (mid)
 *   4294967295 -> secureRandom() returns ~1.0   -> variance ~1.05 (max)
 */
function mockSecureRandom(uint32Value: number) {
  vi.spyOn(crypto, 'getRandomValues').mockImplementation((array: ArrayBufferView) => {
    if (array instanceof Uint32Array) {
      array[0] = uint32Value
    }
    return array
  })
}
```

**Replace all `vi.spyOn(Math, 'random')` calls:**
- `vi.spyOn(Math, 'random').mockReturnValue(0.5)` becomes `mockSecureRandom(2147483648)` (0.5 * 2^32)
- `vi.spyOn(Math, 'random').mockReturnValue(0.0)` becomes `mockSecureRandom(0)`
- For max variance tests, use `mockSecureRandom(4294967295)` (produces ~0.99999999977, so variance ~1.04999)

**Add cleanup in afterEach (if not already present):**
```ts
afterEach(() => {
  vi.restoreAllMocks()
})
```

**Why:** Tests need deterministic RNG to assert specific damage values. The mock intercepts `crypto.getRandomValues` at the same abstraction level as the old `Math.random` mock.

---

## Verification Checklist

- [ ] `grep -r "Math.random" zombie/apps/mobile/src/stores/battle.ts` returns zero results
- [ ] `pnpm typecheck` passes (no type errors from the change)
- [ ] `pnpm test` passes (all battle tests green with new mocks)
- [ ] `calculateDamage(200, 100, 1.0, 'decay', 'decay')` returns values in the expected range (approximately 127-140 depending on RNG)
- [ ] The damage variance range [0.95x, 1.05x) is mathematically unchanged
- [ ] No `vi.spyOn(Math, 'random')` calls remain in battle test file

## Rollback Plan

Two changes, both trivially revertible:
1. Revert `secureRandom()` helper and change line 61 back to `Math.random()` in `battle.ts`
2. Revert test mocks back to `vi.spyOn(Math, 'random')` in `battle.test.ts`

No other files, packages, or database state are affected.

## Follow-up Items

- **Close duplicate ticket:** `ops/bugs/high-battle-store-uses-math-random.md` should be marked resolved as duplicate when this fix lands.
- **Crypto polyfill check:** Verify Hermes engine in Expo SDK 52 / React Native 0.76 provides `crypto.getRandomValues` natively. It has since RN 0.70, but if the build target is older, `expo-crypto` provides the polyfill.
- **Codebase-wide audit:** Run `grep -r "Math.random" zombie/apps/mobile/src/` to ensure no other game logic uses `Math.random()`. The gacha screens, inventory, and shop should not need RNG, but verify.
