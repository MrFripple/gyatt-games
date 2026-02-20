# Fix Plan: Backend Code Quality Batch (3 tickets)

## Source Bug Tickets
1. `ops/bugs/low-duplicate-character-row-type-definitions.md`
2. `ops/bugs/low-engine-constants-unused-by-worker.md`
3. `ops/bugs/low-worker-claude-md-stale-file-map.md`

## Severity: Low (all three are Low)
## Status: completed

---

## Root Cause Analysis

### Bug 1: Duplicate c_-prefixed character row type definitions
**Files:** `zombie/worker/src/lib/mappers.ts:19-31`, `zombie/worker/src/routes/pull.ts:427-447`, `zombie/worker/src/routes/inventory.ts:56-75`

**Verified:** Yes. `CharacterRow` is defined in `mappers.ts` (lines 19-31) with 11 `c_`-prefixed fields. Both `PullHistoryRow` (pull.ts:427-447) and `InventoryRow` (inventory.ts:56-75) redeclare all 11 of these fields inline instead of extending `CharacterRow`. Both files already import `toCharacterFromRow` from `mappers.ts`, so the dependency already exists.

`PullHistoryRow` has 8 additional fields: `id`, `user_id`, `banner_id`, `character_id`, `rarity`, `pity_count`, `is_guaranteed`, `created_at`, `banner_name`.

`InventoryRow` has 7 additional fields: `id`, `user_id`, `character_id`, `quantity`, `level`, `is_favorite`, `obtained_at`.

### Bug 2: Engine constants unused by worker
**Files:** `zombie/packages/engine/src/constants.ts`

**Verified:** This is NOT a bug. The engine package is explicitly designed as a shared package used by both the worker AND the mobile app. `DEFAULT_ELEMENT_ADVANTAGE`, `RARITY_TIER`, and `DEFAULT_COSTS` are used by the mobile app's battle system and UI. The worker imports what it needs (`DEFAULT_PULL_RATES`, `DEFAULT_PITY_CONFIG`, `RARITY_ORDER`, `TOKEN_EXPIRY`, `MULTI_PULL_COUNT`, `DAILY_REWARD_CYCLE`). The constants the worker does not import are mobile-only, which is by design.

**Action:** Add JSDoc annotations documenting consumer context. No code logic changes needed.

### Bug 3: Stale worker/CLAUDE.md file map
**Files:** `zombie/worker/CLAUDE.md`

**Verified:** Yes.
1. Line 37 references `r2.ts` -- file does NOT exist in `zombie/worker/src/lib/` (confirmed via glob)
2. Line 38 references `mock-data.ts` -- file does NOT exist in `zombie/worker/src/lib/` (confirmed via glob)
3. Line 23 says `banner.ts` auth is "No" -- but `zombie/worker/src/routes/banner.ts:26` has `bannerRoutes.use('*', authGuard)` (auth IS required)
4. Line 25 says `character.ts` auth is "Optional" -- but `zombie/worker/src/routes/character.ts:25` has `characterRoutes.use('*', authGuard)` (auth IS required)
5. Missing entries for `featured-characters.ts` (exists in `zombie/worker/src/lib/`, imported by `banner.ts` and `rates.ts`) and `rate-limit.ts` (exists in `zombie/worker/src/middleware/`, imported by `pull.ts`, `auth.ts`, and `index.ts`)

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/worker/src/routes/pull.ts` | pull-execute, pull-history | Modify: PullHistoryRow extends CharacterRow | **Low** (type-only) |
| `zombie/worker/src/routes/inventory.ts` | inventory-list, inventory-detail, inventory-favorite | Modify: InventoryRow extends CharacterRow | **Low** (type-only) |
| `zombie/packages/engine/src/constants.ts` | pull-execute, pity-update, battle-execute, etc. | Modify: Add JSDoc annotations | **Low** (comments only) |
| `zombie/worker/CLAUDE.md` | None (documentation) | Modify: Fix stale entries | **Low** (docs only) |

---

## Solution Design

All three fixes are isolated, type-safe or documentation-only changes. No runtime behavior changes. The TypeScript interface extension for Bug 1 produces identical type shapes at compile time, so downstream code that uses `PullHistoryRow` and `InventoryRow` will see no change.

### Alternatives Considered
- **Alternative: Move all row types to mappers.ts** -- Rejected. `PullHistoryRow` and `InventoryRow` are route-specific (their non-character fields vary per JOIN). Keeping them co-located with their route handlers improves locality.
- **Alternative: Remove unused engine constants** -- Rejected. They are used by the mobile app. Engine is a shared package by design.

---

## Implementation Steps

### Step 1: Refactor PullHistoryRow to extend CharacterRow

**File:** `zombie/worker/src/routes/pull.ts`
**Change:** Import `CharacterRow` from mappers and use interface extension.

**Before (lines 426-448):**
```ts
/** Flat row shape from the pulls triple JOIN */
interface PullHistoryRow {
  id: string
  user_id: string
  banner_id: string
  character_id: string
  rarity: string
  pity_count: number
  is_guaranteed: number
  created_at: string
  c_id: string
  c_theme_id: string
  c_name: string
  c_rarity: string
  c_description: string | null
  c_art_url: string
  c_art_alt_url: string | null
  c_stats_json: string | null
  c_element: string | null
  c_class: string | null
  c_created_at: string
  banner_name: string
}
```

**After:**
```ts
/** Flat row shape from the pulls triple JOIN — extends CharacterRow for c_-prefixed character columns */
interface PullHistoryRow extends CharacterRow {
  id: string
  user_id: string
  banner_id: string
  character_id: string
  rarity: string
  pity_count: number
  is_guaranteed: number
  created_at: string
  banner_name: string
}
```

**Import change:** The file already imports `toCharacterFromRow` from `'../lib/mappers'`. Add `CharacterRow` to the import:

**Before (line 39):**
```ts
import { toCharacterFromRow } from '../lib/mappers'
```

**After:**
```ts
import { toCharacterFromRow, type CharacterRow } from '../lib/mappers'
```

**Why:** Eliminates 11 lines of duplicated type fields. If character columns change in the schema, only `CharacterRow` in `mappers.ts` needs updating.

**Test:** `pnpm typecheck` should pass with no changes to runtime behavior.

---

### Step 2: Refactor InventoryRow to extend CharacterRow

**File:** `zombie/worker/src/routes/inventory.ts`
**Change:** Import `CharacterRow` and use interface extension.

**Before (lines 56-75):**
```ts
/** Flat row shape from the inventory JOIN characters query */
interface InventoryRow {
  id: string
  user_id: string
  character_id: string
  quantity: number
  level: number
  is_favorite: number
  obtained_at: string
  c_id: string
  c_theme_id: string
  c_name: string
  c_rarity: string
  c_description: string | null
  c_art_url: string
  c_art_alt_url: string | null
  c_stats_json: string | null
  c_element: string | null
  c_class: string | null
  c_created_at: string
}
```

**After:**
```ts
/** Flat row shape from the inventory JOIN characters query — extends CharacterRow for c_-prefixed columns */
interface InventoryRow extends CharacterRow {
  id: string
  user_id: string
  character_id: string
  quantity: number
  level: number
  is_favorite: number
  obtained_at: string
}
```

**Import change:** The file already imports `toCharacterFromRow` from `'../lib/mappers'`. Add `CharacterRow`:

**Before (line 24):**
```ts
import { toCharacterFromRow } from '../lib/mappers'
```

**After:**
```ts
import { toCharacterFromRow, type CharacterRow } from '../lib/mappers'
```

**Why:** Same rationale as Step 1.

**Test:** `pnpm typecheck` should pass with no changes to runtime behavior.

---

### Step 3: Add consumer context JSDoc to engine constants

**File:** `zombie/packages/engine/src/constants.ts`
**Change:** Add JSDoc annotations to clarify which constants are mobile-only vs shared.

Add a comment block before `RARITY_ORDER` (line 42):
```ts
/**
 * Rarity tiers ordered from lowest to highest -- useful for sorting and comparisons.
 * Used by: worker (inventory, character routes), mobile (rarity displays).
 */
```

Add a comment block before `RARITY_TIER` (line 45):
```ts
/**
 * Map rarity to a numeric tier for sorting (higher = rarer).
 * Used by: mobile (battle system, comparisons). Worker uses SQL CASE expression instead.
 */
```

Add a comment block before `DEFAULT_COSTS` (line 36):
```ts
/**
 * Default pull costs in currency units.
 * Used by: mobile (UI cost display before banner data loads). Worker reads costs from DB per-banner.
 */
```

Add a comment block before `DEFAULT_ELEMENT_ADVANTAGE` (line 76):
```ts
/**
 * Default element advantage map (attacker element -> weak defender element).
 * Used by: mobile (battle system). Not used by worker (battle is client-side).
 */
```

Add a comment block before `PAGINATION` (line 70):
```ts
/**
 * Pagination defaults for mobile/client consumption (snake_case per API convention).
 * Worker defines its own PAGINATION in worker/src/lib/validation.ts with
 * additional server-side fields (minLimit, maxPage).
 */
```

**Note:** The PAGINATION constant already has an accurate comment (lines 66-69). Just verify it is present. No change needed there.

**Why:** Prevents future "unused code" tickets from being filed against these intentionally mobile-only constants.

**Test:** No runtime change. Comments only.

---

### Step 4: Fix stale worker/CLAUDE.md file map

**File:** `zombie/worker/CLAUDE.md`

**Change 1:** Fix auth column for `banner.ts` (line 23). Change "No" to "Yes".

**Before:**
```
| `banner.ts` | GET `/banners`, `/banners/:id` | No | Active banners with rates |
```

**After:**
```
| `banner.ts` | GET `/banners`, `/banners/:id` | Yes | Active banners with rates |
```

**Change 2:** Fix auth column for `character.ts` (line 25). Change "Optional" to "Yes".

**Before:**
```
| `character.ts` | GET `/characters`, `/characters/:id` | Optional | Gallery/codex with ownership status |
```

**After:**
```
| `character.ts` | GET `/characters`, `/characters/:id` | Yes | Gallery/codex with ownership status |
```

**Change 3:** Remove stale entries. Delete lines 37-38 (r2.ts and mock-data.ts entries):

**Remove:**
```
| `r2.ts` | `getAssetUrl()`, `uploadAsset()` | Character art URLs |
| `mock-data.ts` | Stub responses | Phase 0 leftovers — delete as replaced |
```

**Change 4:** Add missing entries. In the Libraries section, add:

```
| `featured-characters.ts` | `loadFeaturedCharacters()` | Banner + rates routes |
```

**Change 5:** Add missing middleware entry. In the Middleware section:

**Before:**
```
### Middleware (`src/middleware/`)
| File | Purpose |
|------|---------|
| `auth.ts` | Verifies Bearer JWT, attaches `userId` to Hono context |
```

**After:**
```
### Middleware (`src/middleware/`)
| File | Purpose |
|------|---------|
| `auth.ts` | Verifies Bearer JWT, attaches `userId` to Hono context |
| `rate-limit.ts` | Per-user rate limiting for pull and auth routes |
```

**Why:** Stale documentation misleads agents working on the codebase. Incorrect auth column values could cause agents to skip auth handling when modifying routes.

**Test:** Manual verification against actual file structure.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes (Steps 1-2)
- [ ] `pnpm test` passes (no runtime behavior changes)
- [ ] `PullHistoryRow` in pull.ts has exactly the same field set as before (pull-specific + inherited c_ fields)
- [ ] `InventoryRow` in inventory.ts has exactly the same field set as before (inventory-specific + inherited c_ fields)
- [ ] Worker CLAUDE.md file map entries match actual files in `zombie/worker/src/`
- [ ] All route auth columns in CLAUDE.md match actual middleware usage

## Rollback Plan

Steps 1-2 are type-only refactors. If `pnpm typecheck` fails after the change, revert `pull.ts` and `inventory.ts` to their previous interface definitions. Steps 3-4 are comment/documentation changes with zero code risk.

## Follow-up Items

- **Pagination constant duplication (ticket #8):** The worker's PAGINATION and engine's PAGINATION are intentionally separate with different naming conventions (camelCase vs snake_case) and the worker has additional fields (minLimit, maxPage). The engine constant's JSDoc already documents this. No consolidation needed.
