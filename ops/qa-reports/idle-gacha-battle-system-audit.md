# QA Report: Idle Gacha Battle System

> Date: 2026-02-15
> Plan tested: ops/plans/implement-idle-gacha-battle-system.md
> Status: PARTIAL

## Summary

The idle gacha battle system is substantially implemented with good overall code quality. All 17 plan steps are represented in the codebase, typecheck passes cleanly, and all 289 engine tests plus worker tests pass. However, 8 bugs were found across the engine and worker code -- 2 High severity (determinism-breaking `Date.now()` in engine, TEXT comparison in SQL for stage progress), 4 Medium (rng default parameter, missing team uniqueness validation, stale stamina in response, XP not credited), and 2 Low (transaction ID reuse, formation auto-assign ignoring taken positions). None are Critical but the two High-severity bugs will cause incorrect behavior in production.

## Tests Run
- [x] Typecheck (`pnpm typecheck`) -- PASS, all packages clean
- [x] Unit tests (`pnpm test`) -- PASS, 289 engine tests, 1 worker test, 145 mobile tests
- [x] Security checklist audit -- detailed below
- [x] Code review (patterns, conventions) -- detailed below
- [x] Edge case analysis -- detailed below

## Security Checklist Results

### 1. Auth middleware on all routes
- [x] `campaignRoutes.use('*', authGuard)` -- line 37 of campaign.ts
- [x] `idleRoutes.use('*', authGuard)` -- line 24 of idle.ts
- PASS: All campaign and idle endpoints require authentication.

### 2. Zod validation on all inputs
- [x] POST /start uses `CampaignStartSchema` -- campaign.ts:221
- [x] POST /complete uses `CampaignCompleteSchema` -- campaign.ts:530
- [x] POST /claim-milestone uses `ClaimMilestoneSchema` -- campaign.ts:866
- [x] GET /progress -- no body to validate, correct
- [x] GET /idle/preview -- no body to validate, correct
- [x] POST /idle/claim -- no body to validate, correct (idempotent by design)
- PASS: All mutable endpoints with request bodies have Zod schemas.

### 3. Parameterized queries (no SQL injection)
- [x] All queries in campaign.ts use `$1`, `$2`, etc. with `.unsafe()` -- parameterized
- [x] All queries in idle.ts use parameterized queries
- [x] The `LIKE` pattern in claim-milestone (line 897) is sanitized: `chapterNum` is stripped to digits-only via `.replace(/[^0-9]/g, '')`
- PASS: No string concatenation in SQL.

### 4. safeParseJson for DB JSON
- [x] `safeParseJson(stage.enemies_json, [])` -- campaign.ts:311-320
- [x] `safeParseJson(stage.rewards_json, ...)` -- campaign.ts:318-320 and 591-595
- [x] `safeParseJson(ch.c_stats_json, {})` -- campaign.ts:323
- [x] `safeParseJson(session.team_json, [])` -- campaign.ts:576
- [x] `safeParseJson(cached.response_json, {})` -- campaign.ts:234
- PASS: No bare `JSON.parse()` in any route file.

### 5. Transaction atomicity for multi-step mutations
- [x] /start: idempotency key + stamina deduction + battle session creation -- all in one `transaction()` -- campaign.ts:467-489
- [x] /complete: battle session update + stage progress + user progress + idle state + gold + brains -- all in one `transaction()` -- campaign.ts:670-753
- [x] /claim-milestone: milestone claim + reward credit -- all in one `transaction()` -- campaign.ts:928-954
- [x] /idle/claim: last_claim_at + gold credit + audit log -- all in one `transaction()` -- idle.ts:212-234
- PASS: All multi-step mutations use `transaction()`.

### 6. Idempotency key inside transaction
- [x] Idempotency key INSERT is the first statement in the /start transaction -- campaign.ts:469-473
- [x] UNIQUE constraint violation handler returns cached result -- campaign.ts:502-509
- PASS: Matches the pattern from SECURITY.md.

### 7. Secure randomness (no Math.random)
- [x] Battle seed generated with `crypto.getRandomValues` -- campaign.ts:43-46
- [x] Engine battle simulation uses seeded RNG (mulberry32) passed as parameter, no defaults
- [x] No `Math.random()` calls in any campaign/idle/battle file
- [!] `calculateDamage` in battle.ts has `rng = secureRandom` default (see bug ticket)
- PARTIAL: The new code is correct, but the existing `calculateDamage` has a default that violates the rule.

### 8. Error responses don't leak DB details
- [x] All catch blocks log `err.message` internally and return generic `INTERNAL_ERROR` -- campaign.ts:512, 755, 964; idle.ts:236
- [x] Specific constraint violations (23514, 23505) have user-friendly messages
- PASS: No SQL leakage.

### 9. Queries scoped to userId from JWT
- [x] All queries include `user_id = $1` or `WHERE id = $1` with userId from `c.get('userId')`
- [x] Battle session load verifies `user_id = $2` -- campaign.ts:539
- PASS: No cross-user data access possible.

### 10. Stamina/gold non-negative constraints
- [x] `CHECK (stamina >= 0)` on users table -- migration line 21
- [x] `CHECK (gold >= 0)` on users table -- migration line 23
- [x] Code-level guard: `currentStamina < stage.stamina_cost` check before deduction -- campaign.ts:303
- [x] CHECK constraint failure (23514) handled as INSUFFICIENT_STAMINA -- campaign.ts:494
- PASS: Double-guarded (code + DB constraint).

### 11. Battle session prevents double-completion
- [x] Session status checked: `if (session.status !== 'in_progress')` returns BATTLE_ALREADY_COMPLETE -- campaign.ts:547-552
- [x] Session status updated to 'completed' or 'defeat' in transaction -- campaign.ts:672-675
- PASS: Double-completion prevented.

## Findings

### Bugs Filed

| Ticket | Severity | Title |
|--------|----------|-------|
| `ops/bugs/battle-engine-date-now-breaks-determinism.md` | High | Date.now() in getBreakDebuff breaks battle replay determinism |
| `ops/bugs/highest-stage-text-comparison-in-sql.md` | High | highest_stage_cleared SQL comparison uses TEXT ordering instead of numeric |
| `ops/bugs/calculate-damage-rng-default-parameter.md` | Medium | calculateDamage in battle.ts still has default rng parameter |
| `ops/bugs/campaign-start-no-team-id-uniqueness-check.md` | Medium | CampaignStartSchema allows duplicate character IDs in team_ids |
| `ops/bugs/campaign-complete-returns-stale-stamina.md` | Medium | POST /campaign/complete returns stale stamina without regen calculation |
| `ops/bugs/idle-claim-xp-not-credited.md` | Medium | POST /idle/claim calculates XP but never credits it to the user |
| `ops/bugs/campaign-complete-gold-transaction-duplicate-id.md` | Low | Campaign /complete gold transaction uses pre-allocated ID and wrong currency_type |
| `ops/bugs/auto-assign-position-ignores-taken-positions.md` | Low | autoAssignPosition ignores already-taken positions |

### Passes

- **Engine pure functions**: All engine files (rng.ts, formation.ts, battle-engine.ts, stat-calc.ts, stage.ts) are pure -- no I/O, no DB, no HTTP calls. Correct separation of concerns.
- **Type safety**: All new types in battle-types.ts are well-defined with proper JSDoc. No `any` types in engine code (some `as` casts in battle-engine.ts are reasonable). API types in api-types.ts match the route response shapes.
- **Test coverage**: Excellent unit tests for all engine modules (rng: 7 tests, stat-calc: 19, formation: 20, stage: 38, battle-engine: 54). Tests use seeded RNG for determinism. Tests cover edge cases including 0 stats, max values, and boundary conditions.
- **Migration quality**: Clean up/down migration pair. `IF NOT EXISTS` / `IF EXISTS` used throughout. Rollback correctly drops tables in reverse dependency order. Includes both battle and infection tables.
- **Route mounting**: Both `campaignRoutes` and `idleRoutes` correctly mounted in index.ts at `/api/campaign` and `/api/idle`.
- **Synergy bonus logic**: Correct element counting and balanced team detection. Tests verify all thresholds (2/3/4 same element, balanced comp).
- **Star rating logic**: Correct boundary conditions. Tests verify 0/1/2/3 star thresholds with proper edge cases.
- **Stamina regen calculation**: `computeCurrentStamina` correctly handles cap, regen rate, and next regen time. Returns all needed values including `nextRegenAt`.
- **Idle reward calculation**: Gold/XP formulas match spec (gold = stage * 15/hr, xp = stage * 8/hr, 12hr cap). Account level multiplier tiers correct.
- **Battle simulation determinism**: Same seed produces same result (verified by test). Event log is complete and well-structured.
- **Formation rules**: Front row absorbs damage first, back row protected. Tests cover alive/dead front row scenarios.
- **Weakness break system**: Element-matching double damage, element-specific debuffs (poison/freeze/burn/blind/weakness). Break stun for 1 turn. Tests comprehensive.
- **Turn order**: SPD descending, rarity tie-break (F2P friendly), deterministic ID fallback.

### Warnings (not bugs, but worth noting)

1. **No server-side battle re-simulation in /complete**: The plan says the server should re-simulate the battle with the same seed to validate results (Step 12, point 3). The current implementation only does "basic plausibility validation" (allies_survived <= team size). The comment says "Server cannot fully re-simulate yet (engine not connected)". This is acknowledged in the code but leaves a validation gap. A player could fabricate a victory result.

2. **Battle session cleanup not implemented**: The plan mentions needing a `pg_cron` job to delete sessions older than 7 days (Risk #8). No cleanup mechanism exists. The `battle_sessions` table will grow unbounded.

3. **Seeding script not updated**: Step 16 calls for extending the seed script to load stages from stages.json into the `stages` table. This was not verified (seed scripts are in `tools/` which is out of scope per CLAUDE.md ignore list). Worth confirming with Person 4.

4. **Boss phase transitions may be skipped**: If a boss is dealt massive damage that crosses multiple phase thresholds in one hit (e.g., from 80% to 15% HP), the `checkBossPhaseTransition` function iterates phases from highest threshold to lowest and returns the first match. This means phase 2 (50% threshold) gets returned, but phase 3 (20% threshold) is skipped until the next damage event. The plan's design may intend this (gradual phase progression), but it could also mean a one-shot kill skips all phase events.

5. **`rng` parameter on `calculateDamage` vs `resolveDamage`**: The new `resolveDamage` in battle-engine.ts correctly has no default. But `calculateDamage` and `calculateDamageExtended` in battle.ts have different signatures -- `calculateDamage` has a default, `calculateDamageExtended` does not. This inconsistency could confuse callers.

6. **Chain attack configs always empty**: In `simulateBattle()`, `chainConfigs` is initialized as an empty object (line 804) with a comment "could be loaded per character in the future." This means the configured chain attack system (on_enemy_killed, on_crit, etc.) never fires. Only the dual attack random chance works. This is a missing feature, not a bug -- but worth noting since the plan includes chain attacks as an in-scope feature.

7. **Energy system gives flat 10 per damage resolution, not per turn**: The `updateEnergy` function adds `ENERGY_PER_TURN_FLAT = 10` every time it's called. It's called once per damage event, not once per turn. So a unit that deals damage 3 times in a turn (basic + chain + dual) gets 30 flat energy, not 10. The plan says "energy_from_turn = 10 (flat per turn for everyone)" suggesting it should be once per turn.

8. **No `@flow` tags on worker route files**: The campaign.ts and idle.ts routes have `@flow` tags in the file-level docblock, which is correct. But the stamina.ts helper is missing `@flow idle-claim` and `@flow idle-preview`.

## Step-by-Step Plan Verification

| Step | Description | Implemented | Notes |
|------|-------------|-------------|-------|
| 1 | Battle engine types | Yes | All types in battle-types.ts match plan |
| 2 | Seeded RNG | Yes | rng.ts with mulberry32, matches plan exactly |
| 3 | Formation + synergy | Yes | formation.ts matches plan |
| 4 | Battle simulation engine | Yes | battle-engine.ts, comprehensive implementation |
| 5 | Stat calculation | Yes | stat-calc.ts matches plan exactly |
| 6 | Update battle.ts | Yes | Added options param; kept backward compat but rng default issue |
| 7 | Update engine index.ts | Yes | All new modules exported |
| 8 | Stage logic module | Yes | stage.ts matches plan, plus getSpeedTierUnlocked bonus |
| 9 | Database migration | Yes | 002_campaign_battle_system.up.sql + .down.sql |
| 10 | API types | Yes | All campaign/idle types added to api-types.ts |
| 11 | Zod schemas | Yes | CampaignStartSchema, CampaignCompleteSchema, ClaimMilestoneSchema |
| 12 | Campaign routes | Yes | All 4 endpoints implemented |
| 13 | Idle routes | Yes | Both endpoints implemented |
| 14 | Stamina helper | Yes | stamina.ts with computeCurrentStamina |
| 15 | Route mounting | Yes | Both routes mounted in index.ts |
| 16 | Stage seeding | Not verified | tools/ is out of scope per CLAUDE.md |
| 17 | Engine unit tests | Yes | All 5 test files created, 138 tests pass |

## Recommendations

1. **Fix the two High-severity bugs before deploying**: The `Date.now()` determinism issue and the TEXT comparison for highest_stage_cleared will cause real user-facing problems.

2. **Add server-side battle re-simulation**: The current plausibility check is weak. At minimum, re-run `simulateBattle()` with the same seed on `/complete` and compare the result status and turn count. This is the core anti-cheat mechanism described in the plan.

3. **Implement chain attack config loading**: The chain attack system types and checking logic exist but are never populated. Either load configs from character data or remove the dead code to avoid confusion.

4. **Fix energy per-turn vs per-event**: Decide whether the 10 flat energy is per turn or per action, then adjust `updateEnergy` accordingly. The current behavior (per action) may be intentional for faster-paced gameplay.

5. **Add battle session cleanup**: Either a scheduled job or a query that cleans up old sessions on each new battle start (`DELETE FROM battle_sessions WHERE started_at < NOW() - INTERVAL '7 days' AND status != 'in_progress'`).
