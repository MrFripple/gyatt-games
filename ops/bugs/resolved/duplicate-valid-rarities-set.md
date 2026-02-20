# Bug: Duplicate VALID_RARITIES Set in inventory.ts and character.ts

## Severity — **Low** — Code duplication, not a runtime bug

## Symptom
Both route files create the same `Set<string>` from `RARITY_ORDER`.

## Root Cause
No shared validation constants for rarity/element/class lookups.

- `worker/src/routes/character.ts:28` — `const VALID_RARITIES = new Set<string>(RARITY_ORDER)`
- `worker/src/routes/inventory.ts:82` — `const VALID_RARITIES = new Set<string>(RARITY_ORDER)`
- `character.ts:29-30` — `VALID_ELEMENTS` and `VALID_CLASSES` with hardcoded string arrays that duplicate engine union types

## Category — backend

## Fix
Move `VALID_RARITIES`, `VALID_ELEMENTS`, and `VALID_CLASSES` to `worker/src/lib/validation.ts` as shared exports.

**Size: Small** (2-3 files, mechanical refactor)

## Relevant Files
- `worker/src/routes/character.ts:28-30`
- `worker/src/routes/inventory.ts:82`
- `worker/src/lib/validation.ts`

## Discovered By — clean-code-sweeper agent — 2026-02-14
