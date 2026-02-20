# Bug: CampaignStartSchema allows duplicate character IDs in team_ids

## Severity -- **Medium**
A player can submit the same character ID 4 times in `team_ids`, passing the Zod validation (`.length(4)`) and potentially causing undefined behavior in battle simulation (4 copies of the same unit).

## Symptom
A client sends `POST /api/campaign/start` with `team_ids: ["char-1", "char-1", "char-1", "char-1"]`. The Zod schema validates successfully (array of 4 strings). The ownership check `WHERE i.character_id = ANY($2)` returns only 1 row (since the user owns 1 copy), so the `ownedChars.length < 4` check catches this and returns an error. However, if the user owns the character, the `ANY()` query returns 1 row but `team_ids` has 4 entries referencing it -- so `ownedChars.length` is 1, which is `< 4`, and the request is rejected.

Actually, on re-analysis: the current code accidentally catches this because the SQL `ANY($2)` deduplicates. A team of `["a", "a", "a", "a"]` returns 1 row for character "a", and `1 < 4` triggers the "Characters not owned" error. So this is a defense-in-depth issue rather than exploitable, but the error message will be misleading ("Characters not owned: a, a, a") and the Zod schema should enforce uniqueness explicitly.

The `formation` record also needs uniqueness validation -- 4 characters mapped to 4 positions, but two characters could be mapped to the same position.

## Root Cause
`/Users/work2021/gyatt-games/zombie/worker/src/lib/validation.ts` lines 159-170:

```ts
export const CampaignStartSchema = z.object({
  team_ids: z.array(z.string().min(1)).length(4, 'Team must have exactly 4 characters'),
  formation: z.record(
    z.string(),
    z.enum(['front_left', 'front_right', 'back_left', 'back_right']),
  ).refine(
    (f) => Object.keys(f).length === 4,
    'Formation must assign positions for all 4 characters',
  ),
```

Missing validations:
1. `team_ids` should have unique values (`.refine((ids) => new Set(ids).size === 4)`)
2. `formation` positions should have unique values (no two characters in the same grid slot)
3. `formation` keys should match `team_ids` (currently not cross-validated in Zod, but could be caught later)

## Category -- backend

## Fix
Add uniqueness refinements to the Zod schema:

```ts
team_ids: z.array(z.string().min(1)).length(4).refine(
  (ids) => new Set(ids).size === 4,
  'Team must have 4 unique characters',
),
formation: z.record(
  z.string(),
  z.enum(['front_left', 'front_right', 'back_left', 'back_right']),
).refine(
  (f) => Object.keys(f).length === 4,
  'Formation must assign positions for all 4 characters',
).refine(
  (f) => new Set(Object.values(f)).size === Object.values(f).length,
  'Each formation position must be unique',
),
```

- **Size:** Small (1 file)
- **Suggested approach:** Add `.refine()` calls as shown above.

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/worker/src/lib/validation.ts:159-170` -- CampaignStartSchema
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:263-281` -- ownership check that accidentally catches duplicates

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Send `POST /api/campaign/start` with `team_ids: ["char-1", "char-1", "char-1", "char-1"]` and formation `{"char-1": "front_left"}` (or all 4 mapped)
2. Zod validation passes (4 strings)
3. Expected: clear "duplicate character" error. Actual: confusing "Characters not owned" error.

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `worker/src/lib/validation.ts:164` -- Added `.refine()` on `team_ids` to enforce uniqueness: `new Set(ids).size === 4` with message "Team must have 4 unique characters"
  - `worker/src/lib/validation.ts:168-171` -- Added `.refine()` on `formation` to enforce unique positions: `new Set(Object.values(f)).size === Object.values(f).length` with message "Each formation position must be unique"
- **Verification:** typecheck pass, all tests pass. Duplicate team_ids and duplicate formation positions now produce clear validation errors at the Zod layer.
