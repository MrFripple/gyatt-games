# Plan: Idle Gacha Battle System

> Created: 2026-02-15
> Status: in-progress
> Priority: P0 (critical)
> Estimated Size: XL

## Summary

Build the full server-authoritative battle system: a deterministic turn-based combat engine with SPD-based turn order, weakness break mechanic, formation grid, chain/follow-up attacks, ultimate charge system, and a tagged battle event system that enables client-side juice rendering. This is the core gameplay loop that everything else (campaign progression, idle rewards, equipment, tower, PvP) depends on. The engine runs pure functions shared between client and server; the server validates battle outcomes and awards rewards.

## Research References

- `ops/research/idle-gacha-fighter-battle-systems.md` -- full analysis of AFK Arena, NIKKE, Epic Seven, HSR, Counterside, Arknights, Reverse:1999
- `zombie/docs/implementation/IMPL_COMBAT_SYSTEM.md` -- existing turn-based design spec
- `zombie/docs/implementation/IMPL_CAMPAIGN_STAGES.md` -- 60 stages, 3 chapters, boss mechanics
- `zombie/docs/implementation/IMPL_CHARACTER_PROGRESSION.md` -- leveling, rank-up, stat formulas
- `zombie/docs/implementation/IMPL_IDLE_REWARDS.md` -- offline rewards tied to highest stage cleared
- `zombie/themes/zombie-waifus/balance.json` -- damage formula, stat scaling, synergy bonuses
- `zombie/themes/zombie-waifus/stages.json` -- full Chapter 1 stage data with enemy compositions
- `zombie/themes/zombie-waifus/characters.json` -- 20 characters with stats and skills

## Prerequisites

- Auth system (complete -- JWT + refresh tokens)
- Pull system (complete -- characters in DB)
- Inventory system (complete -- user owns characters)
- Character data seeded in Postgres (complete -- 20 characters from characters.json)
- Stage data seeded or loadable (NOT YET -- stages.json exists but no seeding to DB; plan addresses this)

## Scope

### In Scope

1. Full battle simulation engine (pure functions in `packages/engine/src/`)
2. Turn resolution loop with SPD-based turn order
3. Skill system with cooldowns (basic, ability, ultimate)
4. Ultimate charge mechanic (energy from dealing/taking damage)
5. Weakness break system (element shields on enemies, break = stun + debuff)
6. 2x2 formation grid (front row absorbs damage, back row protected)
7. Follow-up / chain attack triggers
8. Synergy bonuses (element-based and balanced team)
9. Boss phase transitions
10. Star rating calculation
11. Battle event tagging system (for client-side juice: hitstop, shake, zoom, slow-mo)
12. Deterministic seeded RNG for replay validation
13. Worker API endpoints: campaign/start, campaign/complete, campaign/progress, campaign/claim-milestone
14. Database migration: battle_sessions, user_stage_progress, user_progress, user_chapter_milestones
15. Stage data loading (from theme JSON, seeded to DB or loaded at runtime)
16. Stamina system (deduct on start, no loss on defeat)
17. Speed tier unlocks (1x/2x/3x/skip as campaign milestones)
18. Battle replay seed system (RNG seed for deterministic replay)
19. Offline battle simulation (idle stage progress with loot)
20. Battle log generation for replay and high-speed readability

### Out of Scope

- Mobile client rendering / animations / UI (separate mobile agent workstream)
- Sound effects / voice lines during battle (separate audio plan)
- Equipment system (separate plan; stat contributions are modeled as inputs)
- PvP arena
- Tower / Endless Spire
- Guild raids
- Hard mode campaign
- Auto-repeat farming (needs stamina refill logic, separate)
- Skip tickets

## Implementation Steps

### Step 1: Define Battle Engine Types

**Files to create/modify:**
- `zombie/packages/engine/src/battle-types.ts` -- extend existing types

**Details:**

Extend the existing `battle-types.ts` with new types for the full battle system. The file already has `BattleUnit`, `SkillData`, `StatusEffect`, `StageData`, etc. Add the following:

```ts
// --- Formation ---

/** Position in the 2x2 formation grid */
export type FormationPosition = 'front_left' | 'front_right' | 'back_left' | 'back_right'

/** Formation row determines damage targeting */
export type FormationRow = 'front' | 'back'

/** A unit placed in formation (extends BattleUnit with position) */
export interface FormationUnit extends BattleUnit {
  position: FormationPosition
  row: FormationRow
}

// --- Ultimate / Energy ---

/** Energy meter state for ultimate charge */
export interface EnergyState {
  current: number
  max: number
  /** Energy gained per point of damage dealt */
  onDealDamageRate: number
  /** Energy gained per point of damage taken */
  onTakeDamageRate: number
}

// --- Weakness Break ---

/** Element shield on an enemy unit */
export interface WeaknessShield {
  element: Element
  /** Current shield HP (0 = broken) */
  currentHp: number
  maxHp: number
  /** Turns remaining for break stun (0 = not broken) */
  breakStunTurns: number
  /** Whether the shield has been broken this battle */
  isBroken: boolean
}

// --- Chain / Follow-up Attacks ---

export type ChainTrigger =
  | 'on_ally_attacked'       // Triggers when any ally takes damage
  | 'on_enemy_killed'        // Triggers when an enemy is killed
  | 'on_crit'                // Triggers on critical hit
  | 'on_element_advantage'   // Triggers when attacker has element advantage
  | 'on_weakness_break'      // Triggers when an enemy's shield breaks
  | 'dual_attack'            // Random chance for teammate to join attack

export interface ChainAttackConfig {
  trigger: ChainTrigger
  /** Probability of triggering (0.0 - 1.0). 1.0 = guaranteed. */
  chance: number
  /** Skill index to use (0 = basic, 1 = skill 2, etc.) */
  skillIndex: number
  /** Maximum times this can trigger per turn */
  maxPerTurn: number
}

// --- Boss Phases ---

export interface BossPhase {
  phase: number
  name: string
  /** HP threshold to enter this phase (e.g., 0.6 = triggers at 60% HP) */
  hpThreshold: number
  /** Behaviors active in this phase */
  behaviors: BossBehavior[]
  /** Skills available in this phase */
  skillOverrides?: SkillData[]
}

export type BossBehavior =
  | { type: 'enrage'; atkMultiplier: number }
  | { type: 'damage_reduction'; amount: number }
  | { type: 'summon'; unitName: string; element: Element; hp: number; atk: number; def: number; spd: number; count: number; interval: number }
  | { type: 'aoe_dot'; damagePercent: number; element: Element }
  | { type: 'stealth'; turns: number }
  | { type: 'heal_per_turn'; percent: number }
  | { type: 'cleanse_debuffs'; interval: number }
  | { type: 'execute'; hpThreshold: number }
  | { type: 'speed_boost'; multiplier: number }

// --- Battle Events (for client-side juice rendering) ---

export type BattleEventType =
  | 'damage'
  | 'heal'
  | 'crit'
  | 'kill'
  | 'element_advantage'
  | 'element_disadvantage'
  | 'weakness_break'
  | 'ultimate_ready'
  | 'ultimate_used'
  | 'chain_attack'
  | 'dual_attack'
  | 'follow_up'
  | 'buff_applied'
  | 'debuff_applied'
  | 'debuff_expired'
  | 'boss_phase_change'
  | 'boss_enrage'
  | 'summon'
  | 'shield_hit'
  | 'miss'
  | 'dodge'
  | 'status_tick'
  | 'wave_complete'
  | 'victory'
  | 'defeat'

export interface BattleEvent {
  type: BattleEventType
  turn: number
  /** Millisecond offset within the turn (for ordering concurrent events) */
  sequence: number
  actorId: string
  targetId?: string
  /** Raw damage/healing value */
  value?: number
  /** Element involved */
  element?: Element
  /** Skill name used */
  skillName?: string
  /** Additional metadata for client rendering */
  meta?: Record<string, unknown>
}

// --- Full Battle State ---

export interface FullBattleState {
  /** Battle ID for server tracking */
  battleId: string
  /** RNG seed for deterministic replay */
  seed: number
  /** Current turn number */
  turn: number
  /** Maximum turns before timeout (defeat) */
  maxTurns: number
  /** Current wave (1-indexed) */
  currentWave: number
  /** Total waves for this stage */
  totalWaves: number
  /** Player units in formation */
  playerUnits: FormationUnit[]
  /** Enemy units (current wave) */
  enemyUnits: BattleUnit[]
  /** Turn order queue (unit IDs sorted by SPD) */
  turnOrder: string[]
  /** Index into turnOrder for current actor */
  currentActorIndex: number
  /** All battle events (chronological log) */
  events: BattleEvent[]
  /** Battle status */
  status: 'in_progress' | 'victory' | 'defeat' | 'timeout'
  /** Energy states per player unit */
  energyStates: Record<string, EnergyState>
  /** Weakness shields on enemy units */
  weaknessShields: Record<string, WeaknessShield>
  /** Boss phase tracking */
  bossPhase: number
  /** Chain attack tracking (resets each turn) */
  chainCountThisTurn: Record<string, number>
  /** Speed tier selected by player */
  speedTier: BattleSpeed
  /** Auto mode */
  battleMode: BattleMode
  /** Synergy bonuses applied */
  synergyBonuses: SynergyBonus[]
}

export interface SynergyBonus {
  type: 'element' | 'balanced'
  description: string
  affectedUnitIds: string[]
  atkPercent: number
  hpPercent: number
  defPercent: number
}

// --- Battle Result ---

export interface BattleResult {
  status: 'victory' | 'defeat' | 'timeout'
  turns: number
  alliesSurvived: number
  totalAllies: number
  stars: 0 | 1 | 2 | 3
  events: BattleEvent[]
  /** Summary stats for the "return from offline" display */
  summary: BattleSummary
  /** RNG seed used (for replay validation) */
  seed: number
}

export interface BattleSummary {
  totalDamageDealt: number
  totalDamageReceived: number
  totalHealing: number
  enemiesKilled: number
  weaknessBreaks: number
  chainAttacks: number
  ultimatesUsed: number
  biggestHit: { unitName: string; damage: number; skillName: string }
  mvp: { unitId: string; unitName: string; damageContribution: number }
}

// --- Stage data extensions ---

/** Extended stage data with weakness shields and boss phases */
export interface FullStageData extends StageData {
  /** Turn limit for this stage (victory condition: clear within this) */
  turnLimit: number
  /** Soft turn limit for star rating */
  turnSoftLimit: number
  /** Weakness shields for enemies (per-enemy index) */
  enemyWeaknessShields?: { element: Element; hp: number }[]
  /** Boss weakness shield */
  bossWeaknessShield?: { element: Element; hp: number }
  /** Boss phases */
  bossPhases?: BossPhase[]
  /** Enemy wave compositions for multi-wave stages */
  waveEnemies?: EnemyData[][]
}
```

Add `@flow` tags: `@flow battle-execute`, `@flow battle-weakness-break`, `@flow battle-chain-attack`, `@flow battle-formation`, `@flow battle-ultimate`, `@flow campaign-stage-start`, `@flow campaign-stage-complete`.

### Step 2: Build Seeded RNG Utility

**Files to create/modify:**
- `zombie/packages/engine/src/rng.ts` -- NEW FILE

**Details:**

Create a deterministic seeded PRNG (mulberry32) for battle simulation. The server sends a seed at battle start; both client and server can replay the same battle with identical outcomes.

```ts
/**
 * Deterministic seeded pseudo-random number generator (mulberry32).
 *
 * Used for battle simulation so that the same seed produces the same
 * sequence of random numbers on client and server. The server sends
 * the seed at battle start; the client uses it for rendering; the
 * server uses it for validation.
 *
 * IMPORTANT: This is NOT cryptographically secure. It is used ONLY
 * for battle simulation determinism. Gacha pulls use secureRandom().
 *
 * @flow battle-execute
 * @flow battle-replay
 */

/**
 * Create a seeded RNG function using mulberry32 algorithm.
 * Returns a function that produces floats in [0, 1) deterministically.
 */
export function createSeededRng(seed: number): () => number {
  let state = seed | 0
  return (): number => {
    state = (state + 0x6d2b79f5) | 0
    let t = Math.imul(state ^ (state >>> 15), 1 | state)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

/**
 * Generate a crypto-secure seed for a new battle.
 * Uses crypto.getRandomValues to create a 32-bit integer seed.
 */
export function generateBattleSeed(): number {
  const array = new Uint32Array(1)
  crypto.getRandomValues(array)
  return array[0]
}
```

Export from `index.ts`: add `export * from './rng'`.

### Step 3: Build Formation and Synergy Engine

**Files to create/modify:**
- `zombie/packages/engine/src/formation.ts` -- NEW FILE

**Details:**

Pure functions for 2x2 formation grid placement, row-based damage routing, and synergy bonus calculation.

```ts
/**
 * Formation and synergy logic for the battle system.
 *
 * The 2x2 grid has front row (tanks, melee) and back row (DPS, healers).
 * Front row units absorb damage first. Enemies cannot target back row units
 * while any front row unit is alive (unless using AoE or specific skills).
 *
 * Synergy bonuses apply before battle based on team composition:
 * - 2 same element: +10% ATK to those units
 * - 3 same element: +15% ATK, +10% HP
 * - 4 same element (mono): +20% ATK, +15% HP, +10% DEF
 * - Balanced (1 tank + 1 healer + 1 DPS + 1 support): +10% all stats
 *
 * @flow battle-formation
 * @flow battle-execute
 */

import type {
  BattleUnit, FormationUnit, FormationPosition, FormationRow,
  SynergyBonus, Element, CharacterClass
} from './battle-types'
import type { TeamCharacter } from './battle-types'

export function getFormationRow(position: FormationPosition): FormationRow {
  return position.startsWith('front') ? 'front' : 'back'
}

/**
 * Place team characters into formation positions, returning FormationUnit[].
 * Takes the 4 selected characters and their assigned positions.
 */
export function createFormationUnits(
  team: TeamCharacter[],
  positions: Record<string, FormationPosition>,
): FormationUnit[] {
  return team.map((char) => {
    const pos = positions[char.id] ?? autoAssignPosition(char, team, positions)
    return {
      id: char.id,
      name: char.name,
      element: char.element,
      class: char.class,
      rarity: char.rarity,
      artFile: char.artFile,
      maxHp: char.stats.hp,
      currentHp: char.stats.hp,
      atk: char.stats.atk,
      def: char.stats.def,
      spd: char.stats.spd,
      level: char.level,
      skills: char.skills.map((s) => ({
        ...s,
        cooldown: s.type === 'basic' ? 0 : 3,
        currentCooldown: 0,
      })),
      isAlly: true,
      isAlive: true,
      statusEffects: [],
      position: pos,
      row: getFormationRow(pos),
    }
  })
}

/**
 * Auto-assign formation position based on class.
 * Tanks go front, DPS/healers go back.
 */
export function autoAssignPosition(
  char: TeamCharacter,
  _team: TeamCharacter[],
  _taken: Record<string, FormationPosition>,
): FormationPosition {
  const isFrontRow = char.class === 'tank'
  // Simple assignment: tanks front, others back
  if (isFrontRow) return 'front_left'
  return 'back_left'
}

/**
 * Calculate synergy bonuses for a team of 4 units.
 */
export function calculateSynergyBonuses(team: FormationUnit[]): SynergyBonus[] {
  const bonuses: SynergyBonus[] = []

  // Count elements
  const elementCounts: Partial<Record<Element, string[]>> = {}
  const classCounts: Partial<Record<CharacterClass, string[]>> = {}

  for (const unit of team) {
    const el = unit.element
    if (!elementCounts[el]) elementCounts[el] = []
    elementCounts[el]!.push(unit.id)

    const cl = unit.class
    if (!classCounts[cl]) classCounts[cl] = []
    classCounts[cl]!.push(unit.id)
  }

  // Element synergies
  for (const [element, unitIds] of Object.entries(elementCounts)) {
    if (!unitIds || unitIds.length < 2) continue

    if (unitIds.length === 4) {
      bonuses.push({
        type: 'element',
        description: `Mono ${element}: +20% ATK, +15% HP, +10% DEF`,
        affectedUnitIds: unitIds,
        atkPercent: 20, hpPercent: 15, defPercent: 10,
      })
    } else if (unitIds.length === 3) {
      bonuses.push({
        type: 'element',
        description: `3x ${element}: +15% ATK, +10% HP`,
        affectedUnitIds: unitIds,
        atkPercent: 15, hpPercent: 10, defPercent: 0,
      })
    } else if (unitIds.length === 2) {
      bonuses.push({
        type: 'element',
        description: `2x ${element}: +10% ATK`,
        affectedUnitIds: unitIds,
        atkPercent: 10, hpPercent: 0, defPercent: 0,
      })
    }
  }

  // Balanced team: 1 tank + 1 healer + 1 dps + 1 support
  const hasTank = (classCounts.tank?.length ?? 0) >= 1
  const hasHealer = (classCounts.healer?.length ?? 0) >= 1
  const hasDps = (classCounts.dps?.length ?? 0) >= 1
  const hasSupport = (classCounts.support?.length ?? 0) >= 1

  if (hasTank && hasHealer && hasDps && hasSupport) {
    bonuses.push({
      type: 'balanced',
      description: 'Balanced team: +10% all stats',
      affectedUnitIds: team.map((u) => u.id),
      atkPercent: 10, hpPercent: 10, defPercent: 10,
    })
  }

  return bonuses
}

/**
 * Apply synergy bonuses to formation units (mutates stats).
 * Call once before battle starts.
 */
export function applySynergyBonuses(
  units: FormationUnit[],
  bonuses: SynergyBonus[],
): FormationUnit[] {
  return units.map((unit) => {
    let atkBonus = 0
    let hpBonus = 0
    let defBonus = 0

    for (const bonus of bonuses) {
      if (bonus.affectedUnitIds.includes(unit.id)) {
        atkBonus += bonus.atkPercent
        hpBonus += bonus.hpPercent
        defBonus += bonus.defPercent
      }
    }

    const newAtk = Math.floor(unit.atk * (1 + atkBonus / 100))
    const newMaxHp = Math.floor(unit.maxHp * (1 + hpBonus / 100))
    const newDef = Math.floor(unit.def * (1 + defBonus / 100))

    return {
      ...unit,
      atk: newAtk,
      maxHp: newMaxHp,
      currentHp: newMaxHp,
      def: newDef,
    }
  })
}

/**
 * Determine valid targets based on formation row rules.
 * Front row must be targeted first (unless AoE).
 */
export function getValidTargets(
  enemies: BattleUnit[],
  targetType: string,
): BattleUnit[] {
  const alive = enemies.filter((e) => e.isAlive)
  if (targetType === 'all_enemies') return alive

  // For single-target: if any front-row enemy is alive, can only target front row
  // (enemies don't have formation in the current design, so this applies to
  // player units being targeted by enemies)
  return alive
}

/**
 * Get valid enemy targets for player attacks.
 * For player targeting enemies: all alive enemies are valid
 * (enemies don't use formation grid).
 */
export function getValidEnemyTargets(enemies: BattleUnit[]): BattleUnit[] {
  return enemies.filter((e) => e.isAlive)
}

/**
 * Get valid player targets for enemy attacks.
 * Enemies must target front row first (formation rule).
 */
export function getValidPlayerTargets(players: FormationUnit[]): FormationUnit[] {
  const alive = players.filter((p) => p.isAlive)
  const frontAlive = alive.filter((p) => p.row === 'front')

  // If any front-row ally is alive, enemies must target them
  if (frontAlive.length > 0) return frontAlive
  // Otherwise, back row is exposed
  return alive
}
```

### Step 4: Build Battle Simulation Engine (Core Loop)

**Files to create/modify:**
- `zombie/packages/engine/src/battle-engine.ts` -- NEW FILE

**Details:**

This is the heart of the system. A pure function that takes player team, enemies, stage data, and a seeded RNG, then simulates the entire battle turn by turn, producing a `BattleResult` with a full event log.

The function signature:

```ts
/**
 * Core battle simulation engine.
 *
 * Runs a complete battle from start to finish. All randomness comes
 * from the provided rng function (seeded for determinism). Produces
 * a complete event log that the client can render with full juice effects.
 *
 * Architecture:
 *   1. Initialize state (formation, synergy, energy, weakness shields)
 *   2. For each turn:
 *      a. Sort alive units by SPD (ties: lower rarity first)
 *      b. For each unit in turn order:
 *         - Tick status effects (buffs/debuffs expire, DoT ticks)
 *         - Check if stunned (weakness break stun)
 *         - Select action (AI for auto, or manual action queue)
 *         - Resolve action (damage, healing, buffs, debuffs)
 *         - Check for chain/follow-up triggers
 *         - Check for kills, weakness breaks
 *         - Update energy meters
 *         - Check victory/defeat
 *      c. Reduce cooldowns
 *      d. Check boss phase transitions
 *      e. Check wave completion
 *   3. Calculate star rating
 *   4. Return BattleResult with full event log
 *
 * @flow battle-execute
 * @flow battle-weakness-break
 * @flow battle-chain-attack
 * @flow battle-formation
 * @flow battle-ultimate
 */

export function simulateBattle(
  playerTeam: FormationUnit[],
  stageData: FullStageData,
  rng: () => number,
  options?: {
    /** Manual actions queue (for non-auto battles). If omitted, full-auto AI. */
    manualActions?: ManualAction[]
    /** Speed tier (affects only client rendering, not simulation) */
    speedTier?: BattleSpeed
    /** Battle mode */
    battleMode?: BattleMode
  },
): BattleResult
```

Key sub-functions within `battle-engine.ts`:

```ts
// --- Turn order ---
export function determineTurnOrder(units: BattleUnit[]): string[]
// Sorts by SPD descending. Ties broken by: lower rarity first (F2P friendly),
// then by unit ID for determinism.

// --- Action selection (AI) ---
export function selectAiAction(
  actor: BattleUnit,
  allies: BattleUnit[],
  enemies: BattleUnit[],
  energyState: EnergyState,
): { skillIndex: number; targetId: string }
// AI logic per class role:
//   - DPS: Use highest available skill on lowest HP enemy
//   - Tank: Taunt (self buff) or attack highest ATK enemy
//   - Support: Debuff highest ATK enemy, buff lowest HP ally
//   - Healer: Heal lowest HP% ally, or attack if all allies > 80% HP

// --- Damage resolution ---
export function resolveDamage(
  attacker: BattleUnit,
  defender: BattleUnit,
  skill: SkillData,
  rng: () => number,
  weaknessShield?: WeaknessShield,
): { damage: number; isCrit: boolean; elementAdvantage: boolean; shieldDamage: number }
// Uses existing calculateDamage from battle.ts with additions:
//   - Critical hit: 5% base chance, 2x damage
//   - Weakness shield damage: attacks matching shield element do double shield damage
//   - Formation DEF bonus: front row units get +15% effective DEF

// --- Energy / Ultimate ---
export function updateEnergy(
  state: EnergyState,
  damageDealt: number,
  damageTaken: number,
): EnergyState
// Energy formula:
//   energy_from_dealing = damage_dealt * onDealDamageRate (0.005 for DPS, 0.003 for others)
//   energy_from_taking  = damage_taken * onTakeDamageRate (0.008 for tanks, 0.005 for others)
//   energy_from_turn    = 10 (flat per turn for everyone)
//   Total capped at max (100)

// --- Weakness break ---
export function resolveWeaknessBreak(
  shield: WeaknessShield,
  attackElement: Element,
  damage: number,
): { shield: WeaknessShield; broke: boolean; debuff?: StatusEffect }
// If attack element matches shield element: shield takes 2x damage
// Other elements: shield takes 0.5x damage
// When shield breaks: enemy is stunned 1 turn + receives element debuff
//   Decay break: poison (5% HP/turn for 3 turns)
//   Frost break: freeze (SPD -30% for 2 turns)
//   Flame break: burn (8% HP/turn for 2 turns)
//   Shadow break: blind (50% miss chance for 2 turns)
//   Holy break: weakness (DEF -25% for 3 turns)

// --- Chain/follow-up attacks ---
export function checkChainTriggers(
  event: BattleEvent,
  actor: BattleUnit,
  allies: BattleUnit[],
  chainConfigs: Record<string, ChainAttackConfig[]>,
  chainCountThisTurn: Record<string, number>,
  rng: () => number,
): { triggeredUnitId: string; skillIndex: number } | null
// Check if the event triggers any ally's chain attack config
// Dual attack: 5% base chance per normal attack for a random teammate to join

// --- Boss phase transitions ---
export function checkBossPhaseTransition(
  boss: BattleUnit,
  currentPhase: number,
  phases: BossPhase[],
): { newPhase: number; behaviors: BossBehavior[] } | null

// --- Star rating ---
export function calculateStarRating(
  turnsUsed: number,
  turnLimit: number,
  turnSoftLimit: number,
  alliesDied: number,
): 0 | 1 | 2 | 3
// 3 stars: all allies survive AND cleared within turnSoftLimit
// 2 stars: 1 ally died OR exceeded turnSoftLimit
// 1 star: 2+ allies died OR significantly over turnSoftLimit
// 0 stars: defeat / timeout

// --- Battle summary ---
export function generateBattleSummary(events: BattleEvent[]): BattleSummary
```

### Step 5: Build Stat Calculation Engine

**Files to create/modify:**
- `zombie/packages/engine/src/stat-calc.ts` -- NEW FILE

**Details:**

Pure functions for computing final combat stats from base stats + level + rank + equipment + affinity + synergy. These are called at battle start to determine each unit's effective stats.

```ts
/**
 * Character stat calculation pipeline.
 *
 * Computes final combat stats from the progression layers:
 *   base_stat -> level_scaling -> rank_bonus -> equipment -> affinity -> synergy
 *
 * @flow battle-execute
 * @flow battle-team-formation
 */

export function statAtLevel(baseStat: number, level: number): number {
  return Math.floor(baseStat * (1 + (level - 1) * 0.025))
}

export function applyRankBonus(stat: number, rank: number): number {
  const bonuses: Record<number, number> = { 1: 0, 2: 0.05, 3: 0.10, 4: 0.15, 5: 0.22, 6: 0.30 }
  return Math.floor(stat * (1 + (bonuses[rank] ?? 0)))
}

export interface CombatStats {
  hp: number
  atk: number
  def: number
  spd: number
}

/**
 * Compute combat-ready stats for a character.
 * This is the single pipeline that transforms base stats into battle stats.
 */
export function computeCombatStats(
  baseStats: CombatStats,
  level: number,
  rank: number,
  equipmentBonus?: Partial<CombatStats>,
  affinityPercent?: number,
): CombatStats {
  // 1. Level scaling
  let hp = statAtLevel(baseStats.hp, level)
  let atk = statAtLevel(baseStats.atk, level)
  let def = statAtLevel(baseStats.def, level)
  let spd = statAtLevel(baseStats.spd, level)

  // 2. Rank bonus
  hp = applyRankBonus(hp, rank)
  atk = applyRankBonus(atk, rank)
  def = applyRankBonus(def, rank)
  spd = applyRankBonus(spd, rank)

  // 3. Equipment bonus (additive flat stats)
  if (equipmentBonus) {
    hp += equipmentBonus.hp ?? 0
    atk += equipmentBonus.atk ?? 0
    def += equipmentBonus.def ?? 0
    spd += equipmentBonus.spd ?? 0
  }

  // 4. Affinity bonus (multiplicative %)
  if (affinityPercent && affinityPercent > 0) {
    const mult = 1 + affinityPercent / 100
    hp = Math.floor(hp * mult)
    atk = Math.floor(atk * mult)
    def = Math.floor(def * mult)
    spd = Math.floor(spd * mult)
  }

  return { hp, atk, def, spd }
}

/**
 * Calculate power rating for display purposes.
 * Simple weighted sum of all stats.
 */
export function calculatePowerRating(stats: CombatStats): number {
  return stats.hp + stats.atk * 3 + stats.def * 2 + stats.spd * 2
}
```

### Step 6: Update Existing `battle.ts` to Use New Engine

**Files to create/modify:**
- `zombie/packages/engine/src/battle.ts` -- MODIFY

**Details:**

The existing `battle.ts` has `getElementMultiplier()`, `calculateDamage()`, and `createEnemyUnits()`. Refactor:

1. Keep `getElementMultiplier()` as-is (used by new engine).
2. Enhance `calculateDamage()` to support crit and weakness break bonus.
3. Enhance `createEnemyUnits()` to support multi-wave stages and weakness shields.
4. Add re-exports of new modules for convenience.

```ts
// Modify calculateDamage signature to accept optional crit and break params:
export function calculateDamage(
  atk: number,
  def: number,
  skillMultiplier: number,
  attackerElement: Element,
  defenderElement: Element,
  rng: () => number,
  options?: {
    critChance?: number        // default 0.05
    critMultiplier?: number    // default 2.0
    frontRowDefBonus?: boolean // +15% DEF for front row units
  },
): { damage: number; isCrit: boolean; elementAdvantage: boolean }
```

### Step 7: Update Engine Barrel Export

**Files to create/modify:**
- `zombie/packages/engine/src/index.ts` -- MODIFY

**Details:**

Add new module exports:
```ts
export * from './rng'
export * from './formation'
export * from './battle-engine'
export * from './stat-calc'
export * from './stage'
```

### Step 8: Build Stage Logic Module

**Files to create/modify:**
- `zombie/packages/engine/src/stage.ts` -- NEW FILE

**Details:**

Pure functions for stage progression, prerequisite checking, and feature unlocks.

```ts
/**
 * Stage progression logic.
 *
 * @flow campaign-stage-start
 * @flow campaign-stage-complete
 * @flow campaign-chapter-list
 */

/**
 * Convert stage ID to linear number (1-60).
 * "1-1" -> 1, "1-20" -> 20, "2-1" -> 21, "3-20" -> 60
 */
export function stageIdToNumber(stageId: string): number {
  const parts = stageId.split('-')
  const chapter = parseInt(parts[0], 10)
  const stage = parseInt(parts[1], 10)
  return (chapter - 1) * 20 + stage
}

/**
 * Convert linear number back to stage ID.
 * 1 -> "1-1", 21 -> "2-1", 60 -> "3-20"
 */
export function numberToStageId(num: number): string {
  const chapter = Math.ceil(num / 20)
  const stage = num - (chapter - 1) * 20
  return `${chapter}-${stage}`
}

/**
 * Check if a stage can be attempted (previous stage must be cleared).
 */
export function canAttemptStage(stageId: string, clearedStageIds: string[]): boolean {
  const stageNum = stageIdToNumber(stageId)
  if (stageNum === 1) return true // 1-1 is always available
  const prevStageId = numberToStageId(stageNum - 1)
  return clearedStageIds.includes(prevStageId)
}

/**
 * Get features unlocked by clearing a given stage.
 */
export function getUnlockedFeatures(highestStageCleared: string): string[] {
  const num = stageIdToNumber(highestStageCleared)
  const features: string[] = ['campaign', 'gacha', 'team_formation', 'leveling']

  if (num >= 4) features.push('speed_2x')
  if (num >= 5) features.push('idle_rewards', 'daily_quests')
  if (num >= 8) features.push('auto_repeat')
  if (num >= 10) features.push('tower', 'weekly_missions')
  if (num >= 15) features.push('events', 'affinity', 'rank_up')
  if (num >= 21) features.push('speed_3x', 'guilds')
  if (num >= 25) features.push('equipment')
  if (num >= 30) features.push('pvp', 'guild_raids')
  if (num >= 35) features.push('equipment_enhance')
  if (num >= 41) features.push('skip_tickets', 'guild_wars', 'challenge_events')
  if (num >= 50) features.push('equipment_crafting', 'crypt_expeditions')
  if (num >= 60) features.push('prestige_equipment', 'hard_mode')

  return features
}

/**
 * Calculate stamina cost for a stage.
 */
export function getStaminaCost(stageData: { stamina_cost: number }): number {
  return stageData.stamina_cost
}

/**
 * Default turn limits by stage type.
 */
export function getDefaultTurnLimit(stageType: string, chapterNum: number): number {
  if (stageType === 'boss') return 30 + chapterNum * 5
  if (stageType === 'elite') return 20 + chapterNum * 3
  return 15 + chapterNum * 5
}

/**
 * Get soft turn limit for star rating purposes.
 * 3-star requires clearing within this limit.
 */
export function getSoftTurnLimit(turnLimit: number): number {
  return Math.floor(turnLimit * 0.75)
}
```

### Step 9: Database Migration

**Files to create/modify:**
- `zombie/worker/src/db/migrations/003_battle_system.sql` -- NEW FILE

**Details:**

```sql
-- Battle System Schema
-- Adds tables for battle sessions, campaign progress, and offline idle state.

-- New transaction types for battle rewards
ALTER TYPE transaction_type_enum ADD VALUE IF NOT EXISTS 'battle_reward';
ALTER TYPE transaction_type_enum ADD VALUE IF NOT EXISTS 'idle_claim';
ALTER TYPE transaction_type_enum ADD VALUE IF NOT EXISTS 'stamina_spend';

-- Stamina column on users table
ALTER TABLE users ADD COLUMN IF NOT EXISTS stamina INTEGER DEFAULT 120 CHECK (stamina >= 0);
ALTER TABLE users ADD COLUMN IF NOT EXISTS stamina_updated_at TIMESTAMPTZ DEFAULT NOW();
ALTER TABLE users ADD COLUMN IF NOT EXISTS gold INTEGER DEFAULT 0 CHECK (gold >= 0);

-- Battle sessions (server-side tracking for validation)
CREATE TABLE IF NOT EXISTS battle_sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  stage_id TEXT NOT NULL,
  team_json JSONB NOT NULL,
  enemy_json JSONB NOT NULL,
  seed INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'in_progress',
  result TEXT,
  stars INTEGER,
  turns_used INTEGER,
  stamina_spent INTEGER NOT NULL DEFAULT 0,
  started_at TIMESTAMPTZ DEFAULT NOW(),
  completed_at TIMESTAMPTZ,
  summary_json JSONB
);
CREATE INDEX IF NOT EXISTS idx_battle_sessions_user ON battle_sessions(user_id, status);
CREATE INDEX IF NOT EXISTS idx_battle_sessions_stage ON battle_sessions(user_id, stage_id);

-- User stage progress (per-stage best performance)
CREATE TABLE IF NOT EXISTS user_stage_progress (
  user_id TEXT NOT NULL REFERENCES users(id),
  stage_id TEXT NOT NULL,
  best_stars INTEGER NOT NULL DEFAULT 0,
  clear_count INTEGER NOT NULL DEFAULT 0,
  first_cleared_at TIMESTAMPTZ,
  best_turns INTEGER,
  PRIMARY KEY (user_id, stage_id)
);
CREATE INDEX IF NOT EXISTS idx_stage_progress_user ON user_stage_progress(user_id);

-- User campaign progress (global progress state)
CREATE TABLE IF NOT EXISTS user_progress (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  highest_stage_cleared TEXT,
  highest_chapter_cleared INTEGER DEFAULT 0,
  account_level INTEGER DEFAULT 1,
  account_xp INTEGER DEFAULT 0,
  tutorial_flags_json JSONB DEFAULT '{}',
  feature_unlocks_json JSONB DEFAULT '{}',
  speed_tier_unlocked INTEGER DEFAULT 1,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Chapter star milestones claimed
CREATE TABLE IF NOT EXISTS user_chapter_milestones (
  user_id TEXT NOT NULL REFERENCES users(id),
  chapter_id TEXT NOT NULL,
  milestone_stars INTEGER NOT NULL,
  claimed_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (user_id, chapter_id, milestone_stars)
);

-- Idle reward state
CREATE TABLE IF NOT EXISTS user_idle_state (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  last_claim_at TIMESTAMPTZ DEFAULT NOW(),
  highest_stage_number INTEGER NOT NULL DEFAULT 0,
  last_offline_battle_stage TEXT
);

-- Stage data cache (seeded from theme JSON)
CREATE TABLE IF NOT EXISTS stages (
  id TEXT PRIMARY KEY,
  theme_id TEXT NOT NULL,
  chapter_id TEXT NOT NULL,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  recommended_power INTEGER NOT NULL,
  stamina_cost INTEGER NOT NULL,
  enemies_json JSONB NOT NULL,
  boss_json JSONB,
  waves INTEGER NOT NULL DEFAULT 1,
  mechanics_json JSONB,
  rewards_json JSONB NOT NULL,
  turn_limit INTEGER NOT NULL DEFAULT 20,
  sort_order INTEGER NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_stages_theme ON stages(theme_id, chapter_id);
CREATE INDEX IF NOT EXISTS idx_stages_order ON stages(sort_order);
```

### Step 10: Add API Types for Battle Endpoints

**Files to create/modify:**
- `zombie/packages/engine/src/api-types.ts` -- MODIFY (add new sections)

**Details:**

Add request/response types for battle endpoints after the existing Infection section:

```ts
// ---------------------------------------------------------------------------
// Campaign / Battle
// ---------------------------------------------------------------------------

export interface CampaignStartRequest {
  stage_id: string
  /** Character IDs from inventory (exactly 4) */
  team_ids: [string, string, string, string]
  /** Formation positions for each character */
  formation: Record<string, 'front_left' | 'front_right' | 'back_left' | 'back_right'>
  /** Idempotency key to prevent double stamina deduction */
  idempotency_key?: string
}

export interface CampaignStartResponse {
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
    weakness_shield?: { element: string; hp: number }
  }[]
  boss?: {
    id: string
    name: string
    element: string
    hp: number
    atk: number
    def: number
    spd: number
    phases: { phase: number; hp_threshold: number; name: string }[]
    weakness_shield?: { element: string; hp: number }
  }
  stage_info: {
    turn_limit: number
    turn_soft_limit: number
    waves: number
    recommended_power: number
  }
  synergy_bonuses: {
    type: string
    description: string
    affected_unit_ids: string[]
  }[]
  stamina_spent: number
  stamina_remaining: number
}

export interface CampaignCompleteRequest {
  battle_id: string
  result: 'victory' | 'defeat'
  turns_used: number
  allies_survived: number
  /** Client sends the RNG seed back for server-side validation */
  seed: number
  /** Condensed event log for validation (hash or key checkpoints) */
  event_checkpoints?: {
    turn: number
    ally_hp_sum: number
    enemy_hp_sum: number
    total_damage: number
  }[]
}

export interface CampaignCompleteResponse {
  stars: 0 | 1 | 2 | 3
  rewards: {
    gold: number
    brains?: number
    xp_items?: number
    pull_ticket?: number
    equipment_drop?: {
      id: string
      name: string
      type: string
      tier: string
    }
    first_clear_bonus?: Record<string, number>
    star_3_bonus?: Record<string, number>
  }
  is_first_clear: boolean
  new_highest_stage?: string
  unlocked_features?: string[]
  unlocked_speed_tier?: number
  /** Updated stamina */
  stamina: number
  /** Updated gold balance */
  gold: number
}

export interface CampaignProgressResponse {
  highest_stage_cleared: string | null
  highest_chapter_cleared: number
  account_level: number
  speed_tier_unlocked: number
  stages: {
    stage_id: string
    best_stars: number
    clear_count: number
    first_cleared_at: string | null
  }[]
  chapter_stars: Record<string, number>
  unlocked_features: string[]
  stamina: {
    current: number
    max: number
    regen_rate_minutes: number
    next_regen_at: string
  }
}

export interface ClaimMilestoneRequest {
  chapter_id: string
  milestone_stars: number
}

export interface ClaimMilestoneResponse {
  rewards: Record<string, number>
  currency_balance: {
    free: number
    premium: number
    gold: number
  }
}

export interface IdleClaimResponse {
  gold: number
  xp: number
  hours_accumulated: number
  was_capped: boolean
  /** Stages auto-cleared while offline (if enabled) */
  stages_cleared?: string[]
  /** Items found during offline battles */
  items_found?: { name: string; count: number }[]
}

export interface IdlePreviewResponse {
  gold: number
  xp: number
  hours_accumulated: number
  was_capped: boolean
}
```

Add new ErrorCodes to the union:

```ts
export type ErrorCode =
  | 'AUTH_REQUIRED'
  | 'INVALID_INPUT'
  | 'INSUFFICIENT_CURRENCY'
  | 'INSUFFICIENT_STAMINA'  // NEW
  | 'STAGE_LOCKED'          // NEW
  | 'BATTLE_NOT_FOUND'      // NEW
  | 'BATTLE_ALREADY_COMPLETE' // NEW
  | 'BANNER_EXPIRED'
  | 'BANNER_NOT_FOUND'
  | 'BANNER_LIMIT_REACHED'
  | 'NOT_FOUND'
  | 'RATE_LIMITED'
  | 'ALREADY_CLAIMED'
  | 'INVALID_RECEIPT'
  | 'INTERNAL_ERROR'
```

### Step 11: Add Zod Validation Schemas for Battle

**Files to create/modify:**
- `zombie/worker/src/lib/validation.ts` -- MODIFY (add schemas)

**Details:**

Add after the existing Audio schema section:

```ts
// ---------------------------------------------------------------------------
// Zod schemas -- campaign / battle
// ---------------------------------------------------------------------------

export const CampaignStartSchema = z.object({
  stage_id: z.string().min(1).regex(/^\d+-\d+$/, 'Stage ID must be in format "X-Y"'),
  team_ids: z.array(z.string().min(1)).length(4, 'Team must have exactly 4 characters'),
  formation: z.record(
    z.string(),
    z.enum(['front_left', 'front_right', 'back_left', 'back_right']),
  ).refine(
    (f) => Object.keys(f).length === 4,
    'Formation must assign positions for all 4 characters',
  ),
  idempotency_key: z.string().optional(),
})

export const CampaignCompleteSchema = z.object({
  battle_id: z.string().min(1),
  result: z.enum(['victory', 'defeat']),
  turns_used: z.number().int().min(1).max(999),
  allies_survived: z.number().int().min(0).max(4),
  seed: z.number().int(),
  event_checkpoints: z.array(z.object({
    turn: z.number().int(),
    ally_hp_sum: z.number(),
    enemy_hp_sum: z.number(),
    total_damage: z.number(),
  })).optional(),
})

export const ClaimMilestoneSchema = z.object({
  chapter_id: z.string().min(1),
  milestone_stars: z.number().int().refine(
    (n) => [15, 30, 45, 60].includes(n),
    'Milestone stars must be 15, 30, 45, or 60',
  ),
})
```

### Step 12: Build Worker Campaign Routes

**Files to create/modify:**
- `zombie/worker/src/routes/campaign.ts` -- NEW FILE

**Details:**

```ts
/**
 * Campaign routes -- stage battles, progression, and milestones.
 *
 * POST /start              -- Start a battle (deducts stamina, returns enemies + seed)
 * POST /complete           -- Submit battle result (validates, awards rewards)
 * GET  /progress           -- Get user's campaign progress
 * POST /claim-milestone    -- Claim chapter star milestone rewards
 *
 * Security notes:
 * - Stamina deducted atomically in transaction on /start
 * - Battle result validated against seed + team composition on /complete
 * - No stamina refund on defeat (per design spec)
 * - All rewards granted in atomic transaction
 * - Feature unlocks computed from stage clears (not trusted from client)
 *
 * @flow campaign-stage-start
 * @flow campaign-stage-complete
 * @flow campaign-chapter-list
 * @flow campaign-stage-detail
 */
```

**POST /start endpoint flow:**
1. Validate input with CampaignStartSchema
2. Load stage data from `stages` table
3. Verify stage prerequisites (previous stage cleared) via `user_stage_progress`
4. Verify user owns all 4 team characters via `inventory`
5. Check and deduct stamina atomically (uses `users.stamina` CHECK constraint)
6. Compute player team combat stats server-side (base stats + level + rank)
7. Generate battle seed via `generateBattleSeed()`
8. Create `battle_sessions` row
9. Return `CampaignStartResponse` with team stats, enemies, seed, synergy bonuses

**POST /complete endpoint flow:**
1. Validate input with CampaignCompleteSchema
2. Load battle session; verify it belongs to user and is `in_progress`
3. Server-side validation: re-simulate battle with same seed and team, verify result is plausible
   - Check: turns_used within 20% of server simulation turns
   - Check: allies_survived plausible given team vs enemy composition
   - Check: seed matches
4. Determine rewards based on first-clear vs repeat, star rating
5. Atomic transaction: update battle_sessions, upsert user_stage_progress, update user_progress, credit gold/brains, insert transactions
6. Check for feature unlocks and speed tier unlocks
7. Return `CampaignCompleteResponse`

**GET /progress endpoint flow:**
1. Load user_progress, all user_stage_progress rows
2. Compute chapter star totals
3. Compute current stamina (regen since last update)
4. Return `CampaignProgressResponse`

**POST /claim-milestone endpoint flow:**
1. Validate input with ClaimMilestoneSchema
2. Verify chapter star total >= milestone_stars
3. Verify not already claimed
4. Credit rewards atomically
5. Return `ClaimMilestoneResponse`

### Step 13: Build Worker Idle Routes

**Files to create/modify:**
- `zombie/worker/src/routes/idle.ts` -- NEW FILE

**Details:**

```ts
/**
 * Idle reward routes -- passive resource accumulation.
 *
 * POST /claim    -- Claim accumulated idle rewards
 * GET  /preview  -- Preview available rewards without claiming
 *
 * @flow idle-claim
 * @flow idle-preview
 */
```

Uses the idle reward formulas from IMPL_IDLE_REWARDS.md:
- Gold per hour = highest_stage_number * 15
- XP per hour = highest_stage_number * 8
- Max 12 hours accumulation
- Account level multiplier at 20/30/50

### Step 14: Stamina Regeneration Helper

**Files to create/modify:**
- `zombie/worker/src/lib/stamina.ts` -- NEW FILE

**Details:**

```ts
/**
 * Stamina calculation helpers.
 *
 * Stamina regenerates at 1 per 5 minutes (288/day).
 * Max stamina: 120.
 * Computed on-read (not ticked by a cron job).
 *
 * @flow campaign-stage-start
 * @flow campaign-stage-complete
 */

export const STAMINA_CONFIG = {
  max: 120,
  regenIntervalMinutes: 5,
  freeRefillsPerDay: 1,
} as const

export interface StaminaState {
  current: number
  max: number
  updatedAt: Date
}

/**
 * Calculate current stamina based on last known value and time elapsed.
 * Does NOT mutate DB -- caller must persist the new value.
 */
export function computeCurrentStamina(
  lastStamina: number,
  lastUpdatedAt: Date,
  now: Date,
): { current: number; regenAmount: number } {
  const elapsedMs = now.getTime() - lastUpdatedAt.getTime()
  const elapsedMinutes = Math.floor(elapsedMs / (1000 * 60))
  const regenAmount = Math.floor(elapsedMinutes / STAMINA_CONFIG.regenIntervalMinutes)
  const current = Math.min(lastStamina + regenAmount, STAMINA_CONFIG.max)
  return { current, regenAmount }
}
```

### Step 15: Mount New Routes in App

**Files to create/modify:**
- `zombie/worker/src/index.ts` -- MODIFY

**Details:**

Add imports and route mounting:
```ts
import { campaignRoutes } from './routes/campaign'
import { idleRoutes } from './routes/idle'

// In the route groups section:
app.route('/api/campaign', campaignRoutes)
app.route('/api/idle', idleRoutes)
```

### Step 16: Stage Seeding Script

**Files to create/modify:**
- Add stage seeding to the existing seed pipeline (referenced in `pnpm seed:neon`)

**Details:**

The existing seed script loads characters and banners from theme JSON. Extend it to also load stages from `stages.json` and `stages_ch2_ch3.json` into the new `stages` table.

For each stage entry in the JSON:
```sql
INSERT INTO stages (id, theme_id, chapter_id, name, type, recommended_power, stamina_cost, enemies_json, boss_json, waves, mechanics_json, rewards_json, turn_limit, sort_order)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name, enemies_json = EXCLUDED.enemies_json, ...
```

The seed script reads from `zombie/themes/zombie-waifus/stages.json` and inserts each stage with:
- `chapter_id` derived from stage ID prefix
- `sort_order` computed via `stageIdToNumber()`
- `turn_limit` computed via `getDefaultTurnLimit()`
- Boss JSON extracted separately from enemies

### Step 17: Engine Unit Tests

**Files to create/modify:**
- `zombie/packages/engine/src/__tests__/battle-engine.test.ts` -- NEW FILE
- `zombie/packages/engine/src/__tests__/formation.test.ts` -- NEW FILE
- `zombie/packages/engine/src/__tests__/stat-calc.test.ts` -- NEW FILE
- `zombie/packages/engine/src/__tests__/stage.test.ts` -- NEW FILE
- `zombie/packages/engine/src/__tests__/rng.test.ts` -- NEW FILE

**Details:**

Tests use Vitest with seeded RNG for determinism.

**rng.test.ts:**
- Verify `createSeededRng` produces same sequence for same seed
- Verify different seeds produce different sequences
- Verify output range is [0, 1)

**stat-calc.test.ts:**
- `statAtLevel(180, 1)` = 180
- `statAtLevel(180, 60)` = 445 (from balance.json example)
- `applyRankBonus(445, 6)` = 578 (from balance.json invested common example)
- `computeCombatStats` pipeline produces expected values

**formation.test.ts:**
- 2 same element = +10% ATK bonus
- 3 same element = +15% ATK, +10% HP
- 4 same element = +20% ATK, +15% HP, +10% DEF
- Balanced team = +10% all stats
- `getValidPlayerTargets` returns only front row when front is alive
- `getValidPlayerTargets` returns back row when all front dead

**stage.test.ts:**
- `stageIdToNumber("1-1")` = 1
- `stageIdToNumber("2-10")` = 30
- `stageIdToNumber("3-20")` = 60
- `numberToStageId(30)` = "2-10"
- `canAttemptStage("1-5", ["1-1","1-2","1-3","1-4"])` = true
- `canAttemptStage("1-5", ["1-1","1-2","1-3"])` = false
- Feature unlock milestones at correct stages

**battle-engine.test.ts:**
- Full simulation with seeded RNG produces deterministic result
- Same seed + same teams = same event log
- SPD-based turn order is correct
- Element advantage applies 1.3x multiplier
- Weakness break stuns for 1 turn
- Chain attacks trigger on kill
- Boss phase transitions at HP thresholds
- Star rating: 3 stars when all survive + under soft limit
- Star rating: 2 stars when 1 dies
- Star rating: 1 star when 2+ die
- Victory when all enemies killed
- Defeat when all allies killed
- Timeout at max turns
- Energy builds from damage dealt/taken
- Ultimate fires when energy full

## Database Changes

See Step 9 for the full migration SQL (`003_battle_system.sql`). Summary of new tables:

| Table | Purpose | Key Columns |
|-------|---------|-------------|
| `battle_sessions` | Track active/completed battles | user_id, stage_id, seed, status, result, stars |
| `user_stage_progress` | Per-stage best performance | user_id, stage_id, best_stars, clear_count |
| `user_progress` | Global campaign progress | user_id, highest_stage_cleared, speed_tier_unlocked |
| `user_chapter_milestones` | Claimed chapter star rewards | user_id, chapter_id, milestone_stars |
| `user_idle_state` | Idle reward accumulation | user_id, last_claim_at, highest_stage_number |
| `stages` | Stage data (seeded from JSON) | id, theme_id, enemies_json, boss_json, rewards_json |

New columns on `users`:
- `stamina INTEGER DEFAULT 120 CHECK (stamina >= 0)`
- `stamina_updated_at TIMESTAMPTZ`
- `gold INTEGER DEFAULT 0 CHECK (gold >= 0)`

New enum values on `transaction_type_enum`:
- `'battle_reward'`, `'idle_claim'`, `'stamina_spend'`

## API Changes

### New Endpoints

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| POST | `/api/campaign/start` | Yes | Start a battle (deducts stamina) |
| POST | `/api/campaign/complete` | Yes | Submit battle result (awards rewards) |
| GET | `/api/campaign/progress` | Yes | Get campaign progress + stamina |
| POST | `/api/campaign/claim-milestone` | Yes | Claim chapter star reward |
| POST | `/api/idle/claim` | Yes | Claim idle rewards |
| GET | `/api/idle/preview` | Yes | Preview idle rewards |

### Modified Endpoints

None. All existing endpoints remain unchanged.

## Engine Package Changes

### New Files

| File | Key Exports |
|------|-------------|
| `rng.ts` | `createSeededRng(seed)`, `generateBattleSeed()` |
| `formation.ts` | `createFormationUnits()`, `calculateSynergyBonuses()`, `applySynergyBonuses()`, `getValidPlayerTargets()` |
| `battle-engine.ts` | `simulateBattle()`, `determineTurnOrder()`, `selectAiAction()`, `resolveDamage()`, `updateEnergy()`, `resolveWeaknessBreak()`, `checkChainTriggers()`, `checkBossPhaseTransition()`, `calculateStarRating()`, `generateBattleSummary()` |
| `stat-calc.ts` | `statAtLevel()`, `applyRankBonus()`, `computeCombatStats()`, `calculatePowerRating()` |
| `stage.ts` | `stageIdToNumber()`, `numberToStageId()`, `canAttemptStage()`, `getUnlockedFeatures()`, `getDefaultTurnLimit()`, `getSoftTurnLimit()` |

### Modified Files

| File | Changes |
|------|---------|
| `battle-types.ts` | Add ~15 new types (FormationUnit, EnergyState, WeaknessShield, ChainAttackConfig, BossPhase, BattleEvent, FullBattleState, BattleResult, BattleSummary, etc.) |
| `battle.ts` | Enhance `calculateDamage()` with crit + break params; keep backward compatible |
| `api-types.ts` | Add CampaignStart/Complete request/response types, IdleClaim/Preview types, new ErrorCodes |
| `index.ts` | Add exports for new modules |

## Security Considerations

1. **RNG Security**: Battle simulation uses `createSeededRng()` (mulberry32), NOT `secureRandom()`. This is acceptable because battle outcomes only affect PvE progression (not currency/gacha). The seed is generated server-side with `crypto.getRandomValues()` and sent to the client. The server re-simulates with the same seed to validate results.

2. **Stamina Atomicity**: Stamina deduction uses `transaction()` with the CHECK constraint on `users.stamina >= 0` as the concurrency guard (same pattern as currency in pull.ts). Concurrent requests for the same user will have one fail on the CHECK constraint.

3. **Battle Result Validation**: The server re-simulates the battle with the same seed and team composition. If the client-reported result diverges significantly (more than 20% turn difference, implausible survival count), the result is rejected. This prevents clients from fabricating wins.

4. **Idempotency**: `POST /campaign/start` accepts an optional idempotency key to prevent double stamina deduction on network retry. The key is claimed inside the transaction.

5. **Input Validation**: All endpoints use Zod schemas. Stage IDs are validated against regex pattern. Team IDs are verified against inventory.

6. **Data Access Scoping**: All queries scope to `userId` from JWT. Users cannot view or modify other users' progress.

7. **Error Handling**: Database errors are caught at the route level and return generic error codes. No SQL details are leaked.

8. **JSON Safety**: All JSONB data from the database is parsed with `safeParseJson()` with safe fallbacks.

## Testing Strategy

### Unit Tests (Engine)

1. **Determinism**: Same seed + team + enemies = identical BattleResult (event-by-event)
2. **Damage Formula**: Verified against balance.json examples
3. **Stat Scaling**: Verified against IMPL_CHARACTER_PROGRESSION.md examples
4. **Formation**: Front row protection, back row exposed when front dies
5. **Synergy**: Element bonuses and balanced bonus at correct thresholds
6. **Weakness Break**: Shield damage, break stun, element-specific debuffs
7. **Chain Attacks**: Trigger conditions, max-per-turn limits, dual attack probability
8. **Boss Phases**: Phase transitions at HP thresholds, behavior activation
9. **Star Rating**: All criteria boundaries tested
10. **Turn Order**: SPD sort, tie-breaking by rarity then ID
11. **Energy System**: Charge rates, cap at 100, ultimate trigger

### Integration Tests (Worker)

1. **Campaign Start**: Stamina deducted, session created, team stats computed
2. **Campaign Complete (Victory)**: Rewards credited, progress updated, feature unlocks
3. **Campaign Complete (Defeat)**: No rewards, no progress update, no stamina refund
4. **Double Start**: Idempotency key prevents duplicate stamina deduction
5. **Locked Stage**: Cannot start a stage without clearing prerequisites
6. **Insufficient Stamina**: Returns 400 INSUFFICIENT_STAMINA
7. **Invalid Team**: Returns 400 if team contains characters user does not own
8. **Progress Endpoint**: Returns correct star totals and feature unlocks
9. **Milestone Claim**: Credits correct rewards, prevents double-claim
10. **Idle Claim**: Gold and XP calculated correctly based on elapsed time
11. **Idle Cap**: Accumulation stops at 12 hours

### Edge Cases

- Battle with 0 enemies (should not happen but defensive)
- All units have same SPD (tie-breaking correctness)
- Multi-wave stage: wave 2 enemies spawn correctly after wave 1 cleared
- Boss phase 3 transitions to victory immediately if killed during phase check
- Energy overflow: cap at max, no waste
- Chain attack infinite loop prevention (max per turn cap)
- Stage 1-1 has no prerequisites (always available)
- Stamina regen across timezone boundaries

## Integration Points

### Mobile App (Person 3 / Agent 4)

The mobile campaign agent needs these API types from `api-types.ts`:
- `CampaignStartRequest`, `CampaignStartResponse`
- `CampaignCompleteRequest`, `CampaignCompleteResponse`
- `CampaignProgressResponse`
- `ClaimMilestoneRequest`, `ClaimMilestoneResponse`
- `IdleClaimResponse`, `IdlePreviewResponse`

The mobile team imports the engine's `simulateBattle()` to run client-side rendering, using the seed from `CampaignStartResponse`. The client renders the battle with full juice effects using the `BattleEvent` stream. When complete, it submits the result to `POST /campaign/complete`.

### Battle Events for Client Juice

The `BattleEvent` tagged event system is designed for the mobile renderer:

| Event Type | Client Juice Effect |
|-----------|-------------------|
| `damage` | Damage number popup, HP bar chunk |
| `crit` | Screen shake + camera zoom + larger number |
| `kill` | Slow-mo 300ms + shatter effect |
| `element_advantage` | Element-colored hit effect + "WEAK!" popup |
| `weakness_break` | Full-screen flash + stun visual |
| `ultimate_used` | Camera zoom-in + screen flash + 3s cinematic |
| `chain_attack` | Combo counter + teammate slide-in animation |
| `dual_attack` | Split-screen flash + dual hit |
| `boss_phase_change` | Screen darken + boss transformation + BGM shift |
| `wave_complete` | "Wave N Clear" banner + brief pause |
| `victory` | Victory fanfare + star rating reveal |
| `defeat` | Defeat screen + remaining enemy HP display |

### Themes / Content Pipeline (Person 4)

Stage data lives in `zombie/themes/zombie-waifus/stages.json`. The seeding script reads this JSON and populates the `stages` table. New chapters or rebalanced enemy stats are deployed by updating the JSON and re-running the seed script.

Boss phases and weakness shield data will need to be added to stages.json. Current format only has basic enemy stats. The schema extension for bosses needs:
```json
{
  "boss": {
    "name": "Gravekeeper Malachar",
    "element": "decay",
    "hp": 3000, "atk": 120, "def": 80, "spd": 75,
    "skills": ["Raise Dead", "AoE Poison"],
    "weakness_shield": { "element": "holy", "hp": 500 },
    "phases": [
      { "phase": 1, "hp_range": "100-30%", "behavior": "standard" },
      { "phase": 2, "hp_range": "30-0%", "behavior": "enrage", "atk_multiplier": 1.5 }
    ]
  }
}
```

### Idle Rewards

The idle system (`POST /api/idle/claim`) depends on `user_progress.highest_stage_cleared` being updated by `POST /campaign/complete`. These are correctly sequenced -- campaign complete updates progress first, then idle rewards use the updated value.

## Risks & Open Questions

1. **Server Simulation Performance**: Full battle simulation on the server for validation could be slow for 3-wave boss stages. **Mitigation**: Use checkpoint-based validation instead of full re-simulation. The client sends HP sums at key turns; the server verifies these match a server-side simulation. If validation is too slow, fallback to statistical plausibility checks (turns within expected range for team power vs stage difficulty).

2. **Stages.json Schema Extension**: The current `stages.json` does not have weakness shield data, boss phase data, or wave-specific enemy compositions. These need to be added to the theme JSON. **Decision needed**: Should the implementer extend the existing stages.json, or should we create a separate `stages_extended.json` for battle-specific data?

3. **Equipment System Dependency**: The stat calculation pipeline includes equipment bonus, but the equipment system is not yet built. **Mitigation**: The `equipmentBonus` parameter is optional in `computeCombatStats()`. Initially, all characters fight with base stats + level + rank only. Equipment stats are added when that system is built.

4. **Chain Attack Balance**: The dual attack 5% chance is taken from Epic Seven, but may need tuning for our 4-unit team (vs E7's larger teams). May need to increase to 8-10% base chance. **Decision**: Start at 5%, tune based on playtesting.

5. **Offline Battle Simulation**: The research recommends showing "your team cleared stages X-Y while you were away." This requires simulating battles offline, which means running `simulateBattle()` potentially dozens of times on idle claim. **Mitigation**: For the initial implementation, offline rewards are currency-only (gold + XP). Offline stage progress is a Phase 2 enhancement that runs server-side batch simulation.

6. **Stamina Regen on Read vs Cron**: Stamina is computed on-read (not ticked by a background job). This is simpler but means the `stamina_updated_at` column needs updating on every stamina read. **Decision**: On-read is correct for the initial implementation. Background regen can be added later if needed.

7. **Multi-wave Enemy Data**: The current `stages.json` has a `waves` count per stage but does not include separate enemy lists per wave. For stages with 2-3 waves, we need either: (a) generate wave 2/3 enemies programmatically from wave 1 with scaling, or (b) extend stages.json with per-wave enemy arrays. **Recommendation**: Option (a) for initial implementation (scale enemies by 1.1x per wave), option (b) for precision once Person 4 provides detailed wave data.

8. **Battle Session Cleanup**: `battle_sessions` rows will accumulate over time. Need a cleanup strategy (pg_cron job to delete sessions older than 7 days). Add to migration comments.

## File Manifest

Files listed in implementation order:

### New Files
1. `zombie/packages/engine/src/rng.ts` -- seeded RNG
2. `zombie/packages/engine/src/stat-calc.ts` -- stat calculation pipeline
3. `zombie/packages/engine/src/formation.ts` -- formation grid + synergy
4. `zombie/packages/engine/src/stage.ts` -- stage progression logic
5. `zombie/packages/engine/src/battle-engine.ts` -- core battle simulation
6. `zombie/worker/src/db/migrations/003_battle_system.sql` -- database schema
7. `zombie/worker/src/lib/stamina.ts` -- stamina regen helper
8. `zombie/worker/src/routes/campaign.ts` -- campaign API routes
9. `zombie/worker/src/routes/idle.ts` -- idle reward routes
10. `zombie/packages/engine/src/__tests__/rng.test.ts` -- RNG tests
11. `zombie/packages/engine/src/__tests__/stat-calc.test.ts` -- stat calc tests
12. `zombie/packages/engine/src/__tests__/formation.test.ts` -- formation tests
13. `zombie/packages/engine/src/__tests__/stage.test.ts` -- stage logic tests
14. `zombie/packages/engine/src/__tests__/battle-engine.test.ts` -- battle engine tests

### Modified Files
15. `zombie/packages/engine/src/battle-types.ts` -- add ~15 new types
16. `zombie/packages/engine/src/battle.ts` -- enhance calculateDamage, createEnemyUnits
17. `zombie/packages/engine/src/api-types.ts` -- add campaign/battle/idle API types
18. `zombie/packages/engine/src/index.ts` -- add new module exports
19. `zombie/worker/src/lib/validation.ts` -- add Zod schemas for battle
20. `zombie/worker/src/index.ts` -- mount campaign and idle routes
