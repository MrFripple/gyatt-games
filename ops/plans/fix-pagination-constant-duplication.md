# Fix Plan: Pagination Constant Duplication (Documentation-only)

## Source Bug Ticket
`ops/bugs/low-pagination-constant-duplicated.md`

## Severity: Low
## Status: completed

---

## Root Cause Analysis

**Files:**
- `packages/engine/src/constants.ts:70-73` -- PAGINATION with snake_case (`default_limit`, `max_limit`)
- `worker/src/lib/validation.ts:25-30` -- PAGINATION with camelCase (`defaultLimit`, `maxLimit`, `minLimit`, `maxPage`)

**Verified:** Yes, two PAGINATION constants exist. However, this is **intentional by design**:

1. **Naming convention difference is deliberate.** The engine uses snake_case (matching API/DB convention for mobile consumption). The worker uses camelCase (internal JS convention).

2. **The worker has additional fields.** `minLimit` and `maxPage` are server-side validation bounds that have no meaning in the engine/mobile context.

3. **The engine PAGINATION already has a comment documenting this:** Lines 66-69 of `constants.ts` state:
   ```
   Pagination defaults for mobile/client consumption (snake_case per API convention).
   Worker defines its own PAGINATION in worker/src/lib/validation.ts with
   additional server-side fields (minLimit, maxPage).
   ```

4. **The worker PAGINATION also has a comment:** Line 24 of `validation.ts` states:
   ```
   Worker-side pagination bounds (camelCase). Separate from engine PAGINATION by design.
   ```

**Conclusion:** Both files already document the intentional separation. No code change is needed. This ticket is a **non-issue** -- the QA agent filed it as duplication, but the existing code already documents the design rationale.

---

## Solution Design

**No code changes needed.** The constants are intentionally separate, values are consistent (both use 20/100), and both files already have cross-reference comments.

**Recommendation:** Move this ticket to `ops/bugs/resolved/` with the note: "Intentional separation documented in both files. Engine PAGINATION is snake_case for mobile/API convention; worker PAGINATION is camelCase with additional server-side bounds."

---

## Verification Checklist

- [x] Both PAGINATION constants have matching `default_limit`/`defaultLimit` (20) and `max_limit`/`maxLimit` (100)
- [x] Both files have comments documenting the intentional separation
- [x] No consumer confusion exists (worker imports from validation.ts, mobile imports from engine)
