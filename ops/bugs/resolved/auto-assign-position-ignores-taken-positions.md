# Bug: autoAssignPosition always returns front_left or back_left, ignoring already-taken positions

## Severity -- **Low**
When a character has no explicit position in the `positions` record, `autoAssignPosition()` is called but always returns `front_left` (for tanks) or `back_left` (for others), regardless of whether those positions are already taken by other characters. This can result in multiple units sharing the same formation slot.

## Symptom
If two characters have no explicit position assigned and both are non-tanks, both will be placed at `back_left`. In practice this is unlikely because the client always sends a full `formation` record (validated by Zod to have exactly 4 entries), but it's a logic bug in the engine code that could cause issues if `createFormationUnits` is used elsewhere without full position records.

## Root Cause
`/Users/work2021/gyatt-games/zombie/packages/engine/src/formation.ts` lines 69-77:

```ts
export function autoAssignPosition(
  char: TeamCharacter,
  _team: TeamCharacter[],
  _taken: Record<string, FormationPosition>,
): FormationPosition {
  const isFrontRow = char.class === 'tank'
  if (isFrontRow) return 'front_left'
  return 'back_left'
}
```

The `_team` and `_taken` parameters are unused (prefixed with `_`). The function should check which positions are already taken and assign to an open slot.

## Category -- engine

## Fix
Implement proper position assignment that checks `_taken`:

```ts
export function autoAssignPosition(
  char: TeamCharacter,
  _team: TeamCharacter[],
  taken: Record<string, FormationPosition>,
): FormationPosition {
  const takenPositions = new Set(Object.values(taken))
  const isFrontRow = char.class === 'tank'
  const preferred = isFrontRow
    ? ['front_left', 'front_right', 'back_left', 'back_right'] as const
    : ['back_left', 'back_right', 'front_left', 'front_right'] as const
  return preferred.find((p) => !takenPositions.has(p)) ?? 'back_left'
}
```

- **Size:** Small (1 file)

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/packages/engine/src/formation.ts:69-77` -- autoAssignPosition

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Call `createFormationUnits(team, {})` with an empty positions record and 4 non-tank characters
2. All 4 units will be placed at `back_left`
3. Expected: each unit gets a unique formation position

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `packages/engine/src/formation.ts:71-79` -- Rewrote `autoAssignPosition()` to check already-taken positions. The `taken` parameter (previously ignored as `_taken`) is now used to build a `Set` of occupied positions. Tanks prefer front row (`front_left, front_right, back_left, back_right`), others prefer back row (`back_left, back_right, front_left, front_right`). Falls back to `'back_left'` if all positions are taken (should never happen with 4-unit teams).
- **Verification:** typecheck pass, engine tests pass (289/289 including 20 formation tests). Each auto-assigned character now gets a unique position.
