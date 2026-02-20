# Plan: Infection Rescue, Cleanse, and Completion

> Created: 2026-02-15
> Updated: 2026-02-15
> Status: completed (all 4 batches done: Steps 1-22)
> Priority: P1 (high -- core engagement loop, 70% already built)
> Estimated Size: L (6 backend endpoints, 3 mobile screens, ~15 files touched)

## Summary

Complete the remaining 30% of the Feral Tide infection system. The engine logic, database schema, and two API endpoints (`GET /status`, `POST /trigger`) are done. This plan covers the 6 missing backend endpoints (rescue mission start/complete, cleanse, timer extension, shard purchase, ward purchase), the corresponding API types, Zod validation schemas, and the mobile UI screens (rescue mission, cleanse ceremony, infection shop). The result is a fully playable infection loop from infection through rescue missions through cleansing with rewards.

## Design Reference

- `zombie/docs/implementation/IMPL_INFECTION_RESCUE.md` -- full design spec
- `zombie/PLAN.md` -- project spec (infection section)

## What Already Exists (DO NOT REBUILD)

| Layer | File | Status |
|-------|------|--------|
| Engine logic | `packages/engine/src/infection.ts` | 100% complete -- weights, timers, shards, immunity, debuffs, monetization validation, cleanse rewards. 68 tests pass. |
| Engine types | `packages/engine/src/types.ts` | Done -- `InfectionStatus`, `CharacterInfection`, `RescueHistory`, `InfectionWeight` |
| API types | `packages/engine/src/api-types.ts` | Partial -- `GetInfectionStatusResponse`, `TriggerTideRequest`, `TriggerTideResponse` exist. Missing 6 endpoint types. |
| DB schema | `worker/src/db/schema.ts` | Done -- `characterInfections`, `infectionEvents`, `characterRescueHistory` tables with all needed columns (`timer_extended`, `shard_purchases`). |
| DB migration | `worker/src/db/migrations/` | Applied -- tables deployed to both local and Neon. |
| API routes | `worker/src/routes/infection.ts` | 2 of 8 done -- `GET /status` and `POST /trigger` with lazy timer eval + lazy tide trigger. |
| Route mount | `worker/src/index.ts` | Done -- `app.route('/api/infection', infectionRoutes)` |
| Mobile hooks | `apps/mobile/src/api/useInfection.ts` | 2 hooks -- `useInfectionStatus()`, `useTriggerTide()` |
| Mobile store | `apps/mobile/src/stores/infection.ts` | Done -- `useInfectionStore` with `setFromServer`, derived `activeCount`, `hasFeral` |
| Mobile screens | `apps/mobile/src/screens/infection/InfectionStatusScreen.tsx` | Done -- displays active infections, countdown timers, Tide warning banner |
| Mobile components | `apps/mobile/src/components/infection/InfectionCard.tsx` | Done -- character portrait, pulsing glow, shard progress bar, countdown timer. Has `onPress` prop (not yet wired). |
| Navigation | `apps/mobile/src/navigation/types.ts` | Partial -- `InfectionStatus` route exists in `HomeStackParamList`. Missing rescue/cleanse routes. |

## Prerequisites

| Dependency | Status | Impact |
|-----------|--------|--------|
| Auth system | Done | Required for all endpoints |
| Inventory + Characters | Done | Required for team validation, character data |
| Currency system (Soul Gems = `premium_currency`) | Done | Required for monetization endpoints |
| Battle sessions table | Done (`battleSessions` in schema) | Reused for rescue mission sessions |
| Campaign `/start` and `/complete` pattern | Done (`routes/campaign.ts`) | Rescue missions follow the same pattern |
| `computeCombatStats()` | Done (`packages/engine/src/stat-calc.ts`) | Used to build player team + Feral boss stats |
| Stamina system | Done (`worker/src/lib/stamina.ts`) | Rescue missions cost stamina |

## Scope

### In Scope
- 6 new API endpoints on `worker/src/routes/infection.ts`
- API request/response types in `packages/engine/src/api-types.ts`
- Zod validation schemas in `worker/src/lib/validation.ts`
- New engine function `buildFeralBoss()` in `packages/engine/src/infection.ts`
- New engine function `buildRescueMissionEnemies()` in `packages/engine/src/infection.ts`
- New error codes: `INFECTION_NOT_FOUND`, `INFECTION_NOT_ACTIVE`, `CHARACTER_FERAL`, `INSUFFICIENT_SHARDS`, `ALREADY_EXTENDED`, `PURCHASE_LIMIT_REACHED`
- Mobile: 3 new screens (RescueMissionScreen, CleanseScreen, InfectionShopScreen)
- Mobile: 6 new React Query hooks for the new endpoints
- Mobile: navigation types for rescue/cleanse/shop screens
- Mobile: wire `onPress` on InfectionCard to enter rescue flow
- Mobile: update `useInfectionStore` with rescue/cleanse state

### Out of Scope
- Voice line audio file creation (content pipeline -- Person 4)
- Guild rescue integration (future feature)
- Push notifications (requires notification infrastructure)
- Animated cleansing ceremony (can use a simple success screen for now, animation polish later)
- "Reclaimed" temporary buff tracking in stat pipeline (future -- requires buff system)
- Equipment system (not yet built -- boss builder uses flat stats only)

---

## Implementation Steps

### Step 1: Add API Types to Engine

**Files to modify:**
- `packages/engine/src/api-types.ts` -- add 6 new request/response type pairs
- `packages/engine/src/types.ts` -- add `RescueMissionStage` type alias

**Details:**

Add these types after the existing `TriggerTideResponse` block (around line 452):

```ts
// ---------------------------------------------------------------------------
// Infection — Rescue Mission
// ---------------------------------------------------------------------------

export interface RescueMissionStartRequest {
  infection_id: string
  stage: 1 | 2 | 3
  team_ids: [string, string, string, string]
  formation: Record<string, 'front_left' | 'front_right' | 'back_left' | 'back_right'>
  idempotency_key?: string
}

export interface RescueMissionStartResponse {
  battle_id: string
  seed: number
  player_team: {
    id: string
    name: string
    element: string
    class: string
    position: string
    stats: { hp: number; atk: number; def: number; spd: number }
    skills: {
      name: string
      type: string
      description: string
      multiplier: number
      cooldown: number
      target?: string
    }[]
  }[]
  enemies: {
    id: string
    name: string
    element: string
    hp: number
    atk: number
    def: number
    spd: number
    is_feral_boss?: boolean
    feral_rage?: { atk_increase_percent: number; interval_turns: number }
    corruption_pulse?: { def_reduction_percent: number }
  }[]
  stage_info: {
    stage_number: 1 | 2 | 3
    stage_name: string
    turn_limit: number
    is_boss_stage: boolean
  }
  stamina_spent: number
  stamina_remaining: number
  infection_status: {
    shards_collected: number
    shards_required: number
    rescue_mission_clears: number
  }
}

export interface RescueMissionCompleteRequest {
  battle_id: string
  result: 'victory' | 'defeat'
  turns_used: number
  allies_survived: number
  seed: number
}

export interface RescueMissionCompleteResponse {
  result: 'victory' | 'defeat'
  shards_earned: number
  total_shards: number
  shards_required: number
  can_cleanse: boolean
  rescue_mission_clears: number
  stage_rewards: {
    gold: number
  }
  /** Stars for this battle (0 for defeat) */
  stars: 0 | 1 | 2 | 3
}

// ---------------------------------------------------------------------------
// Infection — Cleanse
// ---------------------------------------------------------------------------

export interface CleanseRequest {
  infection_id: string
}

export interface CleanseResponse {
  character_id: string
  character_name: string
  is_first_rescue: boolean
  rewards: {
    affinity_xp: number
    brains: number
    stat_boost: { all_stats_percent: number; duration_days: number }
    rescue_voice_line_id: string
    portrait_frame_id?: string
  }
  rescue_count: number
}

// ---------------------------------------------------------------------------
// Infection — Timer Extension
// ---------------------------------------------------------------------------

export interface ExtendTimerRequest {
  infection_id: string
}

export interface ExtendTimerResponse {
  new_deadline_at: string
  soul_gems_spent: number
  premium_currency_remaining: number
}

// ---------------------------------------------------------------------------
// Infection — Purchase Shards
// ---------------------------------------------------------------------------

export interface PurchaseShardsRequest {
  infection_id: string
}

export interface PurchaseShardsResponse {
  shards_added: number
  total_shards: number
  shards_required: number
  can_cleanse: boolean
  soul_gems_spent: number
  premium_currency_remaining: number
  purchase_count: number
  max_purchases: number
}

// ---------------------------------------------------------------------------
// Infection — Purchase Ward
// ---------------------------------------------------------------------------

export interface PurchaseWardRequest {
  infection_id: string
}

export interface PurchaseWardResponse {
  soul_gems_spent: number
  premium_currency_remaining: number
  ward_active: boolean
}
```

Add to `ErrorCode` union in the same file:
```ts
| 'INFECTION_NOT_FOUND'
| 'INFECTION_NOT_ACTIVE'
| 'CHARACTER_FERAL'
| 'INSUFFICIENT_SHARDS'
| 'ALREADY_EXTENDED'
| 'PURCHASE_LIMIT_REACHED'
```

Add to `types.ts`:
```ts
export type RescueMissionStage = 1 | 2 | 3
```

**Verification:** `pnpm typecheck` passes. No new I/O -- pure type additions.

---

### Step 2: Add Engine Functions for Feral Boss and Rescue Enemies

**Files to modify:**
- `packages/engine/src/infection.ts` -- add `buildFeralBoss()` and `buildRescueMissionEnemies()`

**Details:**

These are pure functions that return enemy data for rescue missions. They do not access the DB.

```ts
import { computeCombatStats, type CombatStats } from './stat-calc'

/** Rescue mission stage names for display */
export const RESCUE_STAGE_NAMES: Record<1 | 2 | 3, string> = {
  1: 'Into the Fog',
  2: 'Breaking Through',
  3: 'The Anchor',
}

/** Stamina cost per full rescue run (3 stages). Individual stage = 3/3/2 split. */
export const RESCUE_STAMINA_COST = 8
export const RESCUE_STAGE_STAMINA: Record<1 | 2 | 3, number> = { 1: 3, 2: 3, 3: 2 }

/** Turn limit per rescue stage */
export const RESCUE_TURN_LIMIT = 20

export interface FeralBossData {
  id: string
  name: string
  element: string
  class: string
  hp: number
  atk: number
  def: number
  spd: number
  skills: { name: string; type: string; description: string; multiplier: number; cooldown: number }[]
  is_feral_boss: true
  feral_rage: { atk_increase_percent: number; interval_turns: number }
  corruption_pulse: { def_reduction_percent: number }
}

/**
 * Build the Feral version of the infected character for Stage 3 boss fight.
 *
 * The boss has:
 * - 1.5x all stats (after level scaling)
 * - All skills with halved cooldowns (min 1)
 * - Feral Rage: +10% ATK every 3 turns
 * - Corruption Pulse: -5% DEF per turn to player team
 */
export function buildFeralBoss(
  characterId: string,
  characterName: string,
  element: string,
  characterClass: string,
  baseStats: CombatStats,
  level: number,
  rank: number,
  skills: { name: string; type: string; description: string; multiplier: number; cooldown: number }[],
): FeralBossData {
  // Compute stats through the normal pipeline, then multiply by 1.5
  const computed = computeCombatStats(baseStats, level, rank)
  const FERAL_MULTIPLIER = 1.5

  return {
    id: `feral-boss-${characterId}`,
    name: `Feral ${characterName}`,
    element,
    class: characterClass,
    hp: Math.floor(computed.hp * FERAL_MULTIPLIER),
    atk: Math.floor(computed.atk * FERAL_MULTIPLIER),
    def: Math.floor(computed.def * FERAL_MULTIPLIER),
    spd: Math.floor(computed.spd * FERAL_MULTIPLIER),
    skills: skills.map((s) => ({
      ...s,
      cooldown: Math.max(1, Math.floor(s.cooldown / 2)),
    })),
    is_feral_boss: true,
    feral_rage: { atk_increase_percent: 10, interval_turns: 3 },
    corruption_pulse: { def_reduction_percent: 5 },
  }
}

export interface RescueEnemy {
  id: string
  name: string
  element: string
  hp: number
  atk: number
  def: number
  spd: number
}

/**
 * Build generic Feral zombie enemies for rescue mission stages 1 and 2.
 *
 * Enemies scale to the infected character's power level.
 * Stage 1: 3 generic Feral zombies
 * Stage 2: 4 nightmare enemies (slightly stronger)
 */
export function buildRescueMissionEnemies(
  stage: 1 | 2,
  characterBaseStats: CombatStats,
  characterLevel: number,
  characterElement: string,
  rng: () => number,
): RescueEnemy[] {
  const computed = computeCombatStats(characterBaseStats, characterLevel, 1)

  // Enemies are weaker than the character to make missions soloable
  const scaleFactor = stage === 1 ? 0.6 : 0.75
  const count = stage === 1 ? 3 : 4

  const FERAL_NAMES_S1 = ['Shambling Husk', 'Hollow Walker', 'Rotting Sentinel', 'Mindless Revenant']
  const FERAL_NAMES_S2 = ['Nightmare Echo', 'Corrupted Memory', 'Shade Fragment', 'Feral Remnant', 'Void Husk']
  const names = stage === 1 ? FERAL_NAMES_S1 : FERAL_NAMES_S2

  // Elements for variety -- mix in the character's element and counter-elements
  const allElements = ['decay', 'frost', 'flame', 'shadow', 'holy']

  return Array.from({ length: count }, (_, i) => {
    const elementIdx = Math.floor(rng() * allElements.length)
    const nameIdx = Math.floor(rng() * names.length)

    // Small stat variance (+/- 10%)
    const variance = 0.9 + rng() * 0.2

    return {
      id: `rescue-enemy-${stage}-${i}`,
      name: names[nameIdx],
      element: allElements[elementIdx],
      hp: Math.floor(computed.hp * scaleFactor * variance),
      atk: Math.floor(computed.atk * scaleFactor * variance),
      def: Math.floor(computed.def * scaleFactor * variance),
      spd: Math.floor(computed.spd * scaleFactor * variance),
    }
  })
}
```

**New exports to add to `packages/engine/src/index.ts`:** Already exports `* from './infection'`, so new exports are automatic.

**Tests to add to `packages/engine/src/__tests__/infection.test.ts`:**
- `buildFeralBoss()` returns 1.5x stats, halved cooldowns (min 1)
- `buildRescueMissionEnemies()` returns correct count per stage (3 for S1, 4 for S2)
- Enemy stats scale with character level

**Verification:** `pnpm test -- infection` passes. `pnpm typecheck` passes.

---

### Step 3: Add Zod Validation Schemas

**Files to modify:**
- `worker/src/lib/validation.ts` -- add 6 new Zod schemas

**Details:**

Add after the existing `ClaimMilestoneSchema` (around line 204):

```ts
// ---------------------------------------------------------------------------
// Zod schemas -- infection / rescue
// ---------------------------------------------------------------------------

export const RescueMissionStartSchema = z.object({
  infection_id: z.string().min(1, 'infection_id is required'),
  stage: z.union([z.literal(1), z.literal(2), z.literal(3)]),
  team_ids: z.array(z.string().min(1)).length(4, 'Team must have exactly 4 characters').refine(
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
  idempotency_key: z.string().optional(),
})

export const RescueMissionCompleteSchema = z.object({
  battle_id: z.string().min(1),
  result: z.enum(['victory', 'defeat']),
  turns_used: z.number().int().min(1).max(999),
  allies_survived: z.number().int().min(0).max(4),
  seed: z.number().int(),
})

export const CleanseSchema = z.object({
  infection_id: z.string().min(1, 'infection_id is required'),
})

export const ExtendTimerSchema = z.object({
  infection_id: z.string().min(1, 'infection_id is required'),
})

export const PurchaseShardsSchema = z.object({
  infection_id: z.string().min(1, 'infection_id is required'),
})

export const PurchaseWardSchema = z.object({
  infection_id: z.string().min(1, 'infection_id is required'),
})
```

Add `@flow infection-rescue` and `@flow infection-cleanse` to the file's JSDoc header.

**Verification:** `pnpm typecheck` passes.

---

### Step 4: Implement Rescue Mission Start Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /rescue-mission/start`

**Details:**

This endpoint follows the exact same pattern as `POST /api/campaign/start` (see `worker/src/routes/campaign.ts` lines 150-471). Add the new route to the existing `infectionRoutes` Hono app.

**Add these imports at the top of `infection.ts`:**
```ts
import {
  buildFeralBoss,
  buildRescueMissionEnemies,
  getShardsPerClear,
  RESCUE_STAGE_STAMINA,
  RESCUE_STAGE_NAMES,
  RESCUE_TURN_LIMIT,
} from '@zombie-gacha/engine'
import { computeCurrentStamina, STAMINA_CONFIG } from '../lib/stamina'
import { battleSessions } from '../db/schema'
import {
  RescueMissionStartSchema,
  RescueMissionCompleteSchema,
  CleanseSchema,
  ExtendTimerSchema,
  PurchaseShardsSchema,
  PurchaseWardSchema,
  formatZodError,
} from '../lib/validation'
```

**`POST /rescue-mission/start` logic:**

1. Validate input with `RescueMissionStartSchema`
2. Check idempotency key (early cache hit)
3. Load the infection record: `SELECT * FROM character_infections WHERE id = ? AND user_id = ?`
   - Validate `status === 'infected'` (not feral, not rescued)
   - Return `INFECTION_NOT_FOUND` if missing, `INFECTION_NOT_ACTIVE` if wrong status
4. Validate stage sequencing: if `stage > 1`, require `rescue_mission_clears` >= number of times all 3 stages have been cleared before. Since stages must be done 1, 2, 3 in order within each full clear, track per-session stage completion. **Simplification:** Allow any stage at any time (stages are independently replayable for shard farming). The design doc says "No daily attempt limit. You can grind rescue missions as much as your stamina allows."
5. Load the infected character's data from `characters` table for enemy generation
6. Verify user owns all 4 team characters (same logic as `campaign/start`)
7. Verify no team member is Feral: query `character_infections` for `status = 'feral'` for any `team_ids`
8. Verify the infected character is NOT in the team (you cannot use the infected character to rescue themselves)
9. Compute current stamina, check >= `RESCUE_STAGE_STAMINA[stage]`
10. Generate enemies:
    - Stage 1 or 2: call `buildRescueMissionEnemies(stage, baseStats, level, element, secureRandom)`
    - Stage 3: call `buildFeralBoss(characterId, name, element, class, baseStats, level, rank, skills)`
11. Build player team (same stat calculation as `campaign/start`)
12. Generate battle seed (`crypto.getRandomValues`)
13. Atomic transaction:
    a. Claim idempotency key (if provided)
    b. Deduct stamina
    c. Create `battle_sessions` row with `stage_id = 'rescue-{infection_id}-{stage}'`
14. Return `RescueMissionStartResponse`

**Security notes:**
- `secureRandom` for enemy generation RNG (not `Math.random`)
- Stamina deducted atomically in transaction
- Idempotency key claimed inside transaction
- All queries scoped to `userId`
- Feral characters blocked from team

**Verification:** Can start a rescue mission for an active infection. Stamina deducted. Battle session created.

---

### Step 5: Implement Rescue Mission Complete Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /rescue-mission/complete`

**Details:**

Follows the pattern of `POST /api/campaign/complete` but with infection-specific reward logic.

**`POST /rescue-mission/complete` logic:**

1. Validate input with `RescueMissionCompleteSchema`
2. Load battle session: `SELECT * FROM battle_sessions WHERE id = ? AND user_id = ?`
   - Validate `status === 'in_progress'`
   - Validate `seed` matches
3. Extract infection_id from `stage_id` (format: `rescue-{infection_id}-{stage}`)
4. Load the infection record to get current shard state
5. If `result === 'defeat'`:
   - Update battle session status to `'defeat'`
   - Return `{ result: 'defeat', shards_earned: 0, ... }`
6. If `result === 'victory'`:
   - Calculate star rating (reuse campaign's `calculateStarRating`)
   - Calculate `shards_earned = getShardsPerClear(character_rarity)` -- only awarded when all 3 stages in a full clear are completed, but for simplicity, award shards per stage proportionally: `Math.ceil(getShardsPerClear(rarity) / 3)` per stage, with Stage 3 getting the remainder
   - **Simplification:** Award `getShardsPerClear(rarity)` only on Stage 3 completion (the full clear). Stages 1-2 award small gold rewards only. This matches the design doc: "Completing all 3 stages drops Purification Shards."
   - Actually, re-reading the design doc: "Shards per Full Clear" means all 3 stages = 1 clear. Award shards on Stage 3 victory ONLY.
   - Atomic transaction:
     a. Update battle session status to `'completed'`
     b. If stage 3 victory: update `character_infections.shards_collected += getShardsPerClear(rarity)`, increment `rescue_mission_clears`
     c. Award gold reward (small flat amount: 100 gold per stage)
     d. Credit gold to user
7. Return `RescueMissionCompleteResponse` with updated shard totals and `can_cleanse` flag

**Shard award logic (server-authoritative):**
```ts
// Only Stage 3 victories award shards (one "full clear")
const shardsEarned = stage === 3 && result === 'victory'
  ? getShardsPerClear(characterRarity)
  : 0
```

**Security notes:**
- Battle session seed validated server-side
- Shards only awarded on Stage 3 victory (server controls this, not client)
- All updates in atomic transaction
- No stamina refund on defeat (per design spec)

---

### Step 6: Implement Cleanse Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /cleanse`

**Details:**

**`POST /cleanse` logic:**

1. Validate input with `CleanseSchema`
2. Load infection: `SELECT * FROM character_infections WHERE id = ? AND user_id = ? AND status = 'infected'`
   - Return `INFECTION_NOT_FOUND` if missing
   - Return `INFECTION_NOT_ACTIVE` if status is not `'infected'`
3. Validate `shards_collected >= shards_required` -- return `INSUFFICIENT_SHARDS` if not
4. Load the character record for the response (name, rarity)
5. Check `is_first_rescue` flag on the infection record
6. Call `getCleanseRewards(rarity, characterId, isFirstRescue)` from engine
7. Atomic transaction:
   a. Update `character_infections`: `status = 'rescued'`, `rescued_at = NOW()`
   b. Upsert `character_rescue_history`: increment `times_rescued`, set `last_rescued_at = NOW()`
   c. Award affinity XP: currently no affinity table exists, so log the intent as a transaction record (type = `'battle_reward'` with reference `rescue-affinity-{infection_id}`). This can be wired to a real affinity system later.
   d. If `is_first_rescue`: credit 50 Brains (`users.free_currency += 50`) + insert transaction record
   e. Credit gold from leftover shard conversion (deferred -- zeroed out for now per design doc: "Leftover shards after cleansing convert to a universal crafting material (deferred until crafting exists)")
8. Load rescue count from `character_rescue_history`
9. Return `CleanseResponse` with rewards, `is_first_rescue`, and `rescue_count`

**Security notes:**
- Shard check server-side (client cannot fake shard count)
- All mutations in atomic transaction
- First-rescue bonus only triggers if `is_first_rescue` is true (set at infection creation time by checking rescue history)

---

### Step 7: Implement Timer Extension Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /extend-timer`

**Details:**

**`POST /extend-timer` logic:**

1. Validate input with `ExtendTimerSchema`
2. Load infection: verify exists, belongs to user, `status = 'infected'`
3. Check `timer_extended` flag -- if `true`, return `ALREADY_EXTENDED`
4. Check user has >= `TIMER_EXTENSION_COST` (100) `premium_currency`
   - Return `INSUFFICIENT_CURRENCY` if not
5. Atomic transaction:
   a. Deduct `premium_currency` by `TIMER_EXTENSION_COST` (CHECK constraint prevents negative)
   b. Update `character_infections.deadline_at += 24 hours`, set `timer_extended = true`
   c. Insert transaction record (type = use `'purchase'`, reference = `timer-extend-{infection_id}`)
6. Return `ExtendTimerResponse` with new deadline and remaining premium currency

**Security notes:**
- `timer_extended` boolean prevents double-extension (enforced server-side)
- Premium currency deducted atomically with timer update
- CHECK constraint on `users.premium_currency >= 0` prevents going negative

---

### Step 8: Implement Shard Purchase Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /purchase-shards`

**Details:**

**`POST /purchase-shards` logic:**

1. Validate input with `PurchaseShardsSchema`
2. Load infection: verify exists, belongs to user, `status = 'infected'`
3. Check `shard_purchases` column -- if >= `MAX_SHARD_PURCHASES` (2), return `PURCHASE_LIMIT_REACHED`
4. Validate `canPurchaseShardPack(infection.shard_purchases)` from engine
5. Check user has >= `SHARD_PACK_COST` (200) `premium_currency`
6. Atomic transaction:
   a. Deduct `premium_currency` by `SHARD_PACK_COST`
   b. Update `character_infections.shards_collected += SHARDS_PER_PURCHASE` (50)
   c. Increment `character_infections.shard_purchases`
   d. Insert transaction record
7. Return `PurchaseShardsResponse` with updated totals

---

### Step 9: Implement Ward Purchase Endpoint

**Files to modify:**
- `worker/src/routes/infection.ts` -- add `POST /purchase-ward`

**Details:**

**Design note:** The ward system needs a way to track ward usage. Since there is no `tide_wards` table in the schema, use a simpler approach: add a `ward_purchased` boolean column to `character_infections`. When a ward is active, the next `triggerFeralTide()` call checks for existing ward records and skips that character.

**Alternative (simpler, no migration needed):** Store the ward as a flag on the infection event or on the user. For now, store a `wards_purchased` count on the infection event.

**Simplest approach (recommended):** Since wards protect a character from the NEXT Feral Tide, and the ward cap is 1 per event, track this by adding a row to `character_rescue_history` with a special marker. BUT this overloads the table.

**Recommended approach:** Skip the ward endpoint for now. It requires schema changes (a `tide_wards` table or column) and changes to `triggerFeralTide()`. Mark it as a follow-up. The other 5 endpoints complete the core rescue-cleanse loop. Wards are a convenience monetization item, not required for the core loop.

**If implementing anyway:** Add a `ward_character_id` column to `character_infections` or create a simple `infection_wards` table:

```sql
-- Would need migration 004_infection_wards.up.sql
CREATE TABLE infection_wards (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  character_id TEXT NOT NULL,
  event_id TEXT REFERENCES infection_events(id),
  purchased_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  used BOOLEAN NOT NULL DEFAULT false
);
CREATE INDEX idx_infection_wards_user ON infection_wards(user_id, used);
```

**Decision needed from human:** Implement ward purchase now (requires new table + migration) or defer to a follow-up plan?

For this plan, we will implement the ward endpoint WITH a migration. This keeps all monetization endpoints together.

**`POST /purchase-ward` logic:**

1. Validate input with `PurchaseWardSchema`
2. Load infection: verify exists, belongs to user, `status = 'infected'`
3. Count existing wards for this infection event: `SELECT COUNT(*) FROM infection_wards WHERE event_id = ? AND user_id = ?`
4. If count >= `MAX_WARDS_PER_EVENT` (1), return `PURCHASE_LIMIT_REACHED`
5. Check user has >= `WARD_COST` (500) `premium_currency`
6. Atomic transaction:
   a. Deduct `premium_currency` by `WARD_COST`
   b. Insert `infection_wards` row
   c. Insert transaction record
7. Modify `triggerFeralTide()` to check for active wards and exclude warded characters
8. Return `PurchaseWardResponse`

---

### Step 10: Database Migration for Wards Table

**Files to create:**
- `worker/src/db/migrations/004_infection_wards.up.sql`
- `worker/src/db/migrations/004_infection_wards.down.sql`

**Check next migration number first:** Existing migrations are `001_initial_schema.sql`, `002_campaign_battle_system.up.sql`, `003_...`. Verify with `ls worker/src/db/migrations/`.

**Up migration:**
```sql
CREATE TABLE infection_wards (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  character_id TEXT NOT NULL,
  event_id TEXT NOT NULL REFERENCES infection_events(id),
  purchased_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  used BOOLEAN NOT NULL DEFAULT false
);
CREATE INDEX idx_infection_wards_user ON infection_wards(user_id, used);
CREATE INDEX idx_infection_wards_event ON infection_wards(event_id);
```

**Down migration:**
```sql
DROP INDEX IF EXISTS idx_infection_wards_event;
DROP INDEX IF EXISTS idx_infection_wards_user;
DROP TABLE IF EXISTS infection_wards;
```

**Update Drizzle schema (`worker/src/db/schema.ts`):**
```ts
export const infectionWards = pgTable('infection_wards', {
  id: text('id').primaryKey(),
  user_id: text('user_id').notNull().references(() => users.id),
  character_id: text('character_id').notNull(),
  event_id: text('event_id').notNull().references(() => infectionEvents.id),
  purchased_at: timestamp('purchased_at', { withTimezone: true }).defaultNow().notNull(),
  used: boolean('used').default(false).notNull(),
}, (t) => [
  index('idx_infection_wards_user').on(t.user_id, t.used),
  index('idx_infection_wards_event').on(t.event_id),
])
```

---

### Step 11: Update triggerFeralTide to Respect Wards

**Files to modify:**
- `worker/src/routes/infection.ts` -- modify `triggerFeralTide()` function

**Details:**

In the existing `triggerFeralTide()` function (lines 268-393), add after loading rescue history (step 2):

```ts
// 2b. Load active wards -- warded characters are excluded from infection
const activeWards = await db
  .select({ character_id: infectionWards.character_id })
  .from(infectionWards)
  .where(and(
    eq(infectionWards.user_id, userId),
    eq(infectionWards.used, false),
  ))
const wardedIds = new Set(activeWards.map((w) => w.character_id))
```

Then in the weight calculation, set weight to 0 for warded characters:

```ts
const rosterEntries = roster
  .filter((r) => !wardedIds.has(r.character_id))  // exclude warded
  .map((r) => ({ ... }))
```

After creating infections, mark used wards:

```ts
// Mark wards as used
if (wardedIds.size > 0) {
  await tx.update(infectionWards)
    .set({ used: true })
    .where(and(
      eq(infectionWards.user_id, userId),
      eq(infectionWards.used, false),
    ))
}
```

---

### Step 12: Mobile -- Add Navigation Types for Rescue Flow

**Files to modify:**
- `apps/mobile/src/navigation/types.ts` -- add rescue/cleanse/shop routes

**Details:**

The rescue flow should be accessible from the Home stack (since InfectionStatus is already there). Add new screens to `HomeStackParamList`:

```ts
export type HomeStackParamList = {
  HomeMain: undefined
  InfectionStatus: undefined
  Tutorial: undefined
  // New infection flow screens
  RescueMission: { infectionId: string; stage: 1 | 2 | 3 }
  RescueBattle: { infectionId: string; stage: 1 | 2 | 3 }
  CleanseScreen: { infectionId: string }
  InfectionShop: { infectionId: string }
}
```

---

### Step 13: Mobile -- Add React Query Hooks for New Endpoints

**Files to modify:**
- `apps/mobile/src/api/useInfection.ts` -- add 6 new hooks

**Details:**

Add to the existing `infectionKeys` factory:

```ts
export const infectionKeys = {
  all: ['infection'] as const,
  status: () => [...infectionKeys.all, 'status'] as const,
  rescueMission: (infectionId: string) => [...infectionKeys.all, 'rescue', infectionId] as const,
}
```

Add hooks (following the `useCampaignStart` mutation pattern):

```ts
import type {
  RescueMissionStartRequest,
  RescueMissionStartResponse,
  RescueMissionCompleteRequest,
  RescueMissionCompleteResponse,
  CleanseRequest,
  CleanseResponse,
  ExtendTimerRequest,
  ExtendTimerResponse,
  PurchaseShardsRequest,
  PurchaseShardsResponse,
  PurchaseWardRequest,
  PurchaseWardResponse,
} from '@zombie-gacha/engine'

/** Start a rescue mission stage */
export function useRescueMissionStart() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: RescueMissionStartRequest) =>
      apiClient<RescueMissionStartResponse>('/api/infection/rescue-mission/start', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}

/** Complete a rescue mission stage */
export function useRescueMissionComplete() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: RescueMissionCompleteRequest) =>
      apiClient<RescueMissionCompleteResponse>('/api/infection/rescue-mission/complete', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}

/** Cleanse an infected character */
export function useCleanse() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: CleanseRequest) =>
      apiClient<CleanseResponse>('/api/infection/cleanse', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}

/** Extend infection timer (+24h) */
export function useExtendTimer() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: ExtendTimerRequest) =>
      apiClient<ExtendTimerResponse>('/api/infection/extend-timer', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}

/** Purchase shard pack */
export function usePurchaseShards() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: PurchaseShardsRequest) =>
      apiClient<PurchaseShardsResponse>('/api/infection/purchase-shards', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}

/** Purchase Tide Ward */
export function usePurchaseWard() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: PurchaseWardRequest) =>
      apiClient<PurchaseWardResponse>('/api/infection/purchase-ward', {
        method: 'POST',
        body: data,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: infectionKeys.status() })
    },
  })
}
```

---

### Step 14: Mobile -- Wire InfectionCard onPress to Rescue Flow

**Files to modify:**
- `apps/mobile/src/screens/infection/InfectionStatusScreen.tsx` -- wire onPress handlers

**Details:**

Currently `InfectionCard` has an `onPress` prop that is not wired. Update the InfectionStatusScreen to navigate to the rescue flow on tap:

```tsx
<InfectionCard
  {...props}
  onPress={() => {
    if (infection.status === 'infected') {
      // Navigate to rescue mission selection
      navigation.navigate('RescueMission', { infectionId: infection.id })
    }
    // Feral characters: no action (or show a "recovering" toast)
  }}
/>
```

For infected characters, add a "Rescue" button visible on the card or as a call-to-action. For characters where `shards_collected >= shards_required`, show a "Cleanse" button instead that navigates to `CleanseScreen`.

---

### Step 15: Mobile -- Create RescueMissionScreen

**Files to create:**
- `apps/mobile/src/screens/infection/RescueMissionScreen.tsx`

**Details:**

This screen shows the 3-stage rescue mission for an infected character. It is a stage selection screen (similar to `StageGridScreen` but simplified for 3 stages).

**Layout:**
1. Character portrait with infection overlay at the top
2. Character name, rarity, shard progress bar
3. Three stage cards in a vertical list:
   - Stage 1: "Into the Fog" -- icon: fog/mist
   - Stage 2: "Breaking Through" -- icon: broken chains
   - Stage 3: "The Anchor" -- icon: skull with glow (boss fight)
4. Each stage card shows: name, stamina cost, enemy count, "Boss Fight" badge for S3
5. Tapping a stage navigates to team formation (reuse `TeamFormationScreen` pattern) then starts the rescue battle
6. Bottom section: "Quick Shop" button linking to `InfectionShop`
7. If `can_cleanse` (shards >= required), show prominent "Anchor Their Soul" button that navigates to `CleanseScreen`

**Pattern:** Follow `StageDetailScreen.tsx` for layout and `useCampaignStart` for the start-battle flow.

**Integration with existing battle system:**
- After team formation, call `useRescueMissionStart()` mutation
- On success, navigate to `RescueBattle` screen (reuse `BattleScreen` with rescue-specific context)
- On battle completion, call `useRescueMissionComplete()` mutation
- Show shard results on completion

---

### Step 16: Mobile -- Create CleanseScreen

**Files to create:**
- `apps/mobile/src/screens/infection/CleanseScreen.tsx`

**Details:**

This is the cleansing ceremony + reward celebration screen.

**Layout:**
1. Full-screen dark background with subtle corruption particles
2. Character portrait in center (large, with corruption overlay fading out during ceremony)
3. "Anchor Their Soul" button (large, glowing accent color)
4. On tap: call `useCleanse()` mutation
5. On success: celebration animation
   - Corruption overlay fades out
   - Light burst effect
   - Character portrait returns to normal
   - Reward cards appear one by one:
     - "+50 Affinity XP"
     - "+50 Brains" (if first rescue)
     - "Rescue Voice Line Unlocked" (with play button)
     - "Reclaimed Portrait Frame" (if first rescue)
   - "Rescued X times" badge counter
6. "Return" button navigates back to InfectionStatus

**For MVP:** Skip complex animations. Show a success screen with reward list. Polish later.

---

### Step 17: Mobile -- Create InfectionShopScreen

**Files to create:**
- `apps/mobile/src/screens/infection/InfectionShopScreen.tsx`

**Details:**

Three purchasable items displayed as cards:

1. **Purification Pack** -- 50 shards for 200 Soul Gems
   - Shows purchase count: "X/2 purchased"
   - Disabled if at limit or insufficient Soul Gems
   - Calls `usePurchaseShards()`

2. **Timer Extension** -- +24 hours for 100 Soul Gems
   - Shows "Already used" if `timer_extended` is true
   - Disabled if already used or insufficient Soul Gems
   - Calls `useExtendTimer()`

3. **Tide Ward** -- Immunity for 500 Soul Gems
   - Shows "X/1 active"
   - Disabled if at limit or insufficient Soul Gems
   - Calls `usePurchaseWard()`

**Layout:** Follow `ShopScreen.tsx` card pattern. Dark themed with Soul Gem currency display at top.

---

### Step 18: Mobile -- Register New Screens in Navigation

**Files to modify:**
- `apps/mobile/src/navigation/MainTabs.tsx` -- add new screens to HomeStack

**Details:**

Import the new screens and add to `HomeNavigator()`:

```tsx
import { RescueMissionScreen } from '../screens/infection/RescueMissionScreen'
import { CleanseScreen } from '../screens/infection/CleanseScreen'
import { InfectionShopScreen } from '../screens/infection/InfectionShopScreen'

function HomeNavigator() {
  return (
    <HomeStack.Navigator screenOptions={{ headerShown: false, freezeOnBlur: true }}>
      <HomeStack.Screen name="HomeMain" component={HomeScreen} />
      <HomeStack.Screen name="InfectionStatus" component={InfectionStatusScreen} />
      <HomeStack.Screen name="Tutorial" component={TutorialScreen} />
      <HomeStack.Screen name="RescueMission" component={RescueMissionScreen} />
      <HomeStack.Screen name="RescueBattle" component={BattleScreen} />
      <HomeStack.Screen name="CleanseScreen" component={CleanseScreen} />
      <HomeStack.Screen name="InfectionShop" component={InfectionShopScreen} />
    </HomeStack.Navigator>
  )
}
```

For `RescueBattle`, reuse the existing `BattleScreen` component from `screens/campaign/`. It already accepts battle data from the store. The rescue mission start endpoint populates the battle store with the same data shape.

---

## Database Changes

### New Table: `infection_wards`

```sql
CREATE TABLE infection_wards (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  character_id TEXT NOT NULL,
  event_id TEXT NOT NULL REFERENCES infection_events(id),
  purchased_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  used BOOLEAN NOT NULL DEFAULT false
);
CREATE INDEX idx_infection_wards_user ON infection_wards(user_id, used);
CREATE INDEX idx_infection_wards_event ON infection_wards(event_id);
```

### Existing Tables Used (no changes)

- `character_infections` -- already has `timer_extended`, `shard_purchases`, `shards_collected`, `rescue_mission_clears` columns
- `character_rescue_history` -- already has `times_rescued`, `last_rescued_at`
- `battle_sessions` -- reused for rescue mission battles (stage_id = `'rescue-{infection_id}-{stage}'`)
- `users` -- `premium_currency` deducted for purchases
- `transactions` -- audit trail for purchases

---

## API Changes Summary

| Endpoint | Method | Auth | New? |
|----------|--------|------|------|
| `/api/infection/status` | GET | Yes | Existing |
| `/api/infection/trigger` | POST | Yes | Existing |
| `/api/infection/rescue-mission/start` | POST | Yes | NEW |
| `/api/infection/rescue-mission/complete` | POST | Yes | NEW |
| `/api/infection/cleanse` | POST | Yes | NEW |
| `/api/infection/extend-timer` | POST | Yes | NEW |
| `/api/infection/purchase-shards` | POST | Yes | NEW |
| `/api/infection/purchase-ward` | POST | Yes | NEW |

---

## Engine Package Changes

### New Exports from `packages/engine/src/infection.ts`

```ts
// Constants
export const RESCUE_STAGE_NAMES: Record<1 | 2 | 3, string>
export const RESCUE_STAMINA_COST: number        // 8
export const RESCUE_STAGE_STAMINA: Record<1 | 2 | 3, number>  // 3, 3, 2
export const RESCUE_TURN_LIMIT: number           // 20

// Types
export interface FeralBossData { ... }
export interface RescueEnemy { ... }

// Functions
export function buildFeralBoss(
  characterId: string, characterName: string, element: string,
  characterClass: string, baseStats: CombatStats, level: number,
  rank: number, skills: SkillData[]
): FeralBossData

export function buildRescueMissionEnemies(
  stage: 1 | 2, characterBaseStats: CombatStats,
  characterLevel: number, characterElement: string,
  rng: () => number
): RescueEnemy[]
```

All existing exports (`calculateInfectionWeights`, `getShardsRequired`, `getShardsPerClear`, `canPurchaseShardPack`, `canPurchaseWard`, `canExtendTimer`, `getCleanseRewards`, `evaluateInfectionTimers`, etc.) are already in the engine and will be used by the new route handlers.

---

## Security Considerations

| Rule | How This Plan Addresses It |
|------|---------------------------|
| Zod validation on every endpoint | Steps 3 -- all 6 endpoints get Zod schemas |
| `secureRandom` for game logic | Step 4 -- enemy generation uses `secureRandom`, not `Math.random` |
| Atomic transactions for currency ops | Steps 6-9 -- all currency deductions in `db.transaction()` |
| Idempotency keys inside transaction | Step 4 -- rescue mission start claims key inside transaction |
| No raw DB errors to client | All catch blocks log internally, return generic codes |
| authGuard on all routes | Already applied via `infectionRoutes.use('*', authGuard)` |
| All queries scoped to userId | Every query filters by `userId` from JWT |
| CHECK constraints prevent negative currency | Existing CHECK on `users.premium_currency >= 0` and `users.free_currency >= 0` |
| Shard/purchase caps enforced server-side | Engine validation functions (`canPurchaseShardPack`, `canExtendTimer`, `canPurchaseWard`) called before transactions |

---

## Testing Strategy

### Engine Tests (add to `packages/engine/src/__tests__/infection.test.ts`)

- `buildFeralBoss()` returns stats at 1.5x computed values
- `buildFeralBoss()` halves skill cooldowns (min 1)
- `buildRescueMissionEnemies()` returns 3 enemies for stage 1, 4 for stage 2
- Enemy stats scale proportionally to character level
- `RESCUE_STAGE_STAMINA` values sum to `RESCUE_STAMINA_COST`

### API Tests (manual via curl or Playwright E2E)

1. **Full rescue loop:** trigger tide -> start rescue S1 -> complete S1 -> start S2 -> complete S2 -> start S3 -> complete S3 -> verify shards -> cleanse -> verify rewards
2. **Defeat handling:** Start + defeat -> no shards awarded, can retry
3. **Feral block:** Try to add a feral character to team -> rejected
4. **Infected self-block:** Try to add the infected character to the rescue team -> rejected
5. **Timer extension:** Extend -> verify deadline moved 24h -> try again -> ALREADY_EXTENDED
6. **Shard purchase cap:** Buy 2 packs -> try 3rd -> PURCHASE_LIMIT_REACHED
7. **Ward purchase cap:** Buy 1 ward -> try 2nd -> PURCHASE_LIMIT_REACHED
8. **Cleanse without shards:** Try to cleanse with insufficient shards -> INSUFFICIENT_SHARDS
9. **Cleanse on feral character:** Try to cleanse status=feral -> INFECTION_NOT_ACTIVE
10. **First rescue bonus:** First cleanse gives 50 Brains + portrait frame; second gives 0 Brains, no frame
11. **Stamina check:** Try rescue with insufficient stamina -> INSUFFICIENT_STAMINA
12. **Ward prevents infection:** Purchase ward -> trigger tide -> warded character is not infected

---

## Integration Points

### Battle System Integration
- Rescue missions reuse `battle_sessions` table and the `BattleScreen` component
- The `stage_id` format `rescue-{infectionId}-{stage}` distinguishes rescue battles from campaign battles
- Player team stat calculation follows the same pipeline as campaign (`computeCombatStats`)

### Mobile Campaign Integration
- `BattleScreen` is reused for rescue battles (accessed via `RescueBattle` route in HomeStack)
- Battle store (`stores/battle.ts`) is populated the same way as campaign battles

### Inventory Integration (future)
- When this plan is complete, `GET /api/inventory` should include `infection_status` per character
- This is out of scope for this plan but flagged for a follow-up

### Shop Integration (future)
- The infection shop is a standalone screen, not integrated into the main shop
- Future work: add an "Infection" tab to the main shop screen

---

## Risks & Open Questions

| # | Item | Status |
|---|------|--------|
| 1 | **Ward purchase requires a new migration.** If we want to avoid a migration, we can defer the ward endpoint and implement only the other 5. | Decision needed -- plan includes it (Step 10) |
| 2 | **Affinity system does not exist yet.** Cleanse rewards include "+50 affinity XP" but there is no affinity table. Plan logs the intent as a transaction record; actual XP is wired later. | Accepted -- graceful degradation |
| 3 | **Equipment system does not exist yet.** `buildFeralBoss()` does not include equipment bonuses. The boss stats are based on `computeCombatStats(base, level, rank)` without equipment. This is fine for now. | Accepted |
| 4 | **Voice line unlocks have no storage.** The design calls for unlocking a rescue voice line on cleanse. Without a `user_unlocks` table, we return the voice line ID in the response but do not persist the unlock. | Deferred -- needs `user_unlocks` table or similar |
| 5 | **Portrait frame unlocks have no storage.** Same as #4. | Deferred |
| 6 | **Rescue battles reuse BattleScreen which expects campaign-shaped data.** The response shapes are compatible, but the battle store may need a `battleType: 'campaign' | 'rescue'` field to show rescue-specific UI (e.g., "Rescue Complete" instead of "Stage Complete"). | Minor -- can be added to battle store |
| 7 | **transaction_type_enum needs 'infection_purchase'.** Current values: `'pull', 'purchase', 'daily_login', 'refund', 'battle_reward', 'idle_claim', 'stamina_spend', 'tutorial_reward'`. Infection purchases can use `'purchase'` type for now. Adding a new enum value requires `ALTER TYPE ... ADD VALUE` migration. | Use existing `'purchase'` type |

---

## Implementation Order

Steps are designed so each is independently verifiable:

| Step | What | Verification |
|------|------|-------------|
| 1 | API types | `pnpm typecheck` |
| 2 | Engine functions | `pnpm test -- infection` |
| 3 | Zod schemas | `pnpm typecheck` |
| 4 | Rescue mission start | curl test: start battle, get enemies |
| 5 | Rescue mission complete | curl test: complete battle, get shards |
| 6 | Cleanse | curl test: cleanse, get rewards |
| 7 | Timer extension | curl test: extend timer |
| 8 | Shard purchase | curl test: buy shards |
| 9 | Ward purchase | curl test: buy ward (after migration) |
| 10 | Ward migration | `pnpm migrate` + `pnpm migrate:status` |
| 11 | Update triggerFeralTide | curl test: ward prevents infection |
| 12-18 | Mobile rescue/cleanse/shop screens | `npx expo start` visual verification |
| 19 | InfectionOverlay shared component | Component renders green tint + badge |
| 20 | Add overlay to CharacterCard (inventory) | Inventory grid shows green tint on infected |
| 21 | Add overlay to CharacterDetailScreen | Detail page shows green tint + banner + Rescue CTA |
| 22 | Add overlay to TeamSlot + roster | Team formation shows infected/feral indicators |

**Recommended grouping for implementation:**
- **Batch 1 (core loop):** Steps 1-6 (types + engine + validation + rescue start/complete + cleanse)
- **Batch 2 (monetization):** Steps 7-11 (timer extension + shard purchase + ward)
- **Batch 3 (mobile UI):** Steps 12-18 (navigation + hooks + screens)
- **Batch 4 (infection indicators):** Steps 19-22 (green tint + badge on all character displays)

---

### Step 19: Create Shared InfectionOverlay Component

**Files to create:**
- `apps/mobile/src/components/ui/InfectionOverlay.tsx`

**Details:**

A reusable overlay that wraps any character portrait/card and adds infection visuals when the character is infected. Consumers just wrap their portrait content with `<InfectionOverlay characterId={id}>`.

```tsx
import { useInfectionStore } from '../../stores/infection'

interface InfectionOverlayProps {
  characterId: string
  children: React.ReactNode
  /** Size variant affects badge sizing */
  size?: 'sm' | 'md' | 'lg'
}

export function InfectionOverlay({ characterId, children, size = 'md' }: InfectionOverlayProps) {
  const infections = useInfectionStore((s) => s.infections)
  const infection = infections.find(
    (inf) => inf.character_id === characterId && (inf.status === 'infected' || inf.status === 'feral')
  )

  if (!infection) return <>{children}</>

  const isFeral = infection.status === 'feral'
  // Green tint for infected, purple tint for feral
  const tintColor = isFeral ? 'rgba(128, 0, 255, 0.25)' : 'rgba(0, 200, 50, 0.25)'
  const badgeColor = isFeral ? '#8B00FF' : '#00C832'
  const badgeText = isFeral ? 'FERAL!' : 'INFECTED!!!'

  const badgeSizes = {
    sm: { fontSize: 7, paddingH: 3, paddingV: 1 },
    md: { fontSize: 9, paddingH: 5, paddingV: 2 },
    lg: { fontSize: 12, paddingH: 8, paddingV: 3 },
  }
  const bs = badgeSizes[size]

  return (
    <View style={{ position: 'relative' }}>
      {children}
      {/* Green/purple tint overlay */}
      <View
        style={{
          ...StyleSheet.absoluteFillObject,
          backgroundColor: tintColor,
          borderRadius: /* inherit from parent or pass as prop */,
          pointerEvents: 'none',
        }}
      />
      {/* INFECTED!!! badge */}
      <View
        style={{
          position: 'absolute',
          top: size === 'sm' ? 2 : 4,
          right: size === 'sm' ? 2 : 4,
          backgroundColor: badgeColor,
          paddingHorizontal: bs.paddingH,
          paddingVertical: bs.paddingV,
          borderRadius: 3,
          // Subtle pulsing glow via shadow
          shadowColor: badgeColor,
          shadowOffset: { width: 0, height: 0 },
          shadowOpacity: 0.8,
          shadowRadius: 4,
          elevation: 4,
        }}
      >
        <Text
          style={{
            color: '#FFFFFF',
            fontSize: bs.fontSize,
            fontWeight: '900',
            letterSpacing: 0.5,
          }}
        >
          {badgeText}
        </Text>
      </View>
    </View>
  )
}
```

**Key design decisions:**
- Green tint (`rgba(0, 200, 50, 0.25)`) for infected, purple tint for feral
- Badge text: "INFECTED!!!" (green) or "FERAL!" (purple)
- Three size variants: `sm` (TeamSlot 50x50), `md` (CharacterCard grid), `lg` (CharacterDetailScreen hero)
- Reads from `useInfectionStore` so no prop drilling needed -- just pass `characterId`
- `pointerEvents: 'none'` on overlay so taps pass through to the underlying card
- Badge has a matching-color glow via shadow for emphasis

---

### Step 20: Add InfectionOverlay to CharacterCard (Inventory Grid)

**Files to modify:**
- `apps/mobile/src/components/inventory/CharacterCard.tsx`

**Details:**

Wrap the portrait area of `CharacterCard` with `InfectionOverlay`. This is the highest-impact change since the inventory grid is where players browse their full collection.

```tsx
import { InfectionOverlay } from '../ui/InfectionOverlay'

// Inside the render, wrap the portrait container:
<InfectionOverlay characterId={character.id} size="md">
  <View style={styles.portraitContainer}>
    {/* existing SafeImage + video overlay + shimmer */}
  </View>
</InfectionOverlay>
```

The green tint sits on top of the character art, and the "INFECTED!!!" badge appears at the top-right corner of the card. The existing favorite heart icon is also top-right, so position the infection badge top-left instead if there's a collision. Check the existing layout and adjust.

**Verification:** Open inventory grid. Infected characters show green tint + "INFECTED!!!" badge. Non-infected characters are unchanged.

---

### Step 21: Add InfectionOverlay to CharacterDetailScreen (Full Profile)

**Files to modify:**
- `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx`

**Details:**

Wrap the hero art section with `InfectionOverlay` using `size="lg"`. Additionally, add a warning banner below the character name when infected:

```tsx
<InfectionOverlay characterId={character.id} size="lg">
  <View style={styles.heroSection}>
    {/* existing full-bleed hero art + video overlay + Ken Burns */}
  </View>
</InfectionOverlay>

{/* Below name area, if infected: */}
{isInfected && (
  <View style={styles.infectionBanner}>
    <Icon name="biohazard" color="#00C832" size={16} />
    <Text style={{ color: '#00C832', fontWeight: '700', marginLeft: 6 }}>
      INFECTED -- Rescue before time runs out!
    </Text>
  </View>
)}
```

The `isInfected` boolean comes from checking `useInfectionStore`:
```tsx
const infections = useInfectionStore((s) => s.infections)
const isInfected = infections.some(
  (inf) => inf.character_id === character.id && inf.status === 'infected'
)
const isFeral = infections.some(
  (inf) => inf.character_id === character.id && inf.status === 'feral'
)
```

If feral, show a purple banner: "FERAL -- Locked out for 7 days"

Add a "Rescue" button that navigates to `RescueMission` screen (only if infected, not feral).

**Verification:** Open an infected character's detail page. Green tint on hero art + "INFECTED" banner + "Rescue" CTA button.

---

### Step 22: Add InfectionOverlay to TeamSlot (Team Formation)

**Files to modify:**
- `apps/mobile/src/components/campaign/TeamSlot.tsx`
- `apps/mobile/src/screens/campaign/TeamFormationScreen.tsx` (roster items)

**Details:**

**TeamSlot (4 team slots at top):**
Wrap the portrait circle with `InfectionOverlay` using `size="sm"`:

```tsx
<InfectionOverlay characterId={character.id} size="sm">
  <View style={styles.portraitCircle}>
    {/* existing 50x50 portrait */}
  </View>
</InfectionOverlay>
```

The badge will be small (7px font) but still visible as a warning that this team member is debuffed.

**TeamFormationScreen roster items (character picker grid):**
Add a small green "INFECTED" text label next to the character name in the roster item row. Since roster items are text-based (no portraits), this is just a colored text badge:

```tsx
{isInfected && (
  <Text style={{ color: '#00C832', fontSize: 9, fontWeight: '900' }}>INFECTED</Text>
)}
```

Also consider: when selecting a character for a rescue mission team, feral characters should be grayed out and unselectable (this is enforced server-side in Step 4, but should also be reflected in the UI).

**Verification:** Open team formation. Infected characters in the team slots show green tint + tiny badge. Infected characters in the roster show "INFECTED" label. Feral characters are grayed out.

---

## File Manifest

### Files to Create

| File | Step | Purpose |
|------|------|---------|
| `worker/src/db/migrations/NNN_infection_wards.up.sql` | 10 | Ward table migration |
| `worker/src/db/migrations/NNN_infection_wards.down.sql` | 10 | Ward table rollback |
| `apps/mobile/src/screens/infection/RescueMissionScreen.tsx` | 15 | Stage selection for rescue |
| `apps/mobile/src/screens/infection/CleanseScreen.tsx` | 16 | Cleansing ceremony + rewards |
| `apps/mobile/src/screens/infection/InfectionShopScreen.tsx` | 17 | Monetization touchpoints |
| `apps/mobile/src/components/ui/InfectionOverlay.tsx` | 19 | Shared green tint + badge overlay |

### Files to Modify

| File | Step | Change |
|------|------|--------|
| `packages/engine/src/api-types.ts` | 1 | Add 6 request/response type pairs + new error codes |
| `packages/engine/src/types.ts` | 1 | Add `RescueMissionStage` type |
| `packages/engine/src/infection.ts` | 2 | Add `buildFeralBoss()`, `buildRescueMissionEnemies()`, rescue constants |
| `packages/engine/src/__tests__/infection.test.ts` | 2 | Add tests for new functions |
| `worker/src/lib/validation.ts` | 3 | Add 6 Zod schemas |
| `worker/src/routes/infection.ts` | 4-9, 11 | Add 6 endpoints + update triggerFeralTide |
| `worker/src/db/schema.ts` | 10 | Add `infectionWards` table definition |
| `apps/mobile/src/navigation/types.ts` | 12 | Add rescue/cleanse/shop routes to HomeStackParamList |
| `apps/mobile/src/api/useInfection.ts` | 13 | Add 6 new React Query hooks |
| `apps/mobile/src/screens/infection/InfectionStatusScreen.tsx` | 14 | Wire onPress to rescue flow |
| `apps/mobile/src/navigation/MainTabs.tsx` | 18 | Register new screens in HomeStack |
| `apps/mobile/src/components/inventory/CharacterCard.tsx` | 20 | Wrap portrait with InfectionOverlay |
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | 21 | Add InfectionOverlay + infection banner + Rescue CTA |
| `apps/mobile/src/components/campaign/TeamSlot.tsx` | 22 | Wrap portrait circle with InfectionOverlay (sm) |
| `apps/mobile/src/screens/campaign/TeamFormationScreen.tsx` | 22 | Add INFECTED label to roster items + gray out feral |
