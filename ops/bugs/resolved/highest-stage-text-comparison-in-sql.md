# Bug: highest_stage_cleared SQL comparison uses TEXT ordering instead of numeric

## Severity -- **High**
Campaign progress tracking will fail to update highest_stage_cleared when clearing stages with multi-digit stage numbers (e.g., stage 1-10 will not overwrite stage 1-9 as the highest cleared stage).

## Symptom
A user clears stage 1-9, then clears stage 1-10. The `user_progress.highest_stage_cleared` remains "1-9" because the SQL TEXT comparison `"1-10" > "1-9"` evaluates to false (lexicographic: "1-10" < "1-9" because character '1' < '9' at position 3). This means feature unlocks, idle reward rates, and speed tier progression tied to stage 1-10+ will not trigger.

## Root Cause
`/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts` lines 700-708 -- the upsert SQL for `user_progress` compares `highest_stage_cleared` as TEXT:

```sql
ON CONFLICT (user_id) DO UPDATE SET
  highest_stage_cleared = CASE
    WHEN user_progress.highest_stage_cleared IS NULL THEN EXCLUDED.highest_stage_cleared
    ELSE CASE WHEN EXCLUDED.highest_stage_cleared > user_progress.highest_stage_cleared
         THEN EXCLUDED.highest_stage_cleared ELSE user_progress.highest_stage_cleared END
  END,
```

The `>` operator on TEXT columns performs lexicographic comparison, not numeric. For stage IDs like "1-9" vs "1-10", this gives the wrong result.

Affected stage transitions (all TEXT comparisons that fail):
- "1-10" should be > "1-9" but TEXT says "1-10" < "1-9"
- "2-10" should be > "2-9" but TEXT says "2-10" < "2-9"
- "3-10" should be > "3-9" but TEXT says "3-10" < "3-9"

## Category -- backend

## Fix
The comparison already happens correctly in the JavaScript code above the SQL (lines 650-660 use `stageIdToNumber()` for comparison). The SQL only needs to set the value -- the JS code already determines whether `newHighestStage` should be set. Two approaches:

**Option A (preferred):** Replace the SQL CASE with a simpler unconditional set since the JS already did the comparison:
```sql
ON CONFLICT (user_id) DO UPDATE SET
  highest_stage_cleared = COALESCE($2, user_progress.highest_stage_cleared),
```
But only pass `$2` as `effectiveHighest` which is already correctly computed.

**Option B:** Store `sort_order` (the linear stage number) alongside the stage ID and compare on that instead:
```sql
ELSE CASE WHEN stageIdToNumber(EXCLUDED.highest_stage_cleared) > stageIdToNumber(user_progress.highest_stage_cleared)
```
(This requires a Postgres function or an additional integer column.)

**Option C:** Use the `sort_order` column from the `stages` table with a subquery.

- **Size:** Small (1 file, clear fix -- Option A)
- **Suggested approach:** Option A is simplest since the JS already computes `effectiveHighest` correctly. Just trust it and do an unconditional set.

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:700-713` -- the upsert SQL
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/campaign.ts:648-661` -- the JS comparison (correct)

## Discovered By
QA Agent -- 2026-02-15

## Reproduction Steps
1. Create a user and clear stages 1-1 through 1-9
2. Clear stage 1-10
3. Query `SELECT highest_stage_cleared FROM user_progress WHERE user_id = ?`
4. Expected: "1-10". Actual: "1-9" (unchanged)
5. All feature unlocks gated at stage 1-10+ (tower, weekly_missions) remain locked.

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-15
- **Changes made:**
  - `worker/src/routes/campaign.ts:701-712` -- Replaced the TEXT-based CASE/WHEN comparison with `COALESCE(EXCLUDED.highest_stage_cleared, user_progress.highest_stage_cleared)`. The JavaScript code at lines 654-665 already computes the correct `effectiveHighest` using `stageIdToNumber()` for numeric comparison. The SQL now unconditionally trusts the JS-computed value, which is only set when the new stage is numerically higher.
- **Verification:** typecheck pass, all tests pass. The SQL no longer performs lexicographic comparison on stage IDs.
