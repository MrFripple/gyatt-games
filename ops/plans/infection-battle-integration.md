# Plan: Infection Rescue Mission -- Battle Engine Integration

> Created: 2026-02-16
> Status: completed
> Priority: P1 (high)
> Estimated Size: L

## Summary

Migrate the infection rescue mission system from its custom inline enemy generation and plausibility-only validation to use the core battle engine (`simulateBattle()` / `simulateRealtimeBattle()`). This gives rescue missions the full battle feature set -- 2x2 formation grid, weakness break shields, chain attacks, ultimate abilities, synergy bonuses, boss phases, and server-side deterministic replay validation -- while preserving all infection-specific mechanics (3-stage progression, shard rewards, Feral Rage, Corruption Pulse, infected stat debuff).

## Research References

- `ops/plans/implement-infection-rescue-system.md` -- the original plan that built the infection system (status: completed)
- `ops/plans/implement-idle-gacha-battle-system.md` -- the campaign battle system plan (for pattern reference)
- `ops/plans/battle-system-missing-work-tracker.md` -- tracks missing battle features

## Prerequisites

- All 22 steps of the original infection plan must be complete (they are)
- Campaign battle start/complete pattern must be working (it is -- `worker/src/routes/campaign.ts`)
- The engine battle simulation must support boss phases with `enrage` behavior (it does)
- The engine must have `aoe_dot` boss behavior implemented (it does NOT -- this is a TODO in `battle-engine.ts` lines 1306-1308 and 2286-2288)

## Scope

### In Scope
1. New engine function `buildRescueStageData()` that converts infection enemies into `FullStageData`
2. New engine function `buildFeralBossStageData()` that converts the Feral boss into `FullStageData` with proper `BossPhase[]` and `BossBehavior[]`
3. Implement `aoe_dot` boss behavior in both `simulateBattle()` and `simulateRealtimeBattle()` (prerequisite for Corruption Pulse)
4. Apply `INFECTED_DEBUFF_PERCENT` (20% all stats) to infected team members during battle
5. Refactor `/rescue-mission/start` to use `createFormationUnits()`, `calculateSynergyBonuses()`, and `applySynergyBonuses()` from the engine
6. Refactor `/rescue-mission/complete` to run server-side battle replay for result validation
7. Add weakness shields to rescue enemies and the Feral boss
8. Convert custom star rating to engine's `calculateStarRating()` / `calculateRealtimeStarRating()`
9. Backward-compatible API response changes (add fields, never remove)

### Out of Scope
- Implementing `stealth`, `execute`, or `cleanse_debuffs` boss behaviors (not needed for Feral boss)
- Changing the infection trigger, timer, shard, or cleanse systems (they are fine)
- Mobile app battle UI changes (client already renders from `BattleEvent[]` -- the response shape change gives them richer data)
- Adding new rescue mission stages beyond the existing 3
- Multi-wave rescue missions (stages 1 and 2 remain single-wave)
- Chain attack configs per character (existing TODO, separate workstream)

## Implementation Steps

### Step 1: Implement `aoe_dot` Boss Behavior in Battle Engine

**Files to modify:**
- `zombie/packages/engine/src/battle-engine.ts` -- implement the `aoe_dot` case in both turn-based and realtime engines

**Details:**

The `aoe_dot` behavior is defined in `BossBehavior` as `{ type: 'aoe_dot'; damagePercent: number; element: Element }`. It should apply a percentage-based DoT to all alive player units each turn (turn-based) or at a fixed tick interval (realtime).

**Turn-based implementation** (around line 1306-1308, replacing the TODO):
```ts
case 'aoe_dot': {
  // Apply damagePercent% of each player unit's maxHp as damage
  for (const ally of aliveAllies) {
    const dotDamage = Math.floor(ally.maxHp * (behavior.damagePercent / 100))
    ally.currentHp = Math.max(0, ally.currentHp - dotDamage)
    events.push({
      type: 'status_tick',
      turn,
      sequence: events.length,
      actorId: bossUnit.id,
      targetId: ally.id,
      value: dotDamage,
      element: behavior.element,
      meta: { source: 'aoe_dot', behaviorName: 'Corruption Pulse' },
    })
    if (ally.currentHp <= 0) {
      ally.isAlive = false
      events.push({
        type: 'kill',
        turn,
        sequence: events.length,
        actorId: bossUnit.id,
        targetId: ally.id,
        meta: { source: 'aoe_dot' },
      })
    }
  }
  break
}
```

**Realtime implementation** (around line 2286-2288, replacing the TODO):
```ts
case 'aoe_dot': {
  // Apply damagePercent% of each player unit's maxHp as damage per tick
  for (const ally of aliveAllies) {
    const dotDamage = Math.floor(ally.maxHp * (behavior.damagePercent / 100))
    ally.currentHp = Math.max(0, ally.currentHp - dotDamage)
    events.push({
      type: 'status_tick',
      turn: 0,
      sequence: events.length,
      actorId: bossUnit.id,
      targetId: ally.id,
      value: dotDamage,
      element: behavior.element,
      elapsedMs: currentMs,
      meta: { source: 'aoe_dot' },
    })
    if (ally.currentHp <= 0) {
      ally.isAlive = false
      events.push({
        type: 'kill',
        turn: 0,
        sequence: events.length,
        actorId: bossUnit.id,
        targetId: ally.id,
        elapsedMs: currentMs,
        meta: { source: 'aoe_dot' },
      })
    }
  }
  break
}
```

Note: The `aoe_dot` fires once per boss phase transition check (once per turn in turn-based, once per boss action in realtime). The `damagePercent` for Corruption Pulse will be 5, meaning 5% of each ally's maxHp per application.

**Verification:** Add unit test in `packages/engine/src/__tests__/battle-engine.test.ts` with a boss that has an `aoe_dot` phase behavior, confirm all allies take damage each turn.

---

### Step 2: Add Infected Stat Debuff Support to Battle Engine

**Files to modify:**
- `zombie/packages/engine/src/battle-types.ts` -- add optional `preAppliedDebuffs` field to `FormationUnit` (or use `statusEffects`)
- `zombie/packages/engine/src/battle-engine.ts` -- apply the debuff at battle initialization

**Details:**

Infected characters in the rescue team should have a 20% reduction to all combat stats. There are two approaches:

**Preferred approach: Apply debuff as a permanent `StatusEffect` at initialization.**

The `StatusEffect` interface already supports `stat` and `value` fields. Add infected debuff as a set of permanent status effects (turnsRemaining = 999 so they never expire):

In `battle-engine.ts`, add a new helper function:
```ts
/**
 * Apply pre-battle stat debuffs (e.g., infection penalty) to formation units.
 * Modifies units in place by reducing stats and adding permanent status effects.
 */
function applyInfectedDebuffs(
  units: FormationUnit[],
  infectedCharacterIds: string[],
  debuffPercent: number,
): void {
  for (const unit of units) {
    if (!infectedCharacterIds.includes(unit.id)) continue

    const atkReduction = Math.floor(unit.atk * debuffPercent)
    const defReduction = Math.floor(unit.def * debuffPercent)
    const spdReduction = Math.floor(unit.spd * debuffPercent)
    const hpReduction = Math.floor(unit.maxHp * debuffPercent)

    unit.atk -= atkReduction
    unit.def -= defReduction
    unit.spd -= spdReduction
    unit.maxHp -= hpReduction
    unit.currentHp = unit.maxHp

    unit.statusEffects.push({
      id: 'infection-debuff',
      name: 'Feral Corruption',
      type: 'debuff',
      stat: 'atk',
      value: debuffPercent,
      turnsRemaining: 999,
    })
  }
}
```

This function is NOT called inside `simulateBattle()` directly -- it is called by the route handler BEFORE passing units to `simulateBattle()`. This keeps the engine pure (it receives pre-debuffed units).

**Important:** The infection route handler will need to identify which team members are infected (check `characterInfections` table for each team member). This data is already partially available since the handler already checks for Feral characters.

---

### Step 3: Create `buildRescueFullStageData()` Engine Functions

**Files to create/modify:**
- `zombie/packages/engine/src/infection.ts` -- add new functions that build `FullStageData` from rescue mission parameters

**Details:**

Add two new exported functions to `infection.ts`:

```ts
import type {
  FullStageData,
  EnemyData,
  BossData,
  BossPhase,
  WeaknessShield,
} from './battle-types'
import type { Element } from './types'

/**
 * Build FullStageData for rescue mission stages 1 and 2 (generic feral enemies).
 * Converts the inline RescueEnemy generation to standard battle engine input.
 */
export function buildRescueStageData(
  stage: 1 | 2,
  characterBaseStats: CombatStats,
  characterLevel: number,
  characterElement: Element,
  rng: () => number,
): FullStageData {
  const computed = computeCombatStats(characterBaseStats, characterLevel, 1)
  const scaleFactor = stage === 1 ? 0.6 : 0.75
  const count = stage === 1 ? 3 : 4

  const FERAL_NAMES_S1 = ['Shambling Husk', 'Hollow Walker', 'Rotting Sentinel', 'Mindless Revenant']
  const FERAL_NAMES_S2 = ['Nightmare Echo', 'Corrupted Memory', 'Shade Fragment', 'Feral Remnant', 'Void Husk']
  const names = stage === 1 ? FERAL_NAMES_S1 : FERAL_NAMES_S2
  const allElements: Element[] = ['decay', 'frost', 'flame', 'shadow', 'holy']

  const enemies: EnemyData[] = Array.from({ length: count }, (_, i) => {
    const elementIdx = Math.floor(rng() * allElements.length)
    const nameIdx = Math.floor(rng() * names.length)
    const variance = 0.9 + rng() * 0.2

    return {
      name: names[nameIdx],
      element: allElements[elementIdx],
      hp: Math.floor(computed.hp * scaleFactor * variance),
      atk: Math.floor(computed.atk * scaleFactor * variance),
      def: Math.floor(computed.def * scaleFactor * variance),
      spd: Math.floor(computed.spd * scaleFactor * variance),
    }
  })

  // Weakness shields: each enemy weak to a random element (not their own)
  const enemyWeaknessShields = enemies.map((e) => {
    const weakTo = allElements.filter((el) => el !== e.element)
    const shieldElement = weakTo[Math.floor(rng() * weakTo.length)]
    return { element: shieldElement, hp: stage === 1 ? 2 : 3 }
  })

  return {
    id: `rescue-stage-${stage}`,
    name: RESCUE_STAGE_NAMES[stage],
    type: stage === 1 ? 'normal' : 'elite',
    flavor_text: stage === 1
      ? 'Fight through the corrupted zone to reach your ally.'
      : 'The corruption grows stronger. Push through the nightmares.',
    recommended_power: Math.floor(computed.hp * scaleFactor * 0.8),
    stamina_cost: RESCUE_STAGE_STAMINA[stage],
    enemies,
    waves: 1,
    rewards: {
      first_clear: { gold: RESCUE_STAGE_GOLD },
      repeatable: { gold: RESCUE_STAGE_GOLD },
      star_3_bonus: {},
    },
    turnLimit: RESCUE_TURN_LIMIT,
    turnSoftLimit: Math.floor(RESCUE_TURN_LIMIT * 0.75),
    timeLimitMs: RESCUE_TIME_LIMIT_MS,
    timeSoftLimitMs: RESCUE_TIME_SOFT_LIMIT_MS,
    enemyWeaknessShields,
  }
}

/**
 * Build FullStageData for rescue mission stage 3 (Feral boss fight).
 * Maps Feral Rage to `enrage` BossBehavior and Corruption Pulse to `aoe_dot`.
 */
export function buildFeralBossStageData(
  characterId: string,
  characterName: string,
  element: Element,
  characterClass: string,
  baseStats: CombatStats,
  level: number,
  rank: number,
  skills: { name: string; type: string; description: string; multiplier: number; cooldown: number }[],
  rng: () => number,
): FullStageData {
  const computed = computeCombatStats(baseStats, level, rank)
  const FERAL_MULTIPLIER = 1.5

  // Build boss as BossData (compatible with createEnemyUnits)
  const boss: BossData = {
    name: `Feral ${characterName}`,
    element,
    hp: Math.floor(computed.hp * FERAL_MULTIPLIER),
    atk: Math.floor(computed.atk * FERAL_MULTIPLIER),
    def: Math.floor(computed.def * FERAL_MULTIPLIER),
    spd: Math.floor(computed.spd * FERAL_MULTIPLIER),
    skills: skills.map((s) => s.name),
    phases: [
      { phase: 1, name: 'Feral Awakening', hp_range: '100-60', behavior: 'enrage' },
      { phase: 2, name: 'Corruption Surge', hp_range: '60-30', behavior: 'aoe_dot' },
      { phase: 3, name: 'Death Throes', hp_range: '30-0', behavior: 'enrage+aoe_dot' },
    ],
  }

  // Structured boss phases for the battle engine
  const bossPhases: BossPhase[] = [
    {
      phase: 1,
      name: 'Feral Awakening',
      hpThreshold: 1.0,
      behaviors: [
        // Feral Rage: periodic ATK increase (mapped to enrage)
        { type: 'enrage', atkMultiplier: 1.10 },
      ],
      skillOverrides: skills.map((s) => ({
        name: s.name,
        type: s.type as 'passive' | 'active',
        description: s.description,
        multiplier: s.multiplier,
        cooldown: Math.max(1, Math.floor(s.cooldown / 2)),
        currentCooldown: 0,
      })),
    },
    {
      phase: 2,
      name: 'Corruption Surge',
      hpThreshold: 0.6,
      behaviors: [
        { type: 'enrage', atkMultiplier: 1.20 },
        // Corruption Pulse: AoE DoT to all player units
        { type: 'aoe_dot', damagePercent: 5, element: element as Element },
      ],
      skillOverrides: skills.map((s) => ({
        name: `Corrupted ${s.name}`,
        type: s.type as 'passive' | 'active',
        description: s.description,
        multiplier: s.multiplier * 1.2,
        cooldown: Math.max(1, Math.floor(s.cooldown / 2)),
        currentCooldown: 0,
      })),
    },
    {
      phase: 3,
      name: 'Death Throes',
      hpThreshold: 0.3,
      behaviors: [
        { type: 'enrage', atkMultiplier: 1.40 },
        { type: 'aoe_dot', damagePercent: 8, element: element as Element },
        { type: 'speed_boost', multiplier: 1.3 },
      ],
    },
  ]

  // Boss weakness shield: weak to the counter-element
  const COUNTER_ELEMENTS: Record<string, Element> = {
    decay: 'flame',
    frost: 'decay',
    flame: 'frost',
    shadow: 'holy',
    holy: 'shadow',
  }
  const bossWeakElement = COUNTER_ELEMENTS[element] ?? 'holy'

  return {
    id: `rescue-boss-${characterId}`,
    name: `The Anchor: Feral ${characterName}`,
    type: 'boss',
    flavor_text: `Your corrupted ally has gone fully feral. Break through and bring them back.`,
    recommended_power: Math.floor(computed.hp * FERAL_MULTIPLIER * 0.7),
    stamina_cost: RESCUE_STAGE_STAMINA[3],
    enemies: [], // Boss stages have no regular enemies
    boss,
    waves: 1,
    rewards: {
      first_clear: { gold: RESCUE_STAGE_GOLD },
      repeatable: { gold: RESCUE_STAGE_GOLD },
      star_3_bonus: {},
    },
    turnLimit: RESCUE_TURN_LIMIT,
    turnSoftLimit: Math.floor(RESCUE_TURN_LIMIT * 0.75),
    timeLimitMs: RESCUE_TIME_LIMIT_MS,
    timeSoftLimitMs: RESCUE_TIME_SOFT_LIMIT_MS,
    bossWeaknessShield: { element: bossWeakElement, hp: 5 },
    bossPhases,
  }
}
```

**Key design decisions:**
- `buildRescueStageData()` replaces `buildRescueMissionEnemies()` -- same stat scaling logic but outputs `FullStageData` instead of `RescueEnemy[]`
- `buildFeralBossStageData()` replaces `buildFeralBoss()` -- maps Feral Rage to `enrage` and Corruption Pulse to `aoe_dot`
- Boss phases at 100%, 60%, and 30% HP thresholds with escalating behaviors
- Phase 3 ("Death Throes") adds `speed_boost` for desperation flavor
- Weakness shields: regular enemies get 2-3 HP shields, boss gets 5 HP shield
- Boss weak element follows the element advantage chain (decay < flame, frost < decay, etc.)
- The old `buildFeralBoss()` and `buildRescueMissionEnemies()` functions are NOT removed yet (backward compat) -- they get `@deprecated` JSDoc tags

**Do NOT remove** the old `RescueEnemy` or `FeralBossData` types or the `buildFeralBoss()` / `buildRescueMissionEnemies()` functions in this step. They remain exported for backward compatibility. Mark them as `@deprecated`.

---

### Step 4: Add Rescue Mission Types to `api-types.ts`

**Files to modify:**
- `zombie/packages/engine/src/api-types.ts` -- add new response types for the richer rescue mission data

**Details:**

Add new types that reflect the enriched response shape:

```ts
/** Rescue mission start response — enriched with battle engine data */
export interface RescueMissionStartResponse {
  battle_id: string
  seed: number
  player_team: {
    id: string
    name: string
    element: string
    class: string
    rarity: string
    artFile: string
    position: string
    row: string
    maxHp: number
    currentHp: number
    atk: number
    def: number
    spd: number
    level: number
    skills: {
      name: string
      type: string
      description: string
      multiplier: number
      target?: string
      cooldown: number
      currentCooldown: number
    }[]
    statusEffects: { id: string; name: string; type: string; stat?: string; value: number; turnsRemaining: number }[]
    isInfected?: boolean
  }[]
  enemies: {
    id: string
    name: string
    element: string
    maxHp: number
    currentHp: number
    atk: number
    def: number
    spd: number
    level: number
    skills: { name: string; type: string; description: string; multiplier: number; cooldown: number; currentCooldown: number }[]
    isAlive: boolean
  }[]
  boss?: {
    id: string
    name: string
    element: string
    maxHp: number
    currentHp: number
    atk: number
    def: number
    spd: number
    level: number
    skills: { name: string; type: string; description: string; multiplier: number; cooldown: number; currentCooldown: number }[]
    isAlive: boolean
    phases: { phase: number; name: string; hpThreshold: number }[]
    weakness_shield?: { element: string; currentHp: number; maxHp: number }
  }
  weakness_shields: Record<string, { element: string; currentHp: number; maxHp: number }>
  stage_info: {
    stage_number: 1 | 2 | 3
    stage_name: string
    turn_limit: number
    turn_soft_limit: number
    time_limit_ms: number
    time_soft_limit_ms: number
    is_boss_stage: boolean
    waves: number
  }
  synergy_bonuses: {
    type: string
    description: string
    affected_unit_ids: string[]
    atkPercent?: number
    hpPercent?: number
    defPercent?: number
  }[]
  stamina_spent: number
  stamina_remaining: number
  infection_status: {
    shards_collected: number
    shards_required: number
    rescue_mission_clears: number
  }
}

/** Rescue mission complete response */
export interface RescueMissionCompleteResponse {
  result: 'victory' | 'defeat'
  stars: 0 | 1 | 2 | 3
  shards_earned: number
  total_shards: number
  shards_required: number
  can_cleanse: boolean
  rescue_mission_clears: number
  stage_rewards: {
    gold: number
  }
  /** Server-computed battle summary (new) */
  battle_summary?: {
    totalDamageDealt: number
    totalDamageReceived: number
    enemiesKilled: number
    weaknessBreaks: number
    chainAttacks: number
    ultimatesUsed: number
    mvp?: { unitId: string; unitName: string; damageContribution: number }
  }
  /** Whether server replay matched client result (new) */
  replay_validated: boolean
}
```

These types are additive only -- existing fields are preserved, new fields are optional where needed.

---

### Step 5: Refactor `/rescue-mission/start` Route

**Files to modify:**
- `zombie/worker/src/routes/infection.ts` -- rewrite the `/rescue-mission/start` handler to use engine functions

**Details:**

The handler currently (lines 503-886) builds enemies and player team manually. Refactor to:

1. **Load character and team data** (keep existing steps 1-8 unchanged -- validation, infection check, ownership, feral check, stamina check)

2. **Replace step 9 (enemy generation)** with calls to the new engine functions:
   ```ts
   import {
     buildRescueStageData,
     buildFeralBossStageData,
     RESCUE_TURN_LIMIT,
     RESCUE_TIME_LIMIT_MS,
     RESCUE_TIME_SOFT_LIMIT_MS,
     RESCUE_STAGE_STAMINA,
     RESCUE_STAGE_NAMES,
     RESCUE_STAGE_GOLD,
     INFECTED_DEBUFF_PERCENT,
   } from '@zombie-gacha/engine'
   import {
     createFormationUnits,
     calculateSynergyBonuses,
     applySynergyBonuses,
   } from '@zombie-gacha/engine'
   import { createEnemyUnits } from '@zombie-gacha/engine'
   import type { TeamCharacter, FullStageData, FormationUnit } from '@zombie-gacha/engine'
   ```

3. **Build `FullStageData`:**
   ```ts
   let stageData: FullStageData
   if (stage === 3) {
     stageData = buildFeralBossStageData(
       infection.character_id,
       infectedChar.name,
       charElement as Element,
       charClass,
       baseStats,
       charLevel,
       1, // rank
       skills,
       secureRandom,
     )
   } else {
     stageData = buildRescueStageData(
       stage,
       baseStats,
       charLevel,
       charElement as Element,
       secureRandom,
     )
   }
   ```

4. **Replace step 10 (player team building)** with `createFormationUnits()`:
   ```ts
   // Build TeamCharacter[] from owned chars (standard format)
   const teamCharacters: TeamCharacter[] = ownedChars.map((ch) => {
     const stats = (ch.c_stats_json as { stats?: CombatStats; skills?: SkillInput[] } | null) ?? {}
     const bs = stats.stats ?? { hp: 500, atk: 100, def: 50, spd: 70 }
     const levelMult = 1 + (ch.level - 1) * 0.025

     return {
       id: ch.character_id,
       name: ch.c_name,
       element: (ch.c_element ?? 'decay') as Element,
       class: (ch.c_class ?? 'dps') as CharacterClass,
       rarity: ch.c_rarity ?? 'common',
       artFile: '', // not needed for server-side
       level: ch.level,
       rank: ch.c_rank ?? 1,
       stats: {
         hp: Math.floor(bs.hp * levelMult),
         atk: Math.floor(bs.atk * levelMult),
         def: Math.floor(bs.def * levelMult),
         spd: Math.floor(bs.spd * levelMult),
       },
       skills: (stats.skills ?? []).map(s => ({
         name: s.name,
         type: s.type as 'passive' | 'active',
         description: s.description,
         multiplier: s.multiplier,
         target: s.target,
       })),
     }
   })

   // Create formation units with proper positions
   const formationUnits = createFormationUnits(teamCharacters, formation)

   // Calculate and apply synergy bonuses
   const synergyBonuses = calculateSynergyBonuses(formationUnits)
   const boostedUnits = applySynergyBonuses(formationUnits, synergyBonuses)
   ```

5. **Check for infected team members and apply debuff:**
   ```ts
   // Check which team members are currently infected (not the rescue target, but other infected chars)
   const teamInfections = await db.select({ character_id: characterInfections.character_id })
     .from(characterInfections)
     .where(and(
       eq(characterInfections.user_id, userId),
       eq(characterInfections.status, 'infected'),
       inArray(characterInfections.character_id, team_ids),
     ))
   const infectedTeamIds = teamInfections.map(t => t.character_id)

   // Apply infection debuff (20% all stats) to infected team members
   if (infectedTeamIds.length > 0) {
     applyInfectedDebuffs(boostedUnits, infectedTeamIds, INFECTED_DEBUFF_PERCENT)
   }
   ```

6. **Build enemy units using `createEnemyUnits()`:**
   ```ts
   const enemyUnits = createEnemyUnits(stageData)
   ```

7. **Build enriched response** with `FormationUnit`-shaped player data and `BattleUnit`-shaped enemy data (see response types from Step 4).

8. **Atomic transaction** remains the same structure -- deduct stamina, create battle session, claim idempotency key. The `team_json` and `enemy_json` stored in `battleSessions` now contain the richer shapes.

**Key changes to the response:**
- `player_team` items now include `position`, `row`, `maxHp`, `currentHp`, `statusEffects`, `isAlive` (FormationUnit shape)
- `enemies` items now include `maxHp`, `currentHp`, `skills`, `isAlive` (BattleUnit shape)
- New `boss` field with phases and weakness shield (instead of flat `is_feral_boss` / `feral_rage` / `corruption_pulse`)
- New `weakness_shields` map
- New `synergy_bonuses` array
- `stage_info` now includes `turn_soft_limit` and `waves`

**Backward compatibility:** The old flat fields (`is_feral_boss`, `feral_rage`, `corruption_pulse`) are removed from the enemy response since the mobile client should now read boss data from the new structured `boss` field. If backward compat is strictly required, they can be kept temporarily.

---

### Step 6: Refactor `/rescue-mission/complete` Route

**Files to modify:**
- `zombie/worker/src/routes/infection.ts` -- rewrite the `/rescue-mission/complete` handler to add server-side replay

**Details:**

The handler currently (lines 892-1080) does basic plausibility checks. Refactor to:

1. **Keep existing steps 1-6** (validation, session load, seed match, infection load, plausibility check)

2. **Add server-side battle replay** (after step 6):
   ```ts
   // 7. Server-side battle replay for validation
   const { mulberry32 } = await import('@zombie-gacha/engine')

   // Reconstruct FullStageData from session data
   // The session stores enemy_json which has the full enemy data
   // and team_json which has the full team data with positions

   const sessionTeam = session.team_json as FormationUnit[]
   const sessionEnemies = session.enemy_json as BattleUnit[]

   // Reconstruct the stageData from the session
   // We need to rebuild FullStageData from stored session data
   // Store stageData in battle_session (see Step 7 for schema change)
   const sessionStageData = session.stage_data_json as FullStageData

   // Create seeded RNG from the stored seed
   const replayRng = mulberry32(session.seed)

   let replayResult: BattleResult | RealtimeBattleResult
   let replayValidated = false

   if (time_elapsed_ms != null) {
     // Realtime battle replay
     replayResult = simulateRealtimeBattle(sessionTeam, sessionStageData, replayRng)
     // Validate: server result must match client claim
     replayValidated = (replayResult.status === 'victory') === (result === 'victory')
       && Math.abs(replayResult.alliesSurvived - allies_survived) <= 1
   } else {
     // Turn-based battle replay
     replayResult = simulateBattle(sessionTeam, sessionStageData, replayRng)
     replayValidated = (replayResult.status === 'victory') === (result === 'victory')
       && Math.abs(replayResult.alliesSurvived - allies_survived) <= 1
   }

   // Use server-computed star rating (authoritative)
   const serverStars = replayResult.stars
   ```

3. **Replace custom star rating** with the server replay result:
   ```ts
   // Server is authoritative on stars
   const stars = replayValidated ? serverStars : 0
   ```

4. **If replay does not validate**, log a warning but still accept the result (soft enforcement initially):
   ```ts
   if (!replayValidated) {
     logger.warn({
       userId,
       battleId: battle_id,
       clientResult: result,
       serverResult: replayResult.status,
       clientSurvived: allies_survived,
       serverSurvived: replayResult.alliesSurvived,
     }, 'Rescue mission replay mismatch - accepting client result (soft enforcement)')
     // In soft enforcement mode, trust the client but log the mismatch
     // After monitoring shows replays are stable, switch to hard enforcement
   }
   ```

5. **Award rewards using server-authoritative stars** (keep existing shard + gold logic)

6. **Include battle summary in response:**
   ```ts
   return c.json({
     ok: true,
     data: {
       result,
       stars,
       shards_earned: shardsEarned,
       total_shards: totalShards,
       shards_required: shardsRequired,
       can_cleanse: totalShards >= shardsRequired,
       rescue_mission_clears: rescueClears,
       stage_rewards: { gold: goldReward },
       battle_summary: replayResult.summary,
       replay_validated: replayValidated,
     },
   })
   ```

---

### Step 7: Store `stage_data_json` in Battle Sessions

**Files to modify:**
- `zombie/worker/src/db/schema.ts` -- add `stage_data_json` column to `battleSessions`
- `zombie/worker/src/db/migrations/010_rescue_battle_integration.up.sql` -- migration
- `zombie/worker/src/db/migrations/010_rescue_battle_integration.down.sql` -- rollback

**Details:**

The `/rescue-mission/complete` handler needs the full `FullStageData` to replay the battle. Currently only `team_json` and `enemy_json` are stored. Add a new JSONB column:

**Schema change in `schema.ts`:**
```ts
// In battleSessions table definition, add:
stage_data_json: jsonb('stage_data_json'),
```

**Migration `010_rescue_battle_integration.up.sql`:**
```sql
-- Add stage_data_json to battle_sessions for server-side replay
ALTER TABLE battle_sessions ADD COLUMN stage_data_json JSONB;

-- Backfill is not needed: only new rescue missions will use replay.
-- Existing sessions with NULL stage_data_json will skip replay validation.
```

**Migration `010_rescue_battle_integration.down.sql`:**
```sql
ALTER TABLE battle_sessions DROP COLUMN IF EXISTS stage_data_json;
```

**Update `/rescue-mission/start`** to store the `FullStageData`:
```ts
await tx.insert(battleSessions).values({
  id: battleId,
  user_id: userId,
  stage_id: `rescue-${infection_id}-${stage}`,
  team_json: boostedUnits,    // FormationUnit[] (with debuffs applied)
  enemy_json: enemyUnits,     // BattleUnit[] from createEnemyUnits()
  stage_data_json: stageData, // FullStageData for replay
  seed,
  status: 'in_progress',
  stamina_spent: staminaCost,
})
```

**Update `/rescue-mission/complete`** to handle missing `stage_data_json` gracefully:
```ts
const sessionStageData = session.stage_data_json as FullStageData | null
if (!sessionStageData) {
  // Legacy session without stage data -- skip replay, use client result
  replayValidated = true
  // Fall back to custom star rating
}
```

**Note:** The migration number (010) should be verified -- check the latest migration number in `worker/src/db/migrations/` and use the next sequential number.

---

### Step 8: Update Campaign `/start` and `/complete` to Also Store `stage_data_json`

**Files to modify:**
- `zombie/worker/src/routes/campaign.ts` -- store `stage_data_json` in battle session creation

**Details:**

For consistency and future server-side replay of campaign battles, update the campaign start handler to also store `stage_data_json`. This is a small opportunistic improvement.

In the campaign `/start` transaction, add:
```ts
await tx.insert(battleSessions).values({
  id: battleId,
  user_id: userId,
  stage_id: stage_id,
  team_json: playerTeam,
  enemy_json: enemyResponse,
  stage_data_json: {
    ...stage,
    turnLimit: stage.turn_limit,
    turnSoftLimit: softTurnLimit,
    timeLimitMs,
    timeSoftLimitMs,
  },
  seed,
  status: 'in_progress',
  stamina_spent: stage.stamina_cost,
})
```

This step is optional but recommended since it enables campaign replay validation later with zero additional migration work.

---

### Step 9: Export New Functions from Engine Index

**Files to modify:**
- `zombie/packages/engine/src/index.ts` -- ensure new exports are available

**Details:**

Verify that `infection.ts` is already re-exported from `index.ts` (it is). The new functions (`buildRescueStageData`, `buildFeralBossStageData`) are automatically available since `infection.ts` is barrel-exported. No changes needed if `infection.ts` is already in the barrel export.

However, verify that `mulberry32` is exported from the engine for the replay RNG. Check if it is currently exported:

```ts
// In battle-engine.ts or rng.ts -- mulberry32 must be exported
export function mulberry32(seed: number): () => number {
  // ...
}
```

If `mulberry32` is not exported from the engine's `index.ts`, add it.

---

### Step 10: Update Validation Schemas

**Files to modify:**
- `zombie/worker/src/lib/validation.ts` -- update `RescueMissionCompleteSchema` if needed

**Details:**

The existing `RescueMissionCompleteSchema` already accepts `turns_used` (optional), `allies_survived`, `seed`, and `time_elapsed_ms` (optional). No schema changes are needed for the complete endpoint.

However, verify the start schema still matches. The `RescueMissionStartSchema` currently requires:
- `infection_id: z.string()`
- `stage: z.union([z.literal(1), z.literal(2), z.literal(3)])`
- `team_ids: z.array(z.string()).length(4)` with uniqueness refine
- `formation: z.record(z.string(), z.enum([...]))`
- `idempotency_key: z.string().optional()`

This schema does not need changes.

---

### Step 11: Deprecate Old Functions and Types

**Files to modify:**
- `zombie/packages/engine/src/infection.ts` -- add `@deprecated` JSDoc to old functions

**Details:**

Add deprecation notices to the old functions that are superseded but not removed:

```ts
/**
 * @deprecated Use `buildRescueStageData()` instead. This function returns flat
 * `RescueEnemy[]` objects that are not compatible with the battle engine.
 * Kept for backward compatibility during migration.
 */
export function buildRescueMissionEnemies(...): RescueEnemy[] { ... }

/**
 * @deprecated Use `buildFeralBossStageData()` instead. This function returns
 * `FeralBossData` which is not compatible with the battle engine's `BossData`.
 * Kept for backward compatibility during migration.
 */
export function buildFeralBoss(...): FeralBossData { ... }
```

Also deprecate the types:
```ts
/** @deprecated Use `EnemyData` from battle-types.ts instead */
export interface RescueEnemy { ... }

/** @deprecated Use `BossData` + `BossPhase[]` from battle-types.ts instead */
export interface FeralBossData { ... }
```

---

### Step 12: Remove Custom Helpers from Infection Route

**Files to modify:**
- `zombie/worker/src/routes/infection.ts` -- remove or deprecate inline helpers

**Details:**

The route file currently has these inline helpers that should be removed or replaced:

1. **`calculateStarRating()`** (lines 488-497) -- replaced by engine's `calculateStarRating()` from `battle-engine.ts` (or server replay's `.stars`). Remove the local function.

2. **`generateBattleSeed()`** (lines 478-483) -- this likely duplicates the one in campaign.ts. If it is identical, extract to a shared utility in `lib/` or import from wherever campaign uses it. If campaign also has its own inline `generateBattleSeed()`, consolidate both into `lib/battle-utils.ts`.

Check if `generateBattleSeed` already exists as a shared function. If not, create:

```ts
// worker/src/lib/battle-utils.ts
import { secureRandom } from './validation'

/** Generate a numeric seed for deterministic battle replay */
export function generateBattleSeed(): number {
  return Math.floor(secureRandom() * 2147483647)
}
```

Then import from both `campaign.ts` and `infection.ts`.

---

## Database Changes

### New Column

| Table | Column | Type | Default | Notes |
|-------|--------|------|---------|-------|
| `battle_sessions` | `stage_data_json` | `JSONB` | `NULL` | Stores `FullStageData` for server-side replay. Nullable for backward compat with existing sessions. |

### Migration

**File:** `worker/src/db/migrations/010_rescue_battle_integration.up.sql`
```sql
-- Store FullStageData for server-side battle replay validation
ALTER TABLE battle_sessions ADD COLUMN stage_data_json JSONB;
```

**File:** `worker/src/db/migrations/010_rescue_battle_integration.down.sql`
```sql
ALTER TABLE battle_sessions DROP COLUMN IF EXISTS stage_data_json;
```

**Verify migration number:** Check `ls worker/src/db/migrations/` for the latest number and increment.

## API Changes

### `POST /api/infection/rescue-mission/start`

**Request:** No changes to the request schema.

**Response changes (additive):**

| Field | Change | Notes |
|-------|--------|-------|
| `player_team[].position` | **Added** | Formation position (`front_left`, etc.) |
| `player_team[].row` | **Added** | Formation row (`front`, `back`) |
| `player_team[].maxHp` | **Added** | Max HP (was implicit from `stats.hp`) |
| `player_team[].currentHp` | **Added** | Current HP (= maxHp at start) |
| `player_team[].statusEffects` | **Added** | Array of status effects (includes infection debuff if applicable) |
| `player_team[].isAlive` | **Added** | Always `true` at start |
| `player_team[].isInfected` | **Added** | `true` if character has infection debuff |
| `player_team[].stats` | **Removed** | Replaced by flat `maxHp`/`atk`/`def`/`spd` fields (breaking for mobile) |
| `enemies[].maxHp` | **Added** | Replaces `hp` (keeping `hp` as alias) |
| `enemies[].currentHp` | **Added** | = maxHp at start |
| `enemies[].skills` | **Added** | Enemy skill data |
| `enemies[].isAlive` | **Added** | Always `true` at start |
| `enemies[].is_feral_boss` | **Removed** | Superseded by `boss` field |
| `enemies[].feral_rage` | **Removed** | Superseded by `boss.phases` |
| `enemies[].corruption_pulse` | **Removed** | Superseded by `boss.phases` |
| `boss` | **Added** | Boss data with phases and weakness shield (stage 3 only) |
| `weakness_shields` | **Added** | Map of enemy ID to weakness shield data |
| `synergy_bonuses` | **Added** | Array of synergy bonuses applied to player team |
| `stage_info.turn_soft_limit` | **Added** | Soft turn limit for 3-star rating |
| `stage_info.waves` | **Added** | Number of waves (always 1 for rescue) |

**IMPORTANT BREAKING CHANGE:** The `player_team[].stats` nested object is replaced by flat fields on the BattleUnit shape. The mobile client must update its rescue mission battle UI to read from the new fields. This should be coordinated with Person 3 (mobile). Alternatively, include BOTH the old `stats` object and the new flat fields for a transition period.

### `POST /api/infection/rescue-mission/complete`

**Request:** No changes.

**Response changes (additive):**

| Field | Change | Notes |
|-------|--------|-------|
| `battle_summary` | **Added** | Server-computed battle summary stats |
| `replay_validated` | **Added** | Whether server replay matched client result |

## Engine Package Changes

### New Functions in `infection.ts`

| Function | Signature | Purpose |
|----------|-----------|---------|
| `buildRescueStageData` | `(stage: 1\|2, baseStats: CombatStats, level: number, element: Element, rng: () => number) => FullStageData` | Build standard FullStageData for rescue stages 1-2 |
| `buildFeralBossStageData` | `(charId: string, name: string, element: Element, class: string, baseStats: CombatStats, level: number, rank: number, skills: SkillInput[], rng: () => number) => FullStageData` | Build FullStageData with boss phases for stage 3 |

### New Helper in `battle-engine.ts`

| Function | Signature | Purpose |
|----------|-----------|---------|
| `applyInfectedDebuffs` | `(units: FormationUnit[], infectedIds: string[], debuffPercent: number) => void` | Apply stat reduction to infected team members before battle |

### Modified in `battle-engine.ts`

| Change | Location | Description |
|--------|----------|-------------|
| Implement `aoe_dot` case | `simulateBattle()` ~line 1306 | Apply % maxHp damage to all allies |
| Implement `aoe_dot` case | `simulateRealtimeBattle()` ~line 2286 | Same for realtime |

### Deprecated (not removed)

| Item | File | Replacement |
|------|------|-------------|
| `buildRescueMissionEnemies()` | `infection.ts` | `buildRescueStageData()` |
| `buildFeralBoss()` | `infection.ts` | `buildFeralBossStageData()` |
| `RescueEnemy` interface | `infection.ts` | `EnemyData` from `battle-types.ts` |
| `FeralBossData` interface | `infection.ts` | `BossData` + `BossPhase[]` from `battle-types.ts` |

## Security Considerations

1. **RNG compliance:** `buildRescueStageData()` and `buildFeralBossStageData()` require an `rng` parameter with no default. The worker passes `secureRandom` for enemy generation (crypto-safe). The battle replay uses `mulberry32(seed)` (deterministic seeded RNG) -- this is correct per SECURITY.md since battle simulation is seeded, not gacha.

2. **Server-side replay validation:** The new `/complete` handler runs `simulateBattle()` server-side with the stored seed. This is a major security improvement -- currently the server trusts the client's victory/defeat claim with only basic plausibility checks. With replay, the server can detect cheated results.

3. **Soft enforcement first:** The plan uses soft enforcement (log mismatches, accept client result) initially. This prevents false-positive rejections while the replay system is validated. Switch to hard enforcement after monitoring confirms replay accuracy.

4. **Atomic transactions:** No changes to the transaction pattern. Stamina deduction, session creation, and idempotency key claiming remain atomic.

5. **JSONB parsing safety:** `stage_data_json` is read from the DB with a fallback: `session.stage_data_json as FullStageData | null`. If null (legacy session), replay is skipped.

6. **No new attack surfaces:** The response contains more data (weakness shields, synergy bonuses, battle summary) but none of it is secret. Enemy compositions and boss phases are meant to be known to the player.

## Testing Strategy

### Unit Tests (Engine)

1. **`aoe_dot` behavior test** (`packages/engine/src/__tests__/battle-engine.test.ts`):
   - Create a boss with `aoe_dot` behavior at phase 2 (60% HP)
   - Simulate battle, verify all allies take `damagePercent%` HP damage each turn after phase transition
   - Verify kills from aoe_dot are logged correctly

2. **`buildRescueStageData()` test** (`packages/engine/src/__tests__/infection.test.ts`):
   - Verify output conforms to `FullStageData` shape
   - Verify enemy count (3 for stage 1, 4 for stage 2)
   - Verify stat scaling matches old `buildRescueMissionEnemies()` output
   - Verify weakness shields are generated for each enemy
   - Verify deterministic output with seeded RNG

3. **`buildFeralBossStageData()` test** (`packages/engine/src/__tests__/infection.test.ts`):
   - Verify output has boss with 3 phases
   - Verify phase 1 has enrage behavior
   - Verify phase 2 has enrage + aoe_dot behaviors
   - Verify phase 3 has enrage + aoe_dot + speed_boost
   - Verify boss stats are 1.5x computed stats
   - Verify boss weakness shield element follows counter-element chain
   - Verify skills have halved cooldowns

4. **Infected debuff test** (`packages/engine/src/__tests__/battle-engine.test.ts`):
   - Apply `applyInfectedDebuffs()` to 1 of 4 units
   - Verify only the infected unit has 20% reduced stats
   - Verify infection debuff status effect is added

5. **Server replay determinism test** (`packages/engine/src/__tests__/battle-engine.test.ts`):
   - Run `simulateBattle()` twice with the same seed
   - Verify identical `BattleResult` output
   - Run `simulateRealtimeBattle()` twice with the same seed
   - Verify identical `RealtimeBattleResult` output

### Integration Tests (Route)

6. **`/rescue-mission/start` response shape test:**
   - POST with valid infection_id and team
   - Verify response includes `weakness_shields`, `synergy_bonuses`, `boss` (stage 3)
   - Verify `player_team` items have `position`, `row`, `maxHp`, `statusEffects`

7. **`/rescue-mission/complete` replay validation test:**
   - Start a mission, get seed
   - Complete with matching result -- verify `replay_validated: true`
   - Complete with mismatched result -- verify `replay_validated: false` but still 200 OK (soft enforcement)

### Edge Cases

8. **All 4 team members are infected** -- verify all get 20% debuff
9. **No team members are infected** -- verify no debuffs applied
10. **Legacy battle session without `stage_data_json`** -- verify complete still works (skips replay)
11. **Boss dies in phase 1 before phase 2 aoe_dot triggers** -- no aoe_dot damage
12. **All allies killed by aoe_dot** -- defeat, 0 stars

## Integration Points

### Mobile App (Person 3)

The enriched `/rescue-mission/start` response changes the shape of player_team and enemies. The mobile battle UI reads these to initialize the battle store. Changes needed:

1. **Player team initialization:** Read `maxHp`, `currentHp`, `position`, `row`, `statusEffects` from the response instead of computing them client-side
2. **Enemy initialization:** Read `skills`, `maxHp`, `currentHp` from the response
3. **Boss data:** Use the new `boss` field with `phases` and `weakness_shield` instead of flat `is_feral_boss` / `feral_rage` / `corruption_pulse`
4. **Weakness shields:** Initialize from the `weakness_shields` map in the response
5. **Synergy bonuses:** Display synergy bonus descriptions from the response

**Recommendation:** Ship the API changes first with a transition period where BOTH old and new fields are returned. Mobile updates in the next sprint.

### Content Pipeline (Person 4)

No impact. The theme JSON data (characters.json, stages.json) is not involved in rescue mission enemy generation -- enemies are dynamically generated from the infected character's stats.

### Monetization (Person 5)

No impact. Shard purchases, ward purchases, and timer extensions are untouched. The cleanse endpoint is untouched.

## Risks & Open Questions

### Risks

1. **`aoe_dot` balance:** The 5% per-turn damage in phase 2 and 8% in phase 3 may be too punishing or too weak. Will need playtesting. These constants should be easy to tune since they are in the `buildFeralBossStageData()` function.

2. **Replay determinism:** If `simulateBattle()` has any non-deterministic behavior (floating point ordering, map iteration order), replays will not match client results. The soft enforcement mode mitigates this risk. Run determinism tests extensively before switching to hard enforcement.

3. **Performance of server-side replay:** `simulateBattle()` processes all turns server-side. For a 20-turn battle with 4 allies vs 4 enemies, this should be fast (<10ms). But monitor Fly.io CPU usage after deploy.

4. **Mobile breaking change:** The response shape change for `player_team` (flat stats vs nested `stats` object) could break existing mobile clients. Mitigation: include BOTH during transition period.

5. **Migration number collision:** Migration 010 may already be taken. Verify before writing the file.

### Open Questions

1. **Hard enforcement timeline:** When should we switch from soft (log mismatch, accept client) to hard (reject mismatched results)? Recommendation: after 2 weeks of monitoring with zero false positives.

2. **Should campaign also get server-side replay?** The `stage_data_json` column supports this. Implementing campaign replay is out of scope for this plan but would follow the same pattern.

3. **Should weakness shields on rescue enemies be element-counter-based (fire enemy weak to frost) or random?** Current plan uses random non-self elements. Counter-element would be more strategic.

4. **Transition period duration:** How long to maintain both old and new response fields for mobile backward compatibility? Recommendation: until the next mobile release ships and the old app version is at <5% of DAU.

5. **Should infected team members be visually marked in the battle UI?** The `isInfected` flag is returned but the mobile client would need to render it (e.g., purple tint on portrait). This is a mobile-side decision.

## File Manifest

Listed in implementation order:

| # | File | Action | Step |
|---|------|--------|------|
| 1 | `zombie/packages/engine/src/battle-engine.ts` | Modify -- implement `aoe_dot` in both turn-based and realtime | Step 1 |
| 2 | `zombie/packages/engine/src/battle-engine.ts` | Modify -- add `applyInfectedDebuffs()` helper | Step 2 |
| 3 | `zombie/packages/engine/src/infection.ts` | Modify -- add `buildRescueStageData()` and `buildFeralBossStageData()` | Step 3 |
| 4 | `zombie/packages/engine/src/infection.ts` | Modify -- deprecate old functions and types | Step 11 |
| 5 | `zombie/packages/engine/src/api-types.ts` | Modify -- add `RescueMissionStartResponse` and `RescueMissionCompleteResponse` | Step 4 |
| 6 | `zombie/packages/engine/src/index.ts` | Verify -- ensure `mulberry32` is exported | Step 9 |
| 7 | `zombie/worker/src/db/schema.ts` | Modify -- add `stage_data_json` column to `battleSessions` | Step 7 |
| 8 | `zombie/worker/src/db/migrations/010_rescue_battle_integration.up.sql` | Create | Step 7 |
| 9 | `zombie/worker/src/db/migrations/010_rescue_battle_integration.down.sql` | Create | Step 7 |
| 10 | `zombie/worker/src/lib/battle-utils.ts` | Create -- shared `generateBattleSeed()` | Step 12 |
| 11 | `zombie/worker/src/routes/infection.ts` | Modify -- refactor `/rescue-mission/start` | Step 5 |
| 12 | `zombie/worker/src/routes/infection.ts` | Modify -- refactor `/rescue-mission/complete` | Step 6 |
| 13 | `zombie/worker/src/routes/infection.ts` | Modify -- remove custom `calculateStarRating()` and inline `generateBattleSeed()` | Step 12 |
| 14 | `zombie/worker/src/routes/campaign.ts` | Modify -- store `stage_data_json` in battle session (optional) | Step 8 |
| 15 | `zombie/worker/src/lib/validation.ts` | Verify -- no schema changes needed | Step 10 |
| 16 | `zombie/packages/engine/src/__tests__/battle-engine.test.ts` | Modify -- add aoe_dot, infected debuff, and replay determinism tests | Steps 1, 2 |
| 17 | `zombie/packages/engine/src/__tests__/infection.test.ts` | Modify -- add tests for new builder functions | Step 3 |
