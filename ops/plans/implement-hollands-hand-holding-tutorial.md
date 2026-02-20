# Plan: Holland's Hand Holding (Tutorial System)

> Created: 2026-02-15
> Status: draft
> Priority: P1 (high)
> Estimated Size: L

## Summary

A guided onboarding tutorial for new players, narrated by "Holland" — a friendly NPC guide. The tutorial walks players through 8 stages covering all core gameplay mechanics over roughly 1 hour of play time. Players earn up to 80 standard banner pulls (drip-fed as milestone rewards) and receive a guaranteed 5-star (mythic) character from a curated lower-tier pool upon completion. This replaces the previously specced "rigged first pull" concept from `IMPL_GACHA_SUMMON.md` with a richer onboarding experience.

## Research References

- `ops/research/engagement-retention-mechanics.md` — daily engagement loops, login fatigue, onboarding psychology
- `ops/research/pull-mechanics.md` — pity systems, beginner experience in other gacha games
- `zombie/docs/implementation/IMPL_GACHA_SUMMON.md` — existing "rigged first pull" spec (superseded by this plan)

## Prerequisites

- Phase 0-4 features fully implemented (auth, pull, inventory, banners, characters, daily login, shop)
- Standard banner seeded and active in the database
- At least one mythic-rarity character exists in the characters table (currently 0 -- see "Risks" section)
- Character pool has representatives of all 5 elements and all 4 classes at common/rare rarity

## Scope

### In Scope
- Tutorial progress tracking database schema and API
- 8 tutorial stages with defined learning objectives and pull rewards
- Holland NPC data model (non-pullable NPC, dialogue stored server-side)
- Drip-fed pull rewards (80 total pulls worth of free_currency credited across stages)
- Guaranteed mythic character award on tutorial completion (direct inventory insert)
- Tutorial completion status visible in user profile
- Engine pure functions for tutorial state calculations
- One-time enforcement (tutorial cannot be re-completed)

### Out of Scope
- Mobile UI implementation (tutorial overlay, Holland character art, dialogue bubbles) -- that is the mobile agent's domain
- Holland's voice lines or audio assets -- handled by the audio pipeline
- Holland's character art generation -- handled by Person 4 (content pipeline)
- Tutorial combat encounters (leverages existing campaign/battle system)
- Achievement/quest system (separate feature)
- Tutorial skip mechanic (consider in future iteration)

## Design Decisions

### 1. Pull Reward Distribution (80 Pulls Total)

Pulls are not granted as literal pull tokens. Instead, the player earns **free_currency** equivalent to 80 single pulls at the standard banner cost (160 Brains each = **12,800 Brains total**). This currency can then be spent on the standard banner through the normal pull system, which means all tutorial pulls:
- Go through the existing `POST /api/pull` endpoint
- Count toward pity counters
- Use secure RNG (no rigged results)
- Generate normal pull history records

Distribution across 8 stages:

| Stage | Title | Currency Reward (Brains) | Cumulative Pulls Equivalent |
|-------|-------|--------------------------|----------------------------|
| 1 | Welcome to the Dead Zone | 1,600 (10 pulls) | 10 |
| 2 | Your First Resurrection | 1,600 (10 pulls) | 20 |
| 3 | Know Your Undead | 1,600 (10 pulls) | 30 |
| 4 | Building Your Horde | 1,600 (10 pulls) | 40 |
| 5 | Into the Abyss | 1,600 (10 pulls) | 50 |
| 6 | Elemental Advantage | 1,600 (10 pulls) | 60 |
| 7 | Grow Your Power | 1,600 (10 pulls) | 70 |
| 8 | The Final Test | 1,600 (10 pulls) + Guaranteed Mythic | 80 |

This even distribution (10 pulls per stage) keeps the player engaged with regular rewards. The currency goes into their normal balance and they pull on the standard banner via the normal UI.

### 2. Guaranteed Mythic Character (Stage 8 Completion Reward)

This is a **direct inventory insert**, NOT a gacha roll. When the player completes stage 8:
1. Server selects a random character from the `lower_tier_mythic_pool` (curated list)
2. Character is inserted directly into inventory (bypassing the pull system entirely)
3. A special transaction record is created (type: `tutorial_reward`)
4. A pull record is NOT created (this was not a gacha pull -- it was a guaranteed award)
5. The character does NOT affect pity counters

The "lower-tier mythic pool" is a server-side configuration of mythic character IDs that are intentionally weaker than the best mythics, so the gacha still has aspirational targets. This pool is defined in the tutorial configuration, not in the characters table.

### 3. Tutorial Stages Content

Each stage teaches a specific mechanic. Holland provides dialogue guidance at each step.

**Stage 1: "Welcome to the Dead Zone"**
- Objective: Register account, meet Holland, learn basic UI navigation
- Holland introduces himself and the game world
- Player learns: Home screen, menu navigation, currency display
- Completion trigger: Player views their profile (`GET /api/user/me` called at least once after tutorial start)
- Reward: 1,600 Brains

**Stage 2: "Your First Resurrection"**
- Objective: Perform first single pull on the standard banner
- Holland explains the gacha/summoning system
- Player learns: Banner selection, single pull, character reveal
- Completion trigger: Player has at least 1 pull on the standard banner (server checks `pulls` table)
- Reward: 1,600 Brains (enough for 10 more pulls)

**Stage 3: "Know Your Undead"**
- Objective: View inventory, examine a character's details
- Holland explains rarity, elements, classes, and stats
- Player learns: Collection screen, character details, element/class system
- Completion trigger: Player views character detail (`GET /api/characters/:id` called)
- Reward: 1,600 Brains

**Stage 4: "Building Your Horde"**
- Objective: Perform a 10-pull (multi-pull)
- Holland explains the 10-pull discount and multi-pull mechanics
- Player learns: Multi-pull, duplicate stacking, pity system basics
- Completion trigger: Player has at least 1 multi-pull (10 pulls in a single request) on any banner
- Reward: 1,600 Brains

**Stage 5: "Into the Abyss"**
- Objective: Complete first campaign stage (stage 1-1)
- Holland explains the campaign/battle system
- Player learns: Team formation, basic combat, stage clearing
- Completion trigger: Player has cleared campaign stage 1-1 (check `campaign_progress`)
- Reward: 1,600 Brains

**Stage 6: "Elemental Advantage"**
- Objective: Win a battle using elemental advantage
- Holland explains the element advantage wheel
- Player learns: Element matching, team composition strategy
- Completion trigger: Player has cleared campaign stage 1-3 (designed to require element strategy)
- Reward: 1,600 Brains

**Stage 7: "Grow Your Power"**
- Objective: Level up a character and set a favorite
- Holland explains character progression
- Player learns: Character leveling, favoriting, investment
- Completion trigger: Player has at least one character at level 2+ AND has at least one favorite
- Reward: 1,600 Brains

**Stage 8: "The Final Test"**
- Objective: Complete campaign stage 1-5 (chapter 1 boss)
- Holland congratulates the player on their journey
- Player learns: Boss mechanics, team synergy, full gameplay loop
- Completion trigger: Player has cleared campaign stage 1-5
- Reward: 1,600 Brains + Guaranteed Mythic from lower-tier pool

### 4. Holland NPC Data

Holland is stored in a configuration constant, not in the characters table. He is not a pullable character -- he is a tutorial-only NPC.

```ts
interface TutorialNpc {
  id: string
  name: string
  art_url: string
  description: string
}

const HOLLAND: TutorialNpc = {
  id: 'npc-holland',
  name: 'Holland',
  art_url: 'characters/npc-holland.png',
  description: 'A friendly guide who helps new Necromancers find their footing in the Dead Zone.',
}
```

Holland's dialogue is stored as part of the tutorial stage definitions in the engine package.

### 5. Completion Trigger Verification

Each stage has a server-verifiable completion condition. The client calls `POST /api/tutorial/complete-stage` and the server independently verifies the condition was met by querying the relevant tables. The client cannot lie about completion -- the server checks reality.

| Stage | Server Verification Query |
|-------|--------------------------|
| 1 | Always true (auto-completes after tutorial start + profile view) |
| 2 | `SELECT COUNT(*) FROM pulls WHERE user_id = $1 AND banner_id = (standard_banner_id) HAVING COUNT(*) >= 1` |
| 3 | Check `tutorial_actions` table for a `view_character_detail` action |
| 4 | `SELECT COUNT(*) FROM pulls WHERE user_id = $1 AND banner_id = (standard_banner_id) HAVING COUNT(*) >= 10` |
| 5 | `SELECT 1 FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-1' AND best_stars > 0` |
| 6 | `SELECT 1 FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-3' AND best_stars > 0` |
| 7 | `SELECT 1 FROM inventory i WHERE i.user_id = $1 AND i.level >= 2` AND `SELECT 1 FROM inventory WHERE user_id = $1 AND is_favorite = true` |
| 8 | `SELECT 1 FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-5' AND best_stars > 0` |

For stage 3, we introduce a lightweight `tutorial_actions` table to track client-reported actions that have no existing server-side audit trail (like viewing a character detail page). This uses an idempotency pattern to prevent duplicate reporting.

## Implementation Steps

### Step 1: Add Tutorial Types to Engine Package

**Files to create/modify:**
- `zombie/packages/engine/src/tutorial.ts` -- NEW FILE
- `zombie/packages/engine/src/types.ts` -- add TutorialStage, TutorialProgress types
- `zombie/packages/engine/src/api-types.ts` -- add tutorial API types
- `zombie/packages/engine/src/index.ts` -- add tutorial export

**Details:**

Create `packages/engine/src/tutorial.ts` with:

```ts
/**
 * Tutorial system — Holland's Hand Holding.
 *
 * Pure functions for tutorial state management. Zero I/O.
 * The worker handles persistence; this module handles logic.
 *
 * @flow tutorial-progress
 * @flow tutorial-complete-stage
 * @flow tutorial-claim-reward
 */

/** Tutorial NPC definition */
export interface TutorialNpc {
  id: string
  name: string
  art_url: string
  description: string
}

/** Static definition of a tutorial stage */
export interface TutorialStageDefinition {
  /** Stage number (1-8) */
  stage_number: number
  /** Stage title */
  title: string
  /** Short description of what the player learns */
  description: string
  /** Holland's intro dialogue for this stage */
  holland_dialogue_intro: string
  /** Holland's completion dialogue for this stage */
  holland_dialogue_complete: string
  /** What the player needs to do (human-readable) */
  objective: string
  /** Currency reward in Brains */
  currency_reward: number
  /** Whether this stage also grants the guaranteed mythic */
  grants_mythic: boolean
}

/** Player's progress on a single tutorial stage */
export interface TutorialStageProgress {
  stage_number: number
  completed: boolean
  completed_at: string | null
  reward_claimed: boolean
  reward_claimed_at: string | null
}

/** Overall tutorial progress for a player */
export interface TutorialProgress {
  started: boolean
  started_at: string | null
  completed: boolean
  completed_at: string | null
  current_stage: number
  stages: TutorialStageProgress[]
  mythic_character_id: string | null
}

/** Holland NPC constant */
export const HOLLAND_NPC: TutorialNpc = {
  id: 'npc-holland',
  name: 'Holland',
  art_url: 'characters/npc-holland.png',
  description: 'A friendly guide who helps new Necromancers find their footing in the Dead Zone.',
}

/** Total currency reward across all tutorial stages */
export const TUTORIAL_TOTAL_CURRENCY = 12_800

/** Currency per stage (all stages give equal amounts) */
export const TUTORIAL_CURRENCY_PER_STAGE = 1_600

/** Total tutorial stages */
export const TUTORIAL_STAGE_COUNT = 8

/** Tutorial stage definitions */
export const TUTORIAL_STAGES: TutorialStageDefinition[] = [
  {
    stage_number: 1,
    title: 'Welcome to the Dead Zone',
    description: 'Meet Holland and learn your way around.',
    holland_dialogue_intro: "Hey there, fresh Necromancer! I'm Holland, and I'll be your guide through this rotting paradise. Let's start by getting you familiar with the basics.",
    holland_dialogue_complete: "You're a natural! Now that you know your way around, let's get you your first undead companion.",
    objective: 'View your profile',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 2,
    title: 'Your First Resurrection',
    description: 'Perform your first summon on the standard banner.',
    holland_dialogue_intro: "Time for the good stuff — summoning! Tap that banner and let's see who crawls out of the grave for you.",
    holland_dialogue_complete: "Your first resurrection! Every Necromancer remembers their first. Here's some more Brains to keep the summons going.",
    objective: 'Perform 1 pull on the standard banner',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 3,
    title: 'Know Your Undead',
    description: 'Check out your collection and examine a character.',
    holland_dialogue_intro: "Now that you've got some undead in your horde, let's learn about what makes each one tick. Elements, classes, stats — it all matters.",
    holland_dialogue_complete: "Knowledge is power, especially when your army is literally decomposing. Let's get you more recruits.",
    objective: "View a character's detail page",
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 4,
    title: 'Building Your Horde',
    description: 'Perform a 10-pull to expand your collection.',
    holland_dialogue_intro: "One at a time is fine, but real Necromancers summon in bulk. Try a 10-pull — it's cheaper per head, and you never know what'll crawl out.",
    holland_dialogue_complete: "Now we're talking! Look at that horde growing. Duplicates aren't wasted either — they power up the ones you already have.",
    objective: 'Perform a 10-pull on any banner',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 5,
    title: 'Into the Abyss',
    description: 'Enter the campaign and clear your first stage.',
    holland_dialogue_intro: "Your horde is looking solid. Time to put them to work. The campaign awaits — pick your best four and let's clear stage 1-1.",
    holland_dialogue_complete: "First victory! The Dead Zone has plenty more challenges ahead, but you've proven you can handle yourself.",
    objective: 'Clear campaign stage 1-1',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 6,
    title: 'Elemental Advantage',
    description: 'Use element strategy to win a battle.',
    holland_dialogue_intro: "Here's a tip that'll save your undead lives — every element has a weakness. Match your team's elements against the enemy and watch the damage multiply.",
    holland_dialogue_complete: "Brains AND brawn! Element matching is the key to clearing the tougher content. Keep it up.",
    objective: 'Clear campaign stage 1-3',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 7,
    title: 'Grow Your Power',
    description: 'Level up a character and set a favorite.',
    holland_dialogue_intro: "Raw talent only gets you so far. Time to invest in your undead — level them up and pick your favorite to keep close.",
    holland_dialogue_complete: "A leveled-up undead is a happy undead. Well, as happy as the undead get. Your favorites get a nice bonus too.",
    objective: 'Level up a character to 2+ and set a favorite',
    currency_reward: 1_600,
    grants_mythic: false,
  },
  {
    stage_number: 8,
    title: 'The Final Test',
    description: 'Defeat the Chapter 1 boss to complete your training.',
    holland_dialogue_intro: "This is it, the big one. The Chapter 1 boss is no joke — bring your best team, use everything you've learned, and show them what you're made of.",
    holland_dialogue_complete: "You did it! I'm... actually kind of emotional. You've gone from fresh meat to a real Necromancer. As a graduation gift, I've called in a favor — an Elder God has agreed to join your cause. Take good care of them.",
    objective: 'Clear campaign stage 1-5 (Chapter 1 Boss)',
    currency_reward: 1_600,
    grants_mythic: true,
  },
]

/**
 * Determine the current tutorial stage for a player.
 * Returns the lowest stage_number that has not been completed,
 * or TUTORIAL_STAGE_COUNT + 1 if all stages are complete.
 */
export function getCurrentTutorialStage(stages: TutorialStageProgress[]): number {
  for (let i = 1; i <= TUTORIAL_STAGE_COUNT; i++) {
    const stage = stages.find(s => s.stage_number === i)
    if (!stage || !stage.completed) return i
  }
  return TUTORIAL_STAGE_COUNT + 1
}

/**
 * Check if a specific tutorial stage can be completed (all prior stages done).
 */
export function canCompleteStage(stageNumber: number, stages: TutorialStageProgress[]): boolean {
  if (stageNumber < 1 || stageNumber > TUTORIAL_STAGE_COUNT) return false
  // All prior stages must be completed
  for (let i = 1; i < stageNumber; i++) {
    const prior = stages.find(s => s.stage_number === i)
    if (!prior || !prior.completed) return false
  }
  // This stage must not already be completed
  const current = stages.find(s => s.stage_number === stageNumber)
  if (current?.completed) return false
  return true
}

/**
 * Check if the tutorial reward for a stage can be claimed.
 * Stage must be completed and reward not yet claimed.
 */
export function canClaimReward(stageNumber: number, stages: TutorialStageProgress[]): boolean {
  const stage = stages.find(s => s.stage_number === stageNumber)
  if (!stage) return false
  return stage.completed && !stage.reward_claimed
}

/**
 * Check if the entire tutorial is complete (all 8 stages done and all rewards claimed).
 */
export function isTutorialComplete(stages: TutorialStageProgress[]): boolean {
  if (stages.length < TUTORIAL_STAGE_COUNT) return false
  return stages.every(s => s.completed && s.reward_claimed)
}
```

Add to `types.ts`:
```ts
export type TransactionType = 'pull' | 'purchase' | 'daily_login' | 'refund' | 'tutorial_reward'
```

Note: The `transaction_type_enum` in Postgres will also need the `'tutorial_reward'` value added via migration (Step 3).

Add to `api-types.ts`:
```ts
// Tutorial
export interface GetTutorialProgressResponse {
  progress: TutorialProgress
  holland: TutorialNpc
  stages: TutorialStageDefinition[]
}

export interface CompleteTutorialStageRequest {
  stage_number: number
}

export interface CompleteTutorialStageResponse {
  stage_number: number
  completed: boolean
  reward: {
    currency_type: 'free'
    currency_amount: number
  }
  /** Only present on stage 8 completion */
  mythic_reward?: {
    character: Character
  }
  currency_balance: {
    free: number
    premium: number
  }
  /** Updated tutorial progress */
  progress: TutorialProgress
}

export interface ReportTutorialActionRequest {
  action: 'view_character_detail' | 'view_profile'
  /** Optional context (e.g., character_id for view_character_detail) */
  reference_id?: string
}

export interface ReportTutorialActionResponse {
  recorded: boolean
}
```

Add `'TUTORIAL_STAGE_LOCKED' | 'TUTORIAL_ALREADY_COMPLETE' | 'TUTORIAL_REWARD_ALREADY_CLAIMED' | 'TUTORIAL_OBJECTIVE_NOT_MET'` to the `ErrorCode` union.

Add `export * from './tutorial'` to `index.ts`.

### Step 2: Add Zod Validation Schemas

**Files to modify:**
- `zombie/worker/src/lib/validation.ts` -- add tutorial schemas

**Details:**

```ts
/** POST /api/tutorial/complete-stage */
export const CompleteTutorialStageSchema = z.object({
  stage_number: z.number().int().min(1).max(8),
})

/** POST /api/tutorial/action */
export const ReportTutorialActionSchema = z.object({
  action: z.enum(['view_character_detail', 'view_profile']),
  reference_id: z.string().max(100).optional(),
})
```

### Step 3: Database Migration

**Files to create:**
- `zombie/worker/src/db/migrations/003_tutorial_system.up.sql` -- NEW FILE
- `zombie/worker/src/db/migrations/003_tutorial_system.down.sql` -- NEW FILE

**Up migration (`003_tutorial_system.up.sql`):**

```sql
-- Holland's Hand Holding — Tutorial System
--
-- Tracks per-user tutorial progress across 8 stages.
-- Each stage has a completion state and reward claim state.
-- Stage 8 completion also records the guaranteed mythic character awarded.

-- Add 'tutorial_reward' to the transaction type enum
ALTER TYPE transaction_type_enum ADD VALUE IF NOT EXISTS 'tutorial_reward';

-- Tutorial progress: one row per user, tracks overall tutorial state
CREATE TABLE IF NOT EXISTS tutorial_progress (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  started_at TIMESTAMPTZ DEFAULT NOW(),
  completed_at TIMESTAMPTZ,
  current_stage INTEGER NOT NULL DEFAULT 1,
  mythic_character_id TEXT REFERENCES characters(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Tutorial stage completions: one row per user per stage
CREATE TABLE IF NOT EXISTS tutorial_stages (
  user_id TEXT NOT NULL REFERENCES users(id),
  stage_number INTEGER NOT NULL CHECK (stage_number BETWEEN 1 AND 8),
  completed_at TIMESTAMPTZ,
  reward_claimed BOOLEAN DEFAULT FALSE,
  reward_claimed_at TIMESTAMPTZ,
  PRIMARY KEY (user_id, stage_number)
);

-- Tutorial actions: tracks client-reported actions for stage verification
-- (e.g., "viewed character detail" which has no server-side audit trail)
CREATE TABLE IF NOT EXISTS tutorial_actions (
  user_id TEXT NOT NULL REFERENCES users(id),
  action TEXT NOT NULL,
  reference_id TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  -- Deduplicate: one action+reference per user
  UNIQUE(user_id, action, reference_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_tutorial_stages_user ON tutorial_stages(user_id);
CREATE INDEX IF NOT EXISTS idx_tutorial_actions_user ON tutorial_actions(user_id, action);
```

**Down migration (`003_tutorial_system.down.sql`):**

```sql
-- Rollback Holland's Hand Holding tutorial system
DROP TABLE IF EXISTS tutorial_actions;
DROP TABLE IF EXISTS tutorial_stages;
DROP TABLE IF EXISTS tutorial_progress;
-- Note: Cannot remove enum value 'tutorial_reward' from transaction_type_enum in Postgres.
-- The unused value is harmless.
```

### Step 4: Tutorial Configuration (Lower-Tier Mythic Pool)

**Files to create:**
- `zombie/packages/engine/src/tutorial-config.ts` -- NEW FILE

**Details:**

This file defines the curated pool of "lower-tier" mythic characters eligible as the guaranteed tutorial completion reward. This is intentionally separate from the main character pool — it is a hand-picked subset.

```ts
/**
 * Tutorial configuration — lower-tier mythic pool and reward settings.
 *
 * The lower-tier mythic pool contains character IDs for mythic-rarity characters
 * that are intentionally the weakest mythics in the game. This ensures:
 * 1. New players get a guaranteed powerful character (exciting!)
 * 2. The gacha still has aspirational targets (stronger mythics to chase)
 * 3. Tutorial mythic is useful but not best-in-class
 *
 * IMPORTANT: Character IDs in this pool MUST exist in the characters table
 * with rarity = 'mythic'. The worker verifies this at reward time.
 *
 * @flow tutorial-complete-stage
 * @flow tutorial-claim-reward
 */

/**
 * Character IDs of lower-tier mythics eligible as the tutorial completion reward.
 *
 * UPDATE THIS LIST when new mythic characters are added to the game.
 * The list should contain 3-5 characters so the player gets some variety.
 * All characters must be from the standard pool (not limited/exclusive).
 *
 * Currently empty because no mythic characters have been seeded yet.
 * This MUST be populated before the tutorial can award the stage 8 mythic.
 * See Risks section in the plan for details.
 */
export const LOWER_TIER_MYTHIC_POOL: string[] = [
  // Populated when mythic characters are seeded to the DB.
  // Example: 'zw-m-001', 'zw-m-002', 'zw-m-003'
]

/**
 * Select a random mythic character from the lower-tier pool.
 * Uses the provided RNG for testability (seeded in tests, secure in production).
 *
 * @throws Error if the pool is empty (should be caught at the route level)
 */
export function selectTutorialMythic(pool: string[], rng: () => number): string {
  if (pool.length === 0) {
    throw new Error('Lower-tier mythic pool is empty — cannot award tutorial mythic')
  }
  return pool[Math.floor(rng() * pool.length)]
}
```

Export from `index.ts`:
```ts
export * from './tutorial-config'
```

### Step 5: Tutorial API Routes

**Files to create:**
- `zombie/worker/src/routes/tutorial.ts` -- NEW FILE

**Files to modify:**
- `zombie/worker/src/index.ts` -- mount tutorial routes

**Details for `tutorial.ts`:**

This file implements three endpoints:

1. **`GET /` (GET /api/tutorial)** -- Returns tutorial progress, Holland's data, and stage definitions.
2. **`POST /complete-stage` (POST /api/tutorial/complete-stage)** -- Verifies a stage's objective was met, marks it complete, credits currency reward, and (for stage 8) awards the guaranteed mythic.
3. **`POST /action` (POST /api/tutorial/action)** -- Records a client-reported tutorial action for stage verification.

```ts
/**
 * Tutorial routes — Holland's Hand Holding.
 *
 * GET /              — Tutorial progress + stage definitions + Holland NPC data
 * POST /complete-stage — Verify + complete a tutorial stage + claim reward
 * POST /action       — Report a tutorial action (view character detail, etc.)
 *
 * @flow tutorial-progress
 * @flow tutorial-complete-stage
 * @flow tutorial-claim-reward
 */

import { Hono } from 'hono'
import type { Env, Variables } from '../env'
import type { Character } from '@zombie-gacha/engine'
import {
  TUTORIAL_STAGES,
  TUTORIAL_STAGE_COUNT,
  TUTORIAL_CURRENCY_PER_STAGE,
  HOLLAND_NPC,
  canCompleteStage,
  isTutorialComplete,
} from '@zombie-gacha/engine'
import { LOWER_TIER_MYTHIC_POOL, selectTutorialMythic } from '@zombie-gacha/engine'
import { authGuard } from '../middleware/auth'
import { query, queryOne, transaction, generateId } from '../lib/db'
import {
  CompleteTutorialStageSchema,
  ReportTutorialActionSchema,
  formatZodError,
  secureRandom,
} from '../lib/validation'

export const tutorialRoutes = new Hono<{ Bindings: Env; Variables: Variables }>()

tutorialRoutes.use('*', authGuard)

// --- Helper: load tutorial progress from DB ---

interface TutorialProgressRow {
  user_id: string
  started_at: string | null
  completed_at: string | null
  current_stage: number
  mythic_character_id: string | null
}

interface TutorialStageRow {
  user_id: string
  stage_number: number
  completed_at: string | null
  reward_claimed: boolean
  reward_claimed_at: string | null
}

async function loadTutorialProgress(userId: string) {
  const progress = await queryOne<TutorialProgressRow>(
    'SELECT * FROM tutorial_progress WHERE user_id = $1',
    [userId]
  )
  const stages = await query<TutorialStageRow>(
    'SELECT * FROM tutorial_stages WHERE user_id = $1 ORDER BY stage_number',
    [userId]
  )
  return { progress, stages }
}

// --- GET / — Tutorial progress ---

tutorialRoutes.get('/', async (c) => {
  const userId = c.get('userId')
  const { progress, stages } = await loadTutorialProgress(userId)

  const stageProgress = Array.from({ length: TUTORIAL_STAGE_COUNT }, (_, i) => {
    const stageNum = i + 1
    const row = stages.find(s => s.stage_number === stageNum)
    return {
      stage_number: stageNum,
      completed: !!row?.completed_at,
      completed_at: row?.completed_at ?? null,
      reward_claimed: !!row?.reward_claimed,
      reward_claimed_at: row?.reward_claimed_at ?? null,
    }
  })

  return c.json({
    ok: true,
    data: {
      progress: {
        started: !!progress,
        started_at: progress?.started_at ?? null,
        completed: !!progress?.completed_at,
        completed_at: progress?.completed_at ?? null,
        current_stage: progress?.current_stage ?? 1,
        stages: stageProgress,
        mythic_character_id: progress?.mythic_character_id ?? null,
      },
      holland: HOLLAND_NPC,
      stages: TUTORIAL_STAGES,
    },
  })
})

// --- POST /complete-stage — Complete a tutorial stage + claim reward ---

tutorialRoutes.post('/complete-stage', async (c) => {
  const userId = c.get('userId')

  // 1. Validate input
  const parsed = CompleteTutorialStageSchema.safeParse(await c.req.json())
  if (!parsed.success) {
    return c.json({ ok: false, error: formatZodError(parsed.error) }, 400)
  }
  const { stage_number } = parsed.data

  // 2. Load current progress
  const { stages } = await loadTutorialProgress(userId)
  const stageProgressList = stages.map(s => ({
    stage_number: s.stage_number,
    completed: !!s.completed_at,
    completed_at: s.completed_at,
    reward_claimed: s.reward_claimed,
    reward_claimed_at: s.reward_claimed_at,
  }))

  // 3. Check if stage can be completed (prior stages done, this stage not done)
  if (!canCompleteStage(stage_number, stageProgressList)) {
    // Determine specific error
    const existingStage = stageProgressList.find(s => s.stage_number === stage_number)
    if (existingStage?.completed) {
      return c.json({
        ok: false,
        error: { code: 'TUTORIAL_ALREADY_COMPLETE', message: `Tutorial stage ${stage_number} already completed` },
      }, 400)
    }
    return c.json({
      ok: false,
      error: { code: 'TUTORIAL_STAGE_LOCKED', message: `Complete prior stages before stage ${stage_number}` },
    }, 400)
  }

  // 4. Verify objective was met (server-side check)
  const objectiveMet = await verifyStageObjective(userId, stage_number)
  if (!objectiveMet) {
    return c.json({
      ok: false,
      error: { code: 'TUTORIAL_OBJECTIVE_NOT_MET', message: `Complete the objective for stage ${stage_number} first` },
    }, 400)
  }

  // 5. Get stage definition
  const stageDef = TUTORIAL_STAGES.find(s => s.stage_number === stage_number)!
  const currencyReward = stageDef.currency_reward

  // 6. Handle mythic reward for stage 8
  let mythicCharacterId: string | null = null
  let mythicCharacter: Character | null = null

  if (stageDef.grants_mythic) {
    if (LOWER_TIER_MYTHIC_POOL.length === 0) {
      return c.json({
        ok: false,
        error: { code: 'INTERNAL_ERROR', message: 'Tutorial mythic pool not configured' },
      }, 500)
    }

    // Select a random mythic from the lower-tier pool
    mythicCharacterId = selectTutorialMythic(LOWER_TIER_MYTHIC_POOL, secureRandom)

    // Verify the character exists and is mythic rarity
    mythicCharacter = await queryOne<Character>(
      "SELECT * FROM characters WHERE id = $1 AND rarity = 'mythic'",
      [mythicCharacterId]
    )
    if (!mythicCharacter) {
      console.error(`Tutorial mythic character ${mythicCharacterId} not found or not mythic rarity`)
      return c.json({
        ok: false,
        error: { code: 'INTERNAL_ERROR', message: 'Tutorial reward character unavailable' },
      }, 500)
    }
  }

  // 7. Atomic transaction: complete stage + credit rewards
  const transactionId = generateId()
  const inventoryId = generateId()
  const isLastStage = stage_number === TUTORIAL_STAGE_COUNT

  try {
    await transaction(async (tx) => {
      // Ensure tutorial_progress row exists (upsert on first stage completion)
      await tx.unsafe(
        `INSERT INTO tutorial_progress (user_id, current_stage)
         VALUES ($1, $2)
         ON CONFLICT (user_id) DO UPDATE SET
           current_stage = GREATEST(tutorial_progress.current_stage, $2),
           updated_at = NOW()`,
        [userId, stage_number + 1]
      )

      // Insert stage completion
      await tx.unsafe(
        `INSERT INTO tutorial_stages (user_id, stage_number, completed_at, reward_claimed, reward_claimed_at)
         VALUES ($1, $2, NOW(), TRUE, NOW())
         ON CONFLICT (user_id, stage_number) DO UPDATE SET
           completed_at = COALESCE(tutorial_stages.completed_at, NOW()),
           reward_claimed = TRUE,
           reward_claimed_at = COALESCE(tutorial_stages.reward_claimed_at, NOW())`,
        [userId, stage_number]
      )

      // Credit currency reward
      await tx.unsafe(
        'UPDATE users SET free_currency = free_currency + $1, updated_at = NOW() WHERE id = $2',
        [currencyReward, userId]
      )

      // Transaction audit log (positive amount = earn)
      await tx.unsafe(
        'INSERT INTO transactions (id, user_id, type, currency_type, amount, reference_id) VALUES ($1, $2, $3, $4, $5, $6)',
        [transactionId, userId, 'tutorial_reward', 'free', currencyReward, `tutorial-stage-${stage_number}`]
      )

      // If stage 8: award guaranteed mythic
      if (mythicCharacterId && mythicCharacter) {
        // Insert into inventory (or increment if somehow already owned)
        await tx.unsafe(
          `INSERT INTO inventory (id, user_id, character_id)
           VALUES ($1, $2, $3)
           ON CONFLICT(user_id, character_id) DO UPDATE SET quantity = inventory.quantity + 1`,
          [inventoryId, userId, mythicCharacterId]
        )

        // Record mythic in tutorial progress
        await tx.unsafe(
          `UPDATE tutorial_progress SET mythic_character_id = $1, completed_at = NOW(), updated_at = NOW() WHERE user_id = $2`,
          [mythicCharacterId, userId]
        )
      }

      // If last stage: mark tutorial as completed
      if (isLastStage && !mythicCharacterId) {
        // Non-mythic last stage completion (shouldn't happen with current config, but defensive)
        await tx.unsafe(
          `UPDATE tutorial_progress SET completed_at = NOW(), updated_at = NOW() WHERE user_id = $1`,
          [userId]
        )
      }
    })
  } catch (err) {
    console.error('Tutorial stage completion failed:', err instanceof Error ? err.message : err)
    return c.json({
      ok: false,
      error: { code: 'INTERNAL_ERROR', message: 'Failed to complete tutorial stage' },
    }, 500)
  }

  // 8. Fetch updated balance and progress
  const updatedUser = await queryOne<{ free_currency: number; premium_currency: number }>(
    'SELECT free_currency, premium_currency FROM users WHERE id = $1',
    [userId]
  )

  const { progress: updatedProgress, stages: updatedStages } = await loadTutorialProgress(userId)

  const updatedStageProgress = Array.from({ length: TUTORIAL_STAGE_COUNT }, (_, i) => {
    const stageNum = i + 1
    const row = updatedStages.find(s => s.stage_number === stageNum)
    return {
      stage_number: stageNum,
      completed: !!row?.completed_at,
      completed_at: row?.completed_at ?? null,
      reward_claimed: !!row?.reward_claimed,
      reward_claimed_at: row?.reward_claimed_at ?? null,
    }
  })

  const responseData = {
    stage_number,
    completed: true,
    reward: {
      currency_type: 'free' as const,
      currency_amount: currencyReward,
    },
    ...(mythicCharacter ? { mythic_reward: { character: mythicCharacter } } : {}),
    currency_balance: {
      free: updatedUser?.free_currency ?? 0,
      premium: updatedUser?.premium_currency ?? 0,
    },
    progress: {
      started: true,
      started_at: updatedProgress?.started_at ?? null,
      completed: !!updatedProgress?.completed_at,
      completed_at: updatedProgress?.completed_at ?? null,
      current_stage: updatedProgress?.current_stage ?? stage_number + 1,
      stages: updatedStageProgress,
      mythic_character_id: updatedProgress?.mythic_character_id ?? null,
    },
  }

  return c.json({ ok: true, data: responseData })
})

// --- POST /action — Report a tutorial action ---

tutorialRoutes.post('/action', async (c) => {
  const userId = c.get('userId')

  const parsed = ReportTutorialActionSchema.safeParse(await c.req.json())
  if (!parsed.success) {
    return c.json({ ok: false, error: formatZodError(parsed.error) }, 400)
  }
  const { action, reference_id } = parsed.data

  try {
    await query(
      `INSERT INTO tutorial_actions (user_id, action, reference_id)
       VALUES ($1, $2, $3)
       ON CONFLICT (user_id, action, reference_id) DO NOTHING`,
      [userId, action, reference_id ?? '']
    )
  } catch (err) {
    console.error('Tutorial action recording failed:', err instanceof Error ? err.message : err)
    // Non-fatal — don't fail the request if action recording fails
  }

  return c.json({ ok: true, data: { recorded: true } })
})

// --- Stage objective verification ---

async function verifyStageObjective(userId: string, stageNumber: number): Promise<boolean> {
  switch (stageNumber) {
    case 1: {
      // Stage 1: View profile (check tutorial_actions)
      const action = await queryOne<{ user_id: string }>(
        "SELECT user_id FROM tutorial_actions WHERE user_id = $1 AND action = 'view_profile' LIMIT 1",
        [userId]
      )
      return !!action
    }

    case 2: {
      // Stage 2: At least 1 pull on standard banner
      const result = await queryOne<{ total: number }>(
        `SELECT COUNT(*)::integer AS total FROM pulls p
         JOIN banners b ON p.banner_id = b.id
         WHERE p.user_id = $1 AND b.type = 'standard'`,
        [userId]
      )
      return (result?.total ?? 0) >= 1
    }

    case 3: {
      // Stage 3: Viewed a character detail page (check tutorial_actions)
      const action = await queryOne<{ user_id: string }>(
        "SELECT user_id FROM tutorial_actions WHERE user_id = $1 AND action = 'view_character_detail' LIMIT 1",
        [userId]
      )
      return !!action
    }

    case 4: {
      // Stage 4: At least 10 total pulls (indicating at least one multi-pull has occurred)
      const result = await queryOne<{ total: number }>(
        'SELECT COUNT(*)::integer AS total FROM pulls WHERE user_id = $1',
        [userId]
      )
      return (result?.total ?? 0) >= 10
    }

    case 5: {
      // Stage 5: Cleared campaign stage 1-1
      const result = await queryOne<{ stage_id: string }>(
        "SELECT stage_id FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-1' AND best_stars > 0",
        [userId]
      )
      return !!result
    }

    case 6: {
      // Stage 6: Cleared campaign stage 1-3
      const result = await queryOne<{ stage_id: string }>(
        "SELECT stage_id FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-3' AND best_stars > 0",
        [userId]
      )
      return !!result
    }

    case 7: {
      // Stage 7: Has a level 2+ character AND a favorited character
      const [leveled, favorited] = await Promise.all([
        queryOne<{ user_id: string }>(
          'SELECT user_id FROM inventory WHERE user_id = $1 AND level >= 2 LIMIT 1',
          [userId]
        ),
        queryOne<{ user_id: string }>(
          'SELECT user_id FROM inventory WHERE user_id = $1 AND is_favorite = true LIMIT 1',
          [userId]
        ),
      ])
      return !!leveled && !!favorited
    }

    case 8: {
      // Stage 8: Cleared campaign stage 1-5 (Chapter 1 boss)
      const result = await queryOne<{ stage_id: string }>(
        "SELECT stage_id FROM campaign_progress WHERE user_id = $1 AND stage_id = '1-5' AND best_stars > 0",
        [userId]
      )
      return !!result
    }

    default:
      return false
  }
}
```

**Mount in `index.ts`:**
```ts
import { tutorialRoutes } from './routes/tutorial'
// ...
app.route('/api/tutorial', tutorialRoutes)
```

### Step 6: Add Tutorial Status to User Profile

**Files to modify:**
- `zombie/worker/src/routes/user.ts` -- add `tutorial_completed` field to `GET /me` response

**Details:**

In the `GET /me` handler, add a query to check tutorial completion status:

```ts
// After fetching the user, also check tutorial status
const tutorialProgress = await queryOne<{ completed_at: string | null }>(
  'SELECT completed_at FROM tutorial_progress WHERE user_id = $1',
  [userId]
)

// Add to response:
{
  // ... existing fields
  tutorial_completed: !!tutorialProgress?.completed_at,
  tutorial_completed_at: tutorialProgress?.completed_at ?? null,
}
```

Also add `tutorial_completed: boolean` and `tutorial_completed_at: string | null` to the `GetUserResponse` type in `api-types.ts`.

### Step 7: Auto-Start Tutorial for New Users

**Files to modify:**
- `zombie/worker/src/routes/auth.ts` -- after registration, auto-create tutorial_progress row

**Details:**

In the `POST /register` handler, inside the existing registration transaction, add:

```ts
// Inside the registration transaction, after user creation:
await tx.unsafe(
  'INSERT INTO tutorial_progress (user_id, current_stage) VALUES ($1, 1)',
  [userId]
)
```

This ensures every new user starts with the tutorial automatically. The tutorial_progress row's existence signals "tutorial started."

For existing users who registered before the tutorial system was deployed: the `GET /api/tutorial` endpoint gracefully returns `started: false` with default stage progress when no tutorial_progress row exists. The mobile client can prompt them to start.

### Step 8: Add Tutorial Flow Annotations

**Files to modify:**
- All files created or modified in steps 1-7 need `@flow` annotations

**Flow IDs to add:**
- `tutorial-progress` -- reading/returning tutorial state
- `tutorial-complete-stage` -- completing a tutorial stage
- `tutorial-claim-reward` -- claiming stage rewards (currency + mythic)
- `tutorial-action` -- recording client-side tutorial actions

Add these to the `@flow` tags in file-level JSDoc comments for each affected file.

## Database Changes

### New Tables

| Table | Purpose | Primary Key |
|-------|---------|-------------|
| `tutorial_progress` | One row per user, tracks overall tutorial state | `user_id` |
| `tutorial_stages` | One row per user per stage, tracks completion + reward claim | `(user_id, stage_number)` |
| `tutorial_actions` | Client-reported actions for stage verification | `UNIQUE(user_id, action, reference_id)` |

### Enum Changes

| Enum | Change |
|------|--------|
| `transaction_type_enum` | Add value `'tutorial_reward'` |

### New Indexes

| Index | Table | Columns |
|-------|-------|---------|
| `idx_tutorial_stages_user` | `tutorial_stages` | `(user_id)` |
| `idx_tutorial_actions_user` | `tutorial_actions` | `(user_id, action)` |

### Migration Files

- `zombie/worker/src/db/migrations/003_tutorial_system.up.sql`
- `zombie/worker/src/db/migrations/003_tutorial_system.down.sql`

## API Changes

### New Endpoints

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| `GET` | `/api/tutorial` | Yes | Get tutorial progress + Holland NPC data + stage definitions |
| `POST` | `/api/tutorial/complete-stage` | Yes | Complete a tutorial stage and claim reward |
| `POST` | `/api/tutorial/action` | Yes | Report a client-side tutorial action |

### Modified Endpoints

| Method | Path | Change |
|--------|------|--------|
| `GET` | `/api/user/me` | Add `tutorial_completed: boolean` and `tutorial_completed_at: string \| null` fields |

### Request/Response Shapes

**GET /api/tutorial**
```ts
// Response
{
  ok: true,
  data: {
    progress: {
      started: boolean
      started_at: string | null
      completed: boolean
      completed_at: string | null
      current_stage: number   // 1-8 (or 9 if all complete)
      stages: {
        stage_number: number
        completed: boolean
        completed_at: string | null
        reward_claimed: boolean
        reward_claimed_at: string | null
      }[]
      mythic_character_id: string | null
    }
    holland: { id, name, art_url, description }
    stages: TutorialStageDefinition[]   // static stage data with Holland's dialogue
  }
}
```

**POST /api/tutorial/complete-stage**
```ts
// Request
{ stage_number: number }  // 1-8

// Response (success)
{
  ok: true,
  data: {
    stage_number: number
    completed: true
    reward: { currency_type: 'free', currency_amount: number }
    mythic_reward?: { character: Character }  // only on stage 8
    currency_balance: { free: number, premium: number }
    progress: TutorialProgress   // full updated progress
  }
}

// Errors
{ code: 'TUTORIAL_STAGE_LOCKED', message: '...' }           // prior stages not done
{ code: 'TUTORIAL_ALREADY_COMPLETE', message: '...' }       // stage already completed
{ code: 'TUTORIAL_OBJECTIVE_NOT_MET', message: '...' }      // objective not satisfied
```

**POST /api/tutorial/action**
```ts
// Request
{ action: 'view_character_detail' | 'view_profile', reference_id?: string }

// Response
{ ok: true, data: { recorded: true } }
```

## Engine Package Changes

### New File: `packages/engine/src/tutorial.ts`

| Export | Type | Purpose |
|--------|------|---------|
| `HOLLAND_NPC` | Constant | Holland NPC definition (id, name, art_url, description) |
| `TUTORIAL_STAGES` | Constant | Array of 8 TutorialStageDefinition objects |
| `TUTORIAL_TOTAL_CURRENCY` | Constant | 12,800 (total Brains across all stages) |
| `TUTORIAL_CURRENCY_PER_STAGE` | Constant | 1,600 (Brains per stage) |
| `TUTORIAL_STAGE_COUNT` | Constant | 8 |
| `getCurrentTutorialStage()` | Function | Given stage progress, returns current stage number |
| `canCompleteStage()` | Function | Checks if a stage can be completed (priors done, not already done) |
| `canClaimReward()` | Function | Checks if a stage's reward can be claimed |
| `isTutorialComplete()` | Function | Checks if all 8 stages are done and rewards claimed |

### New File: `packages/engine/src/tutorial-config.ts`

| Export | Type | Purpose |
|--------|------|---------|
| `LOWER_TIER_MYTHIC_POOL` | Constant | Array of character IDs for the tutorial mythic reward |
| `selectTutorialMythic()` | Function | Randomly select a mythic from the pool (takes rng param) |

### Modified File: `packages/engine/src/types.ts`

- `TransactionType` union: add `'tutorial_reward'`

### Modified File: `packages/engine/src/api-types.ts`

- Add `GetTutorialProgressResponse`
- Add `CompleteTutorialStageRequest` / `CompleteTutorialStageResponse`
- Add `ReportTutorialActionRequest` / `ReportTutorialActionResponse`
- Add tutorial error codes to `ErrorCode` union
- Add `tutorial_completed` and `tutorial_completed_at` to `GetUserResponse`

## Security Considerations

### Per SECURITY.md Checklist

- [x] **Request body validated with Zod** -- `CompleteTutorialStageSchema` and `ReportTutorialActionSchema`
- [x] **All DB queries use parameterized values** -- no string concatenation
- [x] **JSON from DB parsed with safeParseJson** -- not applicable (no JSONB reads in tutorial routes)
- [x] **Multi-step mutations use transaction()** -- stage completion + currency credit + inventory insert are atomic
- [x] **RNG uses secureRandom** -- mythic selection uses `secureRandom`, not `Math.random()`
- [x] **Error responses don't leak SQL details** -- all errors caught with generic messages
- [x] **Routes have authGuard middleware** -- all 3 tutorial endpoints require auth
- [x] **All queries scope to userId from JWT** -- user can only access their own tutorial

### Specific Security Concerns

1. **One-time completion enforcement**: The `ON CONFLICT DO UPDATE` pattern with `COALESCE` on `completed_at` ensures idempotency -- completing an already-completed stage is a no-op (returns error), not a double-reward.

2. **Sequential stage enforcement**: Server verifies all prior stages are complete before allowing a stage completion. A client cannot skip stages.

3. **Server-verified objectives**: The client cannot fabricate completion. The server independently queries `pulls`, `campaign_progress`, `inventory`, and `tutorial_actions` tables to verify each objective was genuinely met.

4. **Currency credit via transaction**: The `UPDATE users SET free_currency = free_currency + N` uses relative arithmetic (not absolute set), preventing lost updates from concurrent requests. The transaction wraps all mutations atomically.

5. **Mythic pool validation**: The server verifies the selected mythic character actually exists in the `characters` table with `rarity = 'mythic'` before inserting. If the pool is empty or misconfigured, the route returns `INTERNAL_ERROR` rather than silently failing.

6. **Tutorial action reporting**: The `tutorial_actions` table uses a UNIQUE constraint to prevent duplicate action reports. The `ON CONFLICT DO NOTHING` makes repeated reports idempotent without error.

## Testing Strategy

### Engine Tests (`packages/engine/src/__tests__/tutorial.test.ts`)

1. `getCurrentTutorialStage()` -- returns 1 for empty progress, correct stage for partial progress, STAGE_COUNT+1 when all done
2. `canCompleteStage()` -- returns false for locked stages, true for the next available stage, false for already-completed stages
3. `canClaimReward()` -- returns true only when stage is completed but reward not claimed
4. `isTutorialComplete()` -- returns true only when all 8 stages completed and all rewards claimed
5. `selectTutorialMythic()` -- returns a valid ID from the pool, uses the rng parameter (seeded test)

### API Tests (via HTTP or integration test framework)

1. **GET /api/tutorial** -- returns default progress for new user (started: true after registration)
2. **POST /api/tutorial/complete-stage** (stage 1) -- succeeds after reporting `view_profile` action
3. **POST /api/tutorial/complete-stage** (stage 2 before stage 1) -- returns `TUTORIAL_STAGE_LOCKED`
4. **POST /api/tutorial/complete-stage** (stage 1 twice) -- returns `TUTORIAL_ALREADY_COMPLETE`
5. **POST /api/tutorial/complete-stage** (stage without meeting objective) -- returns `TUTORIAL_OBJECTIVE_NOT_MET`
6. **POST /api/tutorial/complete-stage** (all stages) -- verifies cumulative 12,800 Brains credited
7. **POST /api/tutorial/complete-stage** (stage 8) -- verifies mythic character in inventory, transaction record
8. **POST /api/tutorial/action** -- records action, repeat call is idempotent
9. **GET /api/user/me** -- includes `tutorial_completed` field after tutorial completion
10. **Concurrent completion** -- two simultaneous stage completion requests should not double-credit

### Edge Cases

- User completes campaign stages before starting the tutorial (still satisfies objectives)
- User already owns the tutorial mythic character before stage 8 (quantity increments)
- Empty `LOWER_TIER_MYTHIC_POOL` returns 500 error gracefully
- User registered before tutorial system deployed (no `tutorial_progress` row -- returns default state)

## Integration Points

### Mobile App (`apps/mobile/`)
- New screens: Tutorial overlay with Holland dialogue bubbles, stage progress tracker
- Must call `POST /api/tutorial/action` when user views character detail or profile
- Must show tutorial prompt to new users on first login
- Must display tutorial progress in user profile
- Holland NPC art must be added to R2 assets (Person 4 / content pipeline)

### Content Pipeline (`themes/zombie-waifus/`)
- Mythic characters must be created and seeded before the tutorial can award the stage 8 reward
- Holland NPC art needs to be generated (not a pullable character -- just an NPC portrait)
- `LOWER_TIER_MYTHIC_POOL` in `tutorial-config.ts` must be populated with actual mythic character IDs

### Existing Pull System
- Tutorial currency rewards are normal `free_currency` credited to the user's balance
- Players spend this currency through the existing `POST /api/pull` endpoint on the standard banner
- All tutorial-driven pulls go through normal gacha RNG, pity tracking, and history logging
- No changes to the pull system itself

### Campaign System
- Stages 5, 6, and 8 require campaign progress (stages 1-1, 1-3, 1-5)
- The campaign system must have at least chapter 1 (stages 1-1 through 1-5) seeded and playable
- No changes to the campaign system itself -- tutorial just queries `campaign_progress`

## Risks & Open Questions

### Critical Risks

1. **No mythic characters exist yet.** The current `characters.json` has only 20 common characters. Mythic characters must be created, their art generated, and the data seeded before the tutorial's stage 8 reward can function. Until then, the `LOWER_TIER_MYTHIC_POOL` array is empty and stage 8 completion will return a 500 error.

   **Mitigation:** Deploy the tutorial system with stages 1-7 functional. Stage 8 completion can be gated behind a feature flag or the empty pool check until mythics are seeded. The plan includes a clear 500 error response for this case.

2. **Campaign system dependency.** Stages 5, 6, and 8 require the campaign/battle system to be working with at least chapter 1 available. If campaign_progress table or stages are not yet populated, those tutorial stages will be uncompletable.

   **Mitigation:** Campaign/battle system is already partially implemented (migration `002_campaign_battle_system` exists). Verify chapter 1 stages are seeded and playable before deploying tutorial stages 5+.

### Open Questions (Require Human Decision)

1. **Should the tutorial be skippable?** Some gacha games let veteran players skip tutorials. If yes, what do they get? Full 12,800 Brains + mythic? Reduced rewards? Nothing?

2. **Which specific mythic characters go in the lower-tier pool?** This requires Person 4 to design 3-5 mythic characters that are intentionally the weakest mythics. Their IDs need to be added to `LOWER_TIER_MYTHIC_POOL`.

3. **Holland's character art.** Person 4 needs to generate Holland's NPC art. No code blocker -- the `art_url` field just needs to be updated when art is available.

4. **Tutorial replayability.** Should players be able to replay tutorial stages (without rewards) to re-read Holland's dialogue? Currently the plan is one-and-done.

5. **Tutorial for the Beginner Banner.** The existing "Summoner's First Rite" beginner banner (7 days, 50% discount) is a separate system. Should the tutorial direct players to use the beginner banner instead of the standard banner, or keep them separate? The current plan uses the standard banner.

6. **Rate limiting.** Should `/api/tutorial/complete-stage` have its own rate limit beyond the global 100/min? Completion is a low-frequency action so probably not needed.

## File Manifest

Files listed in creation/modification order:

### New Files
1. `zombie/packages/engine/src/tutorial.ts` -- tutorial types, constants, pure functions
2. `zombie/packages/engine/src/tutorial-config.ts` -- lower-tier mythic pool + selection function
3. `zombie/worker/src/db/migrations/003_tutorial_system.up.sql` -- tutorial tables + enum change
4. `zombie/worker/src/db/migrations/003_tutorial_system.down.sql` -- rollback migration
5. `zombie/worker/src/routes/tutorial.ts` -- tutorial API routes (GET, POST complete-stage, POST action)

### Modified Files
6. `zombie/packages/engine/src/types.ts` -- add `'tutorial_reward'` to TransactionType
7. `zombie/packages/engine/src/api-types.ts` -- add tutorial request/response types + error codes
8. `zombie/packages/engine/src/index.ts` -- add `export * from './tutorial'` and `export * from './tutorial-config'`
9. `zombie/worker/src/lib/validation.ts` -- add CompleteTutorialStageSchema, ReportTutorialActionSchema
10. `zombie/worker/src/index.ts` -- import and mount `tutorialRoutes` at `/api/tutorial`
11. `zombie/worker/src/routes/auth.ts` -- auto-create tutorial_progress row on registration
12. `zombie/worker/src/routes/user.ts` -- add `tutorial_completed` fields to GET /me response

### Test Files (to create)
13. `zombie/packages/engine/src/__tests__/tutorial.test.ts` -- engine pure function tests
