# Battle System -- Missing Work Tracker

> Generated: 2026-02-15
> Scope: Everything needed to make the battle/campaign/idle system shippable beyond the core engine + API

## Summary

The core battle engine (turn-based auto-battle with weakness break, chain attacks, ultimates, boss phases, 2x2 formation, seeded RNG) and the backend API (campaign start/complete/progress/milestones, idle claim/preview, stamina system) are fully implemented with 138+ engine unit tests. However, the system is not shippable: the mobile client renders battles as text-only HP bars + turn logs with zero visual "juice," there are no battle-specific audio assets, boss data in stages.json lacks structured phase/weakness-shield data the engine expects, and several backend features mentioned in the plan and research (sweep, replay, auto-repeat, battle log storage, server-side re-simulation) are not yet built. This tracker covers all gaps across visuals, audio, UI, content, backend, engine, integration, and testing.

## Categories

### 1. Visual & Animation (Mobile Client)

The BattleScreen currently renders units as small 80px text cards with element badges and HP bars. No character sprites, no attack animations, no VFX. The research document explicitly calls out "juice" (hitstop, screen shake, camera zoom, slow-mo) as the #1 differentiator between "watching numbers" and "watching a fight."

- [ ] **P0** Character battle sprites -- idle stance sprites for all 20 characters to display in the battle area instead of text-only cards (owner: art)
- [ ] **P0** Enemy sprites -- visual representations for all enemy types in stages.json (Feral Zombie, Crawler, Ice Shambler, Flame Ghoul, Shadow Wraith, etc. -- ~15 unique enemy types across 3 chapters) (owner: art)
- [ ] **P0** Boss sprites -- distinct larger sprites for the 6 boss characters (Gravekeeper Malachar, Queen Vesper, and 4 Ch2/Ch3 bosses) (owner: art)
- [ ] **P0** HP bar "white ghost" delayed damage effect -- when a unit takes damage, the red HP bar drops instantly but a white "ghost" bar follows slowly to show damage dealt (research Section 4 recommendation) (owner: mobile)
- [ ] **P0** Damage number popups -- floating damage numbers that spawn at the hit point, scale up, float upward, and fade out. White for normal, yellow for crits, red for enemy damage to player, element-colored for advantage hits (owner: mobile)
- [ ] **P0** Element-colored hit flash -- overlay a color flash on damaged units matching the attacker's element (green=Decay, blue=Frost, orange=Flame, purple=Shadow, gold=Holy) for 1-2 frames (owner: mobile)
- [ ] **P1** Hitstop effect (50-100ms freeze frame on hit) -- the research rates this as the single highest impact, lowest cost visual technique (owner: mobile)
- [ ] **P1** Screen shake on heavy hits -- random camera offset 3-8px for 100-200ms on crits, boss attacks, and weakness breaks (owner: mobile)
- [ ] **P1** Camera zoom on crits/kills -- lerp camera 20% closer over 200ms, hold 100ms, lerp back. Makes crits feel special (owner: mobile)
- [ ] **P1** Slow-mo on killing blow -- timescale to 0.3x for 300ms on kill events (owner: mobile)
- [ ] **P1** Screen flash on ultimates -- full white screen for 2 frames, then rapid fade to signal "big thing happening" (owner: mobile)
- [ ] **P1** "WEAK!" text popup on element advantage hits -- clear visual reinforcement that element countering is working (owner: mobile)
- [ ] **P1** Weakness break visual -- full-screen flash + stun visual overlay on the broken enemy, shield shatter particle effect (owner: mobile)
- [ ] **P1** Boss phase transition visual -- screen darken effect + boss transformation/color shift + "Phase 2!" text banner (owner: mobile)
- [ ] **P1** Wave complete banner -- "Wave N Clear" text banner with brief pause animation between waves (owner: mobile)
- [ ] **P1** Victory/defeat animation upgrade -- current overlay is a static modal. Needs: victory fanfare animation, star rating reveal with sequential star animations, reward items dropping in (owner: mobile)
- [ ] **P1** Battle event renderer -- system that consumes `BattleEvent[]` from the engine and maps each event type to the correct visual effect (damage popup, screen shake, zoom, etc.) using the event stream design from the plan (owner: mobile)
- [ ] **P1** Ultimate charge meter -- visible energy bar on each player unit portrait that fills as energy accumulates, with glow/pulse when full (owner: mobile)
- [ ] **P1** Turn order display -- horizontal bar at top showing next 5-8 units in turn order with current actor highlighted/enlarged (per research Section 4 recommendation) (owner: mobile)
- [ ] **P2** Particle trails on projectiles -- simple particle emitter following attack animations to make attacks visible and trackable (owner: mobile)
- [ ] **P2** Buff/debuff status icons -- small icons under HP bar with green border (buff) / red border (debuff), number overlay for stack count, pulse animation when about to expire (owner: mobile)
- [ ] **P2** Chain attack combo animation -- teammate slide-in animation + combo counter when dual attacks or chain attacks trigger (owner: mobile)
- [ ] **P2** Ultimate cinematic cut-in -- brief (2-3s) character-specific zoom-in animation when ultimate fires, per-character custom frames (owner: art + mobile)
- [ ] **P2** Boss HP bar at top of screen -- wider, more prominent HP bar for boss units, separate from regular enemy HP bars (owner: mobile)
- [ ] **P2** Chunked HP bars -- each segment represents 10-20% HP for clearer damage visualization (owner: mobile)
- [ ] **P2** Battle background art -- themed backgrounds per chapter (Ch1: ruined city, Ch2: frozen wasteland, Ch3: volcanic depths) instead of the generic ScreenBackground (owner: art)
- [ ] **P2** 3x speed animation scaling -- reduce animation frames at 3x, keep damage numbers visible for fixed real-time duration, increase screen shake amplitude to compensate for shorter duration (owner: mobile)

### 2. Audio & Sound Effects

The mobile app has SFX function stubs defined in sounds.ts for battle events (battle_victory, battle_defeat, critical_hit, heal_buff, enemy_death, shield_activate, element_advantage, boss_intro, skill_activate, wave_start, star_earn). However, actual audio FILE assets for these battle SFX keys need to be produced and mapped in the audio-manager. BGM tracks for battle are referenced but the actual files need to be verified/produced.

- [ ] **P0** Battle BGM track -- looping combat music for the main battle screen (the `playBGM('battle')` call exists but needs the actual audio file mapped in SCREEN_BGM) (owner: art)
- [ ] **P0** Victory fanfare SFX -- `battle_victory` key needs corresponding audio asset (owner: art)
- [ ] **P0** Defeat sound SFX -- `battle_defeat` key needs corresponding audio asset (owner: art)
- [ ] **P0** Normal hit impact SFX -- generic attack landing sound, not currently in the SFX list (needs new key: `hit_normal`) (owner: art)
- [ ] **P1** Critical hit SFX -- `critical_hit` key needs corresponding audio asset (heavier, meatier impact) (owner: art)
- [ ] **P1** Healing SFX -- `heal_buff` key needs corresponding audio asset (ethereal/magical sound) (owner: art)
- [ ] **P1** Enemy death SFX -- `enemy_death` key needs corresponding audio asset (dissolve/shatter sound) (owner: art)
- [ ] **P1** Element advantage SFX -- `element_advantage` key needs corresponding audio asset ("WEAK!" sting) (owner: art)
- [ ] **P1** Shield hit/break SFX -- `shield_activate` key needs corresponding audio asset for weakness shield impacts and break (owner: art)
- [ ] **P1** Boss intro SFX -- `boss_intro` key needs corresponding audio asset (dramatic horn/sting) (owner: art)
- [ ] **P1** Skill activation SFX -- `skill_activate` key needs corresponding audio asset (ability whoosh/cast sound) (owner: art)
- [ ] **P1** Wave start SFX -- `wave_start` key needs corresponding audio asset (transition chime) (owner: art)
- [ ] **P1** Star earned chime -- `star_earn` key needs audio, played sequentially during victory screen star reveal (owner: art)
- [ ] **P1** Boss phase transition BGM shift -- the research recommends changing the BGM on boss phase changes. Needs: boss-phase-2 variant or intensity shift within the battle BGM (owner: art)
- [ ] **P1** Element-specific hit SFX variants -- 5 different impact sounds matching element type (decay=wet/organic, frost=crystalline/crack, flame=sizzle/whoosh, shadow=whisper/void, holy=chime/radiant) (owner: art)
- [ ] **P1** Ultimate activation SFX -- bass-drop style sound (half-second silence then heavy bass hit) per research recommendation, not currently in SFX list (needs new key: `ultimate_activate`) (owner: art)
- [ ] **P2** Per-damage-type attack SFX -- different sounds for slash, pierce, magic, fire, ice attack animations (owner: art)
- [ ] **P2** Character voice lines on skill use -- research rates these as medium priority. Voice configs exist for 13 characters in `themes/zombie-waifus/voice-configs/`. Needs: actual voice audio files + integration into battle event system (owner: art)
- [ ] **P2** Ambient battle environment audio -- subtle background atmosphere (wind, ruins crumbling, fire crackling) per chapter theme (owner: art)
- [ ] **P2** Dual attack / chain attack trigger SFX -- special combo sound when chain or dual attacks fire (needs new key: `chain_attack`) (owner: art)

### 3. UI/UX Screens & Components

The mobile app has basic screens (ChapterSelectScreen, StageGridScreen, StageDetailScreen, TeamFormationScreen, BattleScreen) with functional but minimal UI. Several critical screens and components are missing or need significant upgrades.

- [ ] **P0** Battle results screen -- currently the victory/defeat is an overlay inside BattleScreen showing text rewards. Needs: dedicated results screen with animated star reveal, itemized reward breakdown, XP/gold gain animation, "Next Stage" / "Retry" / "Exit" buttons, first-clear bonus highlight (owner: mobile)
- [ ] **P0** Campaign map / stage detail integration with real API -- the existing screens use mock data and the local battle store. Needs: wiring to `POST /api/campaign/start`, `POST /api/campaign/complete`, `GET /api/campaign/progress` via React Query hooks (owner: mobile)
- [ ] **P0** Formation position picker in TeamFormationScreen -- the screen lets you pick 4 characters but does NOT have a 2x2 grid for assigning front/back positions. The API expects `formation: Record<string, FormationPosition>` but the UI only shows 4 sequential slots. Needs: visual 2x2 grid where you drag/tap characters into front_left, front_right, back_left, back_right (owner: mobile)
- [ ] **P0** Stamina display + regen timer -- needs to appear in the campaign header showing current/max stamina, time until next point, and warning when attempting a stage with insufficient stamina (owner: mobile)
- [ ] **P0** Synergy bonus display -- the API returns synergy_bonuses in CampaignStartResponse. Needs: pre-battle synergy summary showing which bonuses are active and which units they affect (owner: mobile)
- [ ] **P1** Idle rewards claim screen -- the API endpoints `POST /api/idle/claim` and `GET /api/idle/preview` exist but there is no mobile screen to display or claim idle rewards. Needs: "Welcome Back" popup or tab showing accumulated gold/XP, time elapsed, claim button, and accumulated item display (owner: mobile)
- [ ] **P1** Chapter star milestone UI -- the API endpoint `POST /api/campaign/claim-milestone` exists but there is no milestone reward display in the chapter screens. Needs: star progress bar per chapter with claimable milestone tiers at 15/30/45/60 stars (owner: mobile)
- [ ] **P1** Enemy info panel -- tap an enemy during battle to see its element, HP, status effects, weakness shield status. Currently no way to inspect enemy details (owner: mobile)
- [ ] **P1** Battle speed unlock indication -- speed tiers (2x at stage 1-4, 3x at stage 2-1) are enforced by the backend but the mobile speed toggle does not disable unavailable tiers or show unlock progress (owner: mobile)
- [ ] **P1** Defeat tips / retry screen -- research recommends showing WHY the player lost (element mismatch, under-leveled, no healer) and suggesting improvements. Currently just shows "DEFEAT" with a retreat button (owner: mobile + design)
- [ ] **P1** Battle log sidebar -- the existing turn log is minimal (last 20 entries as text). Research recommends a scrolling text log that stays readable at all speed tiers. Needs: persistent sidebar with action icons, filterable by unit (owner: mobile)
- [ ] **P1** Power comparison indicator -- show player team power vs stage recommended power with clear visual (green/yellow/red) indicator before battle starts (owner: mobile)
- [ ] **P2** Stage sweep / auto-clear UI -- for stages already 3-starred, allow instant clear without watching the battle. Backend feature needed first (see Section 5) (owner: mobile + backend)
- [ ] **P2** Battle replay on defeat -- research highlights AFK Arena's "replay with changes" as high impact. Allow player to rewatch the battle log and swap units before retrying (owner: mobile + engine)
- [ ] **P2** Formation recommendation system -- auto-suggest optimal formation positions based on character classes (tanks front, DPS/healers back) with visual indication (owner: mobile)
- [ ] **P2** Equipment slot preview in team formation -- once equipment system exists, show equipped gear per character in the team formation screen (owner: mobile)

### 4. Content & Data

Stage data exists for all 60 stages across 3 chapters in stages.json + stages_ch2_ch3.json. However, the data format has gaps relative to what the battle engine's `FullStageData` type expects.

- [ ] **P0** Boss phase data in structured format -- stages.json boss entries have `skills: string[]` (human-readable text like "Enrages below 30% HP") instead of the structured `BossPhase[]` with `hpThreshold`, `behaviors: BossBehavior[]` that the engine expects. All 6 bosses need conversion to the engine schema (owner: design + backend)
- [ ] **P0** Weakness shield data for enemies -- `FullStageData.enemyWeaknessShields` and `bossWeaknessShield` fields are optional and currently NOT populated in any stage JSON. The weakness break system is fully built in the engine but has no content to work with. Need to add `weakness_shield: { element, hp }` to elite enemies and all bosses (owner: design)
- [ ] **P0** Multi-wave enemy compositions -- stages with `waves: 2` or `waves: 3` in stages.json only have one `enemies` array. The engine supports `waveEnemies: EnemyData[][]` for per-wave compositions, and falls back to scaling wave 1 enemies by 1.1x per wave. Need explicit wave data for elite and boss stages (owner: design)
- [ ] **P0** Turn limit values in stage data -- stages.json does not include `turn_limit` per stage. The `stages` DB table has a `turn_limit INTEGER NOT NULL DEFAULT 20` column, and the engine's `getDefaultTurnLimit()` computes them by type+chapter, but the actual seeded data may all use the default. Verify and tune per-stage turn limits for balanced difficulty (owner: design)
- [ ] **P1** Chain attack configurations per character -- the engine supports `ChainAttackConfig[]` per character but `chainConfigs` is currently an empty object `{}` in `simulateBattle()`. Need to define which characters have follow-up/chain attack triggers (e.g., "on_enemy_killed", "on_ally_attacked") in character data (owner: design + engine)
- [ ] **P1** Boss skill data as SkillData -- boss entries in stages.json have `skills: string[]` (descriptive text). The engine's boss AI currently uses the same basic skill selection as regular enemies. Need structured `SkillData[]` for bosses with actual multipliers, targets, and cooldowns (owner: design)
- [ ] **P1** Enemy skill diversity -- regular enemies currently only use basic attacks (skillIndex: 0). The enemy AI in battle-engine.ts has logic for using abilities (30% chance when off cooldown) but enemies in stages.json have no `skills` array. Add 1-2 abilities per elite enemy type (owner: design)
- [ ] **P1** Stage difficulty tuning / balance pass -- all 60 stages have recommended_power and enemy stats but these have not been playtested against the actual engine simulation. Need a balance pass comparing expected team power at each stage vs simulation outcomes (owner: design + engine)
- [ ] **P1** Reward balance pass -- first_clear, repeatable, and star_3_bonus rewards exist for all stages but gold/brains amounts have not been verified against the overall economy (pull costs, stamina regen, idle rates). Need spreadsheet-level analysis (owner: design)
- [ ] **P2** Environmental hazard data -- the research mentions environmental mechanics (stage-specific modifiers, DPS check windows). The engine's `mechanics` field in StageData exists but is only used for tutorial flags. Could add stage-specific modifiers like "all units take 5% Frost damage per turn" (owner: design + engine)
- [ ] **P2** Hard mode stage variants -- unlocked at stage 60 per the feature unlock table. No hard mode stage data exists yet. Would need scaled enemy stats + additional mechanics for all 60 stages (owner: design)
- [ ] **P2** Character-specific ultimate animations data -- need metadata per character defining what their ultimate looks like (camera angle, effect color, duration) for the mobile renderer to use (owner: design + art)

### 5. Backend Features (Not Yet Built)

The campaign and idle API routes are complete for the core flow. Several features mentioned in the plan, research, or feature unlock table are not yet implemented on the backend.

- [ ] **P0** Server-side battle re-simulation for validation -- the plan specifies the server should re-simulate the battle with the same seed+team to validate client-reported results. Campaign `/complete` currently only does plausibility checks (turns within bounds, allies_survived <= team size, seed match). Full validation requires calling `simulateBattle()` from the worker routes and comparing results (owner: backend)
- [ ] **P1** Battle session cleanup / TTL -- `battle_sessions` rows accumulate indefinitely. Need a cleanup strategy (pg_cron job or periodic cleanup endpoint to delete sessions older than 7 days, as noted in the plan's risks section) (owner: backend)
- [ ] **P1** Sweep / auto-clear endpoint -- for 3-starred stages, allow instant clear that awards repeatable rewards without running simulation. Needs: `POST /api/campaign/sweep` endpoint with stage_id, validation that stage has 3 stars, stamina deduction, reward grant (owner: backend)
- [ ] **P1** Auto-repeat farming endpoint -- unlocked at stage 1-8. Needs: `POST /api/campaign/auto-repeat` that runs N battles on a given stage, deducting stamina per run, with batch reward response (owner: backend)
- [ ] **P1** Skip ticket system -- unlocked at stage 3-1 (stage 41). Needs: skip ticket item tracking in inventory/users table, `POST /api/campaign/skip` endpoint, skip ticket rewards from milestone/event sources (owner: backend)
- [ ] **P1** Battle log storage -- the engine produces a full `BattleEvent[]` log per battle. Currently this is NOT stored in the DB (only client-side). For replay functionality, need to store the event log (or just the seed+team, since it is deterministic) in `battle_sessions.summary_json` or a separate table (owner: backend)
- [ ] **P1** Gold transaction type in DB enum -- campaign.ts has a comment: "NOTE: currency_type 'free' is incorrect for gold (gold != free_currency), but cost_type_enum only has 'free' | 'premium'. Needs schema migration to add 'gold'." This should be fixed before launch (owner: backend)
- [ ] **P1** Stamina refill endpoint -- `STAMINA_CONFIG.freeRefillsPerDay: 1` is defined but there is no endpoint to use it. Needs: `POST /api/stamina/refill` with daily free refill tracking + premium currency refill option (owner: backend)
- [ ] **P1** Account XP / level-up from battle rewards -- idle claim credits XP to `user_progress.account_xp` but campaign battles do not award account XP. Also, there is no level-up logic (when does account_xp cause account_level to increase?). Need: XP reward in campaign complete + level-up threshold table + notification (owner: backend + design)
- [ ] **P2** Battle replay API -- `GET /api/campaign/replay/:battleId` to retrieve the seed + team + stage data for a past battle, allowing the client to re-simulate and render (owner: backend)
- [ ] **P2** Offline stage progress simulation -- the research recommends "your team cleared stages X-Y while you were away." The plan marks this as Phase 2. Needs server-side batch simulation on idle claim (owner: backend + engine)
- [ ] **P2** Stage leaderboard endpoint -- fastest clear times or lowest level clears per stage. Research mentions "social/competitive PvE" as a 2025-2026 trend (owner: backend)
- [ ] **P2** Equipment drop RNG on stage completion -- the API types define `equipment_drop` in `CampaignCompleteResponse` but the complete endpoint never generates equipment drops. Needs equipment system first (owner: backend)
- [ ] **P2** Push notification for stamina full -- when stamina reaches max after regen, send a push notification to bring the player back (owner: backend + mobile)

### 6. Engine Enhancements

The battle engine handles the core simulation loop well. Several mechanics mentioned in the plan and research are partially implemented or have room for enhancement.

- [ ] **P1** Status effect system beyond break debuffs -- the engine handles break-specific debuffs (Poison, Freeze, Burn, Blind, Weakness) and basic ATK/DEF/SPD stat modifications. Missing: buff application from skills (e.g., tank taunt, support ATK buff), general-purpose buff/debuff from character abilities, cleanable debuffs (owner: engine)
- [ ] **P1** Healing skill type distinction -- the engine uses `skill.target === 'ally' || 'all_allies'` to detect heals but healing multiplier is hardcoded as `atk * multiplier * 0.5`. Need proper healing formula that scales differently from damage (owner: engine)
- [ ] **P1** AoE skill resolution -- skills with `target: 'all_enemies'` are detected in the AI but the damage loop in `simulateBattle()` only resolves damage against a single `damageTarget`. AoE skills should hit all alive enemies (owner: engine)
- [ ] **P1** Boss behavior execution beyond enrage -- the engine handles `enrage` BossBehavior (increases ATK). The other 8 behavior types defined in battle-types.ts (damage_reduction, summon, aoe_dot, stealth, heal_per_turn, cleanse_debuffs, execute, speed_boost) are defined but NOT executed in the simulation loop. Need to implement each in the boss phase transition handler (owner: engine)
- [ ] **P1** Summoned unit spawning -- the `summon` BossBehavior type is defined but the engine does not actually add new units to the enemies array when a summon behavior triggers. Need: create new BattleUnit from the summon config and add to the active enemies (owner: engine)
- [ ] **P1** Miss/dodge mechanic -- `BattleEventType` includes 'miss' and 'dodge' but the damage resolution never produces these events. Blind debuff (from Shadow break) sets `value: -50` but the engine does not check for miss chance during damage resolution. Need: miss chance check in `resolveDamage()` when attacker or defender has relevant status effects (owner: engine)
- [ ] **P2** Ultimate interrupt system (HSR-style) -- the research recommends ultimates that can fire at ANY time, even during enemy turns. Current engine only fires ultimates during the unit's normal turn. This is a significant architectural change to the turn loop (owner: engine + design)
- [ ] **P2** Combat Readiness / speed manipulation -- the research mentions speed bar manipulation (push/pull turn order) as strategic depth. Current engine recalculates turn order each turn based on fixed SPD. Could add CR system where skills modify turn order dynamically (owner: engine + design)
- [ ] **P2** Soulburn / skill enhancement mechanic -- research references Epic Seven's system where accumulated resources power up skills mid-combat. Could be a future layer on top of the energy system (owner: design + engine)
- [ ] **P2** Replay checkpoint system -- the plan mentions "checkpoint-based validation" where the client sends HP sums at key turns for the server to verify. The `event_checkpoints` field exists in `CampaignCompleteRequest` but is not validated against a server simulation (owner: engine + backend)

### 7. Integration & Polish

Connecting the battle system to the rest of the game's systems.

- [ ] **P0** Battle store wiring to real API -- the mobile `stores/battle.ts` uses a local simulation with `Math.random()` (known security bug, see `ops/bugs/`). Needs: replace with server-authoritative flow (call `/campaign/start` to get seed+data, run client-side simulation with seeded RNG for rendering only, submit result to `/campaign/complete`) (owner: mobile)
- [ ] **P0** Engine import in mobile app -- the mobile battle store should import `simulateBattle`, `createSeededRng`, `createFormationUnits`, `calculateSynergyBonuses`, `applySynergyBonuses` from `@zombie-gacha/engine` for client-side rendering. Currently the store has its own simplified battle logic (owner: mobile)
- [ ] **P0** Stamina deduction wiring -- the team formation / stage detail screens need to show current stamina, check affordability, and pass idempotency key to the `/campaign/start` request (owner: mobile)
- [ ] **P1** Campaign progress persistence -- chapter select and stage grid screens need to load progress from `/api/campaign/progress` and show cleared stages, star counts, locked/unlocked status, chapter star totals (owner: mobile)
- [ ] **P1** Feature unlock gating on mobile -- the backend returns `unlocked_features[]` from progress endpoint. Mobile needs to gate UI elements: hide idle rewards tab until stage 1-5, hide equipment until 1-25, show locked speed tiers, etc. (owner: mobile)
- [ ] **P1** Battle reward inventory integration -- when campaign complete awards gold/brains/pull_tickets, the mobile app's user store currency balances need to update without a full refresh (owner: mobile)
- [ ] **P1** Idle reward integration with home screen -- idle rewards should be surfaced on the home/main screen with a "Claim" button showing preview amounts and time accumulated (owner: mobile)
- [ ] **P1** Stage data seeding to production DB -- stages.json and stages_ch2_ch3.json contain all stage data but the seed script (`pnpm seed:neon`) needs to include stage seeding. The plan's Step 16 describes this but implementation status is unclear (owner: backend)
- [ ] **P1** Migration 003 deployment -- the battle system schema migration (battle_sessions, user_stage_progress, user_progress, user_chapter_milestones, user_idle_state, stages tables + users.stamina/gold columns) needs to be applied to production Neon (owner: backend -- user must run `pnpm migrate:prod`)
- [ ] **P2** Campaign progress to feature unlock notifications -- when a player clears a stage that unlocks new features (speed_2x, idle_rewards, etc.), show a celebratory notification/popup (owner: mobile)
- [ ] **P2** Battle summary to social sharing -- shareable battle result card with MVP, biggest hit, star rating for social media (owner: mobile)
- [ ] **P2** Push notification for idle rewards cap -- when idle accumulation hits the 12-hour cap, notify the player to claim (owner: backend + mobile)

### 8. Testing & QA

The engine has 138+ unit tests covering determinism, damage formula, formation, synergy, weakness break, chain attacks, boss phases, star rating, turn order, and energy. Gaps remain in integration testing, E2E testing, load testing, and balance testing.

- [ ] **P0** Worker integration tests for campaign routes -- no integration tests exist for `/api/campaign/start`, `/complete`, `/progress`, `/claim-milestone`. Need tests covering: successful battle flow, insufficient stamina, locked stage, invalid team, first clear vs repeat, milestone claim, idempotency key (owner: backend)
- [ ] **P0** Worker integration tests for idle routes -- no integration tests exist for `/api/idle/claim` and `/preview`. Need tests covering: accumulation over time, 12-hour cap, account level multiplier, zero-stage edge case (owner: backend)
- [ ] **P1** Battle engine edge case tests -- the plan lists several edge cases not all of which are verified: multi-wave stage wave transitions, boss phase 3 killing during phase check, energy overflow cap, chain attack infinite loop prevention with max-per-turn, stamina regen across timezone boundaries (owner: engine)
- [ ] **P1** E2E test: full campaign flow -- Playwright test covering: login -> campaign progress -> stage select -> team formation -> start battle -> complete -> verify rewards + progress update -> idle preview -> idle claim (owner: backend)
- [ ] **P1** Engine test: AoE skill resolution -- verify that `target: 'all_enemies'` skills hit multiple enemies (this is currently broken, see Section 6) (owner: engine)
- [ ] **P1** Engine test: all boss behavior types -- only `enrage` is tested in the engine. Need tests for damage_reduction, summon, aoe_dot, stealth, heal_per_turn, cleanse_debuffs, execute, speed_boost (mirrors Section 6 gaps) (owner: engine)
- [ ] **P1** Concurrent stamina deduction test -- verify that two simultaneous `/campaign/start` requests for the same user cannot double-spend stamina (the CHECK constraint should catch this, but needs a test) (owner: backend)
- [ ] **P2** Balance simulation test suite -- automated test that simulates battles at each stage with "expected" team power levels to verify difficulty curve. Flag stages that are impossible or trivially easy at the recommended power (owner: engine + design)
- [ ] **P2** Load test campaign endpoints -- simulate 100+ concurrent users starting/completing battles to verify DB transaction handling under contention (owner: backend)
- [ ] **P2** Mobile component tests for battle screens -- unit tests for BattleScreen, TeamFormationScreen, BattleHUD, UnitCard components with mocked battle store (owner: mobile)
- [ ] **P2** Determinism regression test -- test that the same seed+team+stage produces byte-identical BattleResult across engine versions. Store golden test fixtures and compare on CI (owner: engine)
