# Bug: AudioCategorySchema defined but never used

## Severity -- **Low**
The `AudioCategorySchema` Zod enum was added to `validation.ts` per the plan (Step 12), but it is never imported or used by any route. The audio routes use an inline `VALID_CATEGORIES` Set instead.

## Symptom
Dead code in `worker/src/lib/validation.ts:132-135`. The `AudioCategorySchema` export has zero consumers.

## Root Cause
The audio clips route validates the `category` query param using a manually-defined `VALID_CATEGORIES` Set in `worker/src/routes/audio.ts:26-29`:

```ts
const VALID_CATEGORIES = new Set<string>([
  'voice_profile', 'voice_combat', 'voice_summon',
  'voice_affinity', 'sfx_combat', 'sfx_ui',
])
```

This duplicates the same list that exists in:
1. `AudioCategorySchema` in `validation.ts` (Zod enum)
2. `AudioCategory` type in `packages/engine/src/types.ts` (TypeScript union)
3. `CHECK` constraint in `migration-audio.sql` (SQL)

Having the same list in 4 places creates a maintenance burden -- if a new category is added, all 4 must be updated.

## Category -- backend

## Fix
Either use the `AudioCategorySchema` for validation or remove it. The simpler fix is to use the schema.

- **Size:** Small (1-2 files)
- **Suggested approach:** In `worker/src/routes/audio.ts`, replace the `VALID_CATEGORIES` Set with validation via `AudioCategorySchema`:
  ```ts
  import { AudioCategorySchema } from '../lib/validation'
  // ...
  const rawCategory = c.req.query('category')
  const parsed = rawCategory ? AudioCategorySchema.safeParse(rawCategory) : undefined
  const category = parsed?.success ? parsed.data : undefined
  ```
  This eliminates the duplicate Set and uses the Zod schema as intended.

## Relevant Files
- `worker/src/lib/validation.ts:132-135` -- unused AudioCategorySchema
- `worker/src/routes/audio.ts:26-29` -- duplicate VALID_CATEGORIES Set
- Related tickets: none

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Search codebase for `AudioCategorySchema` usage -- only found in its definition
2. Search for `VALID_CATEGORIES` -- used in audio.ts routes, duplicating the same list
3. Expected: AudioCategorySchema is used for validation
4. Actual: dead code

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-14
- **Changes made:**
  - `worker/src/routes/audio.ts:21` -- Added `import { AudioCategorySchema } from '../lib/validation'`
  - `worker/src/routes/audio.ts:26-29` -- Removed the duplicate `VALID_CATEGORIES` Set definition
  - `worker/src/routes/audio.ts:100-102` -- Replaced `VALID_CATEGORIES.has(rawCategory)` with `AudioCategorySchema.safeParse(rawCategory)` for Zod-based category validation, consistent with SECURITY.md's Zod validation pattern
- **Verification:** typecheck pass, all 414 tests pass
