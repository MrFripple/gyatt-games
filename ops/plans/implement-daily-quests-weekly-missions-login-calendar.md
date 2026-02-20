# Plan: Daily Quests, Weekly Missions & Enhanced Login Calendar

> Created: 2026-02-14
> Status: draft
> Priority: P2 (medium)
> Estimated Size: XL

## Summary

Build the core "15-minute daily session" engagement loop: 5 daily quests with completion bonus, 7 weekly missions with bonus, and an enhanced 30-day login calendar with rich rewards (currency, items, pull tickets, shard selectors). Quest progress is tracked as side effects of existing gameplay actions (pull, campaign, tower, etc.), using a lazy-reset pattern (no cron jobs).

## Research References

- `ops/research/engagement-retention-mechanics.md` — daily quest systems are the #1 DAU driver
- `ops/research/effective-revenue-patterns.md` — daily engagement loops correlate with conversion
- `zombie/docs/implementation/IMPL_DAILY_QUESTS.md` — full design document (reward tables, DB schema, reset logic)

## Prerequisites

- Auth system (done)
- Pull system (done — pull.ts is where quest progress gets wired)
- Currency system (done — `free_currency`, `premium_currency` on users)
- Campaign, tower, idle, PvP, character upgrade endpoints (NOT done — quest triggers for these are deferred)

## Scope

### In Scope
- Engine: quest definitions, calendar rewards, pure date helpers
- DB: 4 new tables (user_daily_quests, user_weekly_missions, user_login_calendar, user_items)
- Worker: 8 new API endpoints (daily CRUD + weekly CRUD + calendar)
- Worker: quest progress helpers (reusable by future endpoints)
- Worker: wire pull.ts to increment dq-2/wq-2 progress
- Zod validation, rate limiting, integration tests
- Dev seed data for testing

### Out of Scope
- Campaign/tower/idle/PvP/upgrade endpoints (not built yet — quest triggers documented for future wiring)
- Mobile UI (separate workstream)
- Old daily-login endpoint deprecation (coexists for now)
- Admin tools for quest configuration

## Key Design Decisions

1. **Gold is an item, not a currency column**: The `users` table only has `free_currency` (Brains) and `premium_currency` (Soul Gems). Gold, XP tomes, pull tickets, and shard selectors are tracked in the new `user_items` table as `item_type` values.

2. **30-day calendar (not 28)**: The IMPL doc says 28 but `balance.json` and the existing engine constant `DAILY_REWARD_CYCLE` both use 30. Following balance.json as source of truth.

3. **Transaction type reuse**: The `transactions` CHECK constraint limits to `('pull', 'purchase', 'daily_login', 'refund')`. Rather than recreating the table, we reuse `'daily_login'` with `reference_id` prefixes: `quest:dq-1`, `weekly:wq-2`, `calendar:day-5`.

4. **Old daily-login coexists**: `POST /api/user/daily-login` stays functional. The new `POST /api/login-calendar/claim` is the enhanced replacement. Both coexist — old endpoint should check calendar state to prevent double-dipping.

5. **Fire-and-forget progress tracking**: Quest increments in pull.ts use `.catch(() => {})`. Quest failure never affects the primary action.

6. **Only pull triggers wired now**: Other quest triggers (campaign, tower, idle, upgrade, PvP) are documented but deferred until those endpoints exist.

## Implementation Steps

### Step 1: Engine Package — Quest Definitions & Helpers

**Files to create:**
- `zombie/packages/engine/src/daily-quests.ts`

**Files to modify:**
- `zombie/packages/engine/src/types.ts` — add `UserItem` interface
- `zombie/packages/engine/src/api-types.ts` — add quest/calendar API types
- `zombie/packages/engine/src/constants.ts` — add `LOGIN_CALENDAR_CYCLE = 30`
- `zombie/packages/engine/src/index.ts` — re-export daily-quests

**New engine file exports:**

```ts
// Item types for the user_items table
export type ItemType =
  | 'gold' | 'pull_ticket' | 'multi_pull_ticket'
  | 'small_xp_tome' | 'medium_xp_tome' | 'large_xp_tome'
  | 'epic_shard_selector' | 'legendary_shard_selector'

export interface QuestReward {
  brains?: number
  items?: { type: ItemType; quantity: number }[]
}

export interface DailyQuestDef {
  id: string       // 'dq-1' through 'dq-5'
  task: string
  target: number
  reward: QuestReward
}

export interface WeeklyMissionDef {
  id: string       // 'wq-1' through 'wq-7'
  task: string
  target: number
  reward: QuestReward
}

export const DAILY_QUESTS: DailyQuestDef[] = [
  { id: 'dq-1', task: 'Clear 3 campaign stages', target: 3, reward: { brains: 50, items: [{ type: 'gold', quantity: 500 }] } },
  { id: 'dq-2', task: 'Pull 1 time', target: 1, reward: { brains: 30, items: [{ type: 'gold', quantity: 300 }] } },
  { id: 'dq-3', task: 'Upgrade a character', target: 1, reward: { brains: 30, items: [{ type: 'small_xp_tome', quantity: 3 }] } },
  { id: 'dq-4', task: 'Clear 1 tower floor', target: 1, reward: { brains: 40, items: [{ type: 'gold', quantity: 400 }] } },
  { id: 'dq-5', task: 'Claim idle rewards', target: 1, reward: { brains: 20, items: [{ type: 'gold', quantity: 200 }] } },
]

export const DAILY_BONUS_REWARD: QuestReward = {
  brains: 100, items: [{ type: 'gold', quantity: 1000 }, { type: 'small_xp_tome', quantity: 5 }]
}

export const WEEKLY_MISSIONS: WeeklyMissionDef[] = [
  { id: 'wq-1', task: 'Clear 15 campaign stages', target: 15, reward: { brains: 30, items: [{ type: 'gold', quantity: 1000 }] } },
  { id: 'wq-2', task: 'Pull 5 times', target: 5, reward: { brains: 20, items: [{ type: 'gold', quantity: 500 }] } },
  { id: 'wq-3', task: 'Upgrade 3 characters', target: 3, reward: { brains: 20, items: [{ type: 'medium_xp_tome', quantity: 5 }] } },
  { id: 'wq-4', task: 'Clear 5 tower floors', target: 5, reward: { brains: 30, items: [{ type: 'gold', quantity: 1000 }] } },
  { id: 'wq-5', task: 'Claim idle rewards 5 times', target: 5, reward: { brains: 10, items: [{ type: 'gold', quantity: 500 }] } },
  { id: 'wq-6', task: 'Win 3 PvP battles', target: 3, reward: { brains: 20, items: [{ type: 'gold', quantity: 500 }] } },
  { id: 'wq-7', task: 'Complete all daily quests 5 times', target: 5, reward: { brains: 30, items: [{ type: 'gold', quantity: 1000 }] } },
]

export const WEEKLY_BONUS_REWARD: QuestReward = {
  brains: 100, items: [{ type: 'gold', quantity: 5000 }]
}

// 30-day login calendar rewards (from balance.json)
export const LOGIN_CALENDAR_REWARDS: QuestReward[] = [
  /* day 1  */ { brains: 50 },
  /* day 2  */ { items: [{ type: 'gold', quantity: 2000 }] },
  /* day 3  */ { items: [{ type: 'small_xp_tome', quantity: 10 }] },
  /* day 4  */ { brains: 80 },
  /* day 5  */ { items: [{ type: 'gold', quantity: 3000 }] },
  /* day 6  */ { items: [{ type: 'medium_xp_tome', quantity: 5 }] },
  /* day 7  */ { items: [{ type: 'pull_ticket', quantity: 1 }] },
  /* day 8  */ { brains: 80 },
  /* day 9  */ { items: [{ type: 'gold', quantity: 3000 }] },
  /* day 10 */ { brains: 100 },
  /* day 11 */ { items: [{ type: 'medium_xp_tome', quantity: 5 }] },
  /* day 12 */ { items: [{ type: 'gold', quantity: 5000 }] },
  /* day 13 */ { brains: 100 },
  /* day 14 */ { items: [{ type: 'pull_ticket', quantity: 2 }, { type: 'epic_shard_selector', quantity: 3 }] },
  /* day 15 */ { brains: 120 },
  /* day 16 */ { items: [{ type: 'gold', quantity: 5000 }] },
  /* day 17 */ { items: [{ type: 'large_xp_tome', quantity: 3 }] },
  /* day 18 */ { brains: 120 },
  /* day 19 */ { items: [{ type: 'gold', quantity: 8000 }] },
  /* day 20 */ { brains: 150 },
  /* day 21 */ { items: [{ type: 'pull_ticket', quantity: 3 }] },
  /* day 22 */ { brains: 150 },
  /* day 23 */ { items: [{ type: 'gold', quantity: 10000 }] },
  /* day 24 */ { items: [{ type: 'large_xp_tome', quantity: 5 }] },
  /* day 25 */ { brains: 200 },
  /* day 26 */ { items: [{ type: 'gold', quantity: 12000 }] },
  /* day 27 */ { brains: 200 },
  /* day 28 */ { brains: 300, items: [{ type: 'multi_pull_ticket', quantity: 1 }, { type: 'legendary_shard_selector', quantity: 3 }] },
  /* day 29 */ { brains: 50 },
  /* day 30 */ { items: [{ type: 'gold', quantity: 2000 }] },
]

// Pure helpers
export function todayUTC(now: Date): string  // Returns 'YYYY-MM-DD'
export function isQuestDateStale(questDate: string, now: Date): boolean
export function currentWeekMonday(now: Date): string  // Returns Monday's 'YYYY-MM-DD'
export function isWeeklyStale(weekStart: string, now: Date): boolean
export function allDailyQuestsClaimed(claimed: boolean[]): boolean
export function getCalendarReward(day: number): QuestReward
export function nextCalendarDay(currentDay: number, cycleLength?: number): number  // Wraps 30 -> 1
```

### Step 2: Database Migration

**Files to create:**
- `zombie/worker/src/db/migration-daily-quests.sql`

```sql
-- Daily Quests, Weekly Missions, Login Calendar, User Items
-- Apply with: wrangler d1 execute zombie-gacha-db --file=worker/src/db/migration-daily-quests.sql

-- Daily quest progress (lazy reset — stale quest_date triggers reset on read)
CREATE TABLE IF NOT EXISTS user_daily_quests (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  quest_date TEXT NOT NULL,  -- 'YYYY-MM-DD', detect stale data
  dq1_progress INTEGER NOT NULL DEFAULT 0,
  dq2_progress INTEGER NOT NULL DEFAULT 0,
  dq3_progress INTEGER NOT NULL DEFAULT 0,
  dq4_progress INTEGER NOT NULL DEFAULT 0,
  dq5_progress INTEGER NOT NULL DEFAULT 0,
  dq1_claimed INTEGER NOT NULL DEFAULT 0,
  dq2_claimed INTEGER NOT NULL DEFAULT 0,
  dq3_claimed INTEGER NOT NULL DEFAULT 0,
  dq4_claimed INTEGER NOT NULL DEFAULT 0,
  dq5_claimed INTEGER NOT NULL DEFAULT 0,
  bonus_claimed INTEGER NOT NULL DEFAULT 0
);

-- Weekly mission progress (lazy reset — stale week_start triggers reset on read)
CREATE TABLE IF NOT EXISTS user_weekly_missions (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  week_start TEXT NOT NULL,  -- Monday 'YYYY-MM-DD'
  wq1_progress INTEGER NOT NULL DEFAULT 0,
  wq2_progress INTEGER NOT NULL DEFAULT 0,
  wq3_progress INTEGER NOT NULL DEFAULT 0,
  wq4_progress INTEGER NOT NULL DEFAULT 0,
  wq5_progress INTEGER NOT NULL DEFAULT 0,
  wq6_progress INTEGER NOT NULL DEFAULT 0,
  wq7_progress INTEGER NOT NULL DEFAULT 0,
  wq1_claimed INTEGER NOT NULL DEFAULT 0,
  wq2_claimed INTEGER NOT NULL DEFAULT 0,
  wq3_claimed INTEGER NOT NULL DEFAULT 0,
  wq4_claimed INTEGER NOT NULL DEFAULT 0,
  wq5_claimed INTEGER NOT NULL DEFAULT 0,
  wq6_claimed INTEGER NOT NULL DEFAULT 0,
  wq7_claimed INTEGER NOT NULL DEFAULT 0,
  bonus_claimed INTEGER NOT NULL DEFAULT 0
);

-- Enhanced login calendar (30-day cycle, no streak reset on miss)
CREATE TABLE IF NOT EXISTS user_login_calendar (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  current_day INTEGER NOT NULL DEFAULT 1,  -- 1-30
  total_days_claimed INTEGER NOT NULL DEFAULT 0,
  last_claimed_date TEXT  -- 'YYYY-MM-DD'
);

-- Generic item inventory (gold, tickets, tomes, selectors)
CREATE TABLE IF NOT EXISTS user_items (
  user_id TEXT NOT NULL REFERENCES users(id),
  item_type TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  PRIMARY KEY (user_id, item_type)
);

CREATE INDEX IF NOT EXISTS idx_user_items_user ON user_items(user_id);
```

### Step 3: Reward Helper Library

**Files to create:**
- `zombie/worker/src/lib/rewards.ts`

Reusable function to build D1 batch statements for crediting rewards:

```ts
export function buildRewardStatements(
  db: D1Database,
  userId: string,
  reward: QuestReward,
  referenceId: string,
): D1PreparedStatement[]
```

Handles:
- `brains` → UPDATE users SET free_currency = free_currency + ?
- `items` → INSERT INTO user_items ... ON CONFLICT DO UPDATE SET quantity = quantity + ?
- Transaction audit log → INSERT INTO transactions with type `'daily_login'` and reference_id

### Step 4: Quest Progress Helper Library

**Files to create:**
- `zombie/worker/src/lib/quest-progress.ts`

```ts
export async function incrementDailyQuest(
  db: D1Database, userId: string, questId: string, amount: number, now: Date
): Promise<void>

export async function incrementWeeklyMission(
  db: D1Database, userId: string, missionId: string, amount: number, now: Date
): Promise<void>
```

Uses lazy initialization: if no row exists for this user, INSERT with today's date. If row exists but quest_date is stale, reset progress first. Then UPDATE with MIN cap at target.

Column mapping: `dq-1` → `dq1_progress`, `wq-2` → `wq2_progress` (static map, not user input).

### Step 5: Quest Routes

**Files to create:**
- `zombie/worker/src/routes/quests.ts`

**6 endpoints:**

| Method | Path | Description |
|--------|------|-------------|
| GET | `/daily` | Current daily quest progress + claim status |
| POST | `/daily/claim` | Claim individual quest reward |
| POST | `/daily/claim-bonus` | Claim all-5-complete bonus |
| GET | `/weekly` | Current weekly mission progress |
| POST | `/weekly/claim` | Claim individual mission reward |
| POST | `/weekly/claim-bonus` | Claim all-7-complete bonus |

**Key patterns:**

- **Lazy reset**: On every GET, check if quest_date/week_start is stale. If so, reset all progress and claim flags to 0 in a single UPDATE.
- **Claim validation**: Check `progress >= target` AND `claimed = 0`. Pre-check before batch.
- **Bonus claim**: Check all individual quests are claimed. When daily bonus is claimed, also increment wq-7 (fire-and-forget).
- **Atomic batch**: reward credit + mark claimed + transaction log (same pattern as shop/daily-login)

### Step 6: Login Calendar Routes

**Files to create:**
- `zombie/worker/src/routes/login-calendar.ts`

**2 endpoints:**

| Method | Path | Description |
|--------|------|-------------|
| GET | `/` | View full 30-day calendar state |
| POST | `/claim` | Claim today's calendar reward |

**Key patterns:**

- **Calendar state**: Returns `current_day`, `total_days_claimed`, `can_claim_today`, and all 30 rewards with status
- **No streak penalty**: Missing a day does NOT reset. Player just skips that day's reward.
- **Day 30 wraps to day 1**: `nextCalendarDay(30) === 1`
- **Coexists with old endpoint**: `POST /api/user/daily-login` stays functional. New endpoint uses separate table.

### Step 7: Wire Pull Route

**Files to modify:**
- `zombie/worker/src/routes/pull.ts`

After the successful pull batch (before return), add fire-and-forget quest progress:

```ts
const questNow = new Date()
incrementDailyQuest(db, userId, 'dq-2', count, questNow).catch(() => {})
incrementWeeklyMission(db, userId, 'wq-2', count, questNow).catch(() => {})
```

A 10-pull increments by 10 but is capped at target by MIN in SQL.

### Step 8: Zod Validation + Rate Limiting

**Files to modify:**
- `zombie/worker/src/lib/validation.ts` — add `ClaimDailyQuestSchema`, `ClaimWeeklyMissionSchema`
- `zombie/worker/src/middleware/rate-limit.ts` — add `questClaimRateLimit` (10/min), `loginCalendarRateLimit` (3/min)

### Step 9: Mount Routes

**Files to modify:**
- `zombie/worker/src/index.ts`

```ts
import { questRoutes } from './routes/quests'
import { loginCalendarRoutes } from './routes/login-calendar'
app.route('/api/quests', questRoutes)
app.route('/api/login-calendar', loginCalendarRoutes)
```

### Step 10: Test Helpers + Integration Tests

**Files to modify:**
- `zombie/worker/src/__tests__/helpers.ts` — import migration, add tables to reset

**Files to create:**
- `zombie/worker/src/__tests__/quests.test.ts`
- `zombie/worker/src/__tests__/login-calendar.test.ts`
- `zombie/packages/engine/src/__tests__/daily-quests.test.ts`

**Quest test cases:**
- Fresh state (all zeros), progress after pull, lazy reset behavior
- Claim validation (progress < target rejected, progress >= target accepted)
- Double-claim rejected, reward crediting verified
- Bonus claim requires all 5 claimed, daily bonus increments wq-7
- Pull integration: 10-pull caps dq-2 at target 1

**Calendar test cases:**
- New user starts at day 1, can_claim_today = true
- Claim advances day, can_claim_today = false after claim
- Day 30 wraps to day 1
- Missing days don't reset
- Multi-reward days (day 28) credit all items

### Step 11: Dev Seed Data (for local testing)

**Files to create:**
- `zombie/worker/src/db/seed-quests-dev.sql`

**IMPORTANT**: This seed data lets devs SEE quest progress and calendar state immediately. Seeds pre-populated quest progress so the UI shows partially completed quests.

```sql
-- Dev seed data: pre-populate quest state for the default dev user
-- Apply after migration-daily-quests.sql and after creating a test user
-- NOTE: The dev user's ID must match. Use the auto-login admin user ID.

-- To find the dev user ID, run:
-- SELECT id FROM users WHERE email = 'admin@admin.com';
-- Then replace 'DEV_USER_ID' below with the actual ID.

-- Alternatively, apply this AFTER logging in once — the quest endpoints
-- lazy-initialize rows on first access, so you can just:
-- 1. Run migration-daily-quests.sql
-- 2. Log in and hit GET /api/quests/daily — rows auto-created
-- 3. Do a pull — dq-2 progress auto-increments
-- 4. Hit GET /api/quests/daily again — see progress!

-- For a richer test experience, manually seed progress:
-- (Replace DEV_USER_ID with actual user ID after first login)

-- INSERT INTO user_daily_quests (user_id, quest_date, dq1_progress, dq2_progress, dq3_progress, dq4_progress, dq5_progress)
-- VALUES ('DEV_USER_ID', date('now'), 2, 1, 0, 1, 0);
-- This shows: dq-1 at 2/3, dq-2 complete (1/1), dq-3 at 0/1, dq-4 complete (1/1), dq-5 at 0/1

-- INSERT INTO user_weekly_missions (user_id, week_start, wq1_progress, wq2_progress)
-- VALUES ('DEV_USER_ID', date('now', 'weekday 1', '-7 days'), 8, 3);
-- This shows: wq-1 at 8/15, wq-2 at 3/5

-- INSERT INTO user_login_calendar (user_id, current_day, total_days_claimed, last_claimed_date)
-- VALUES ('DEV_USER_ID', 5, 4, date('now', '-1 day'));
-- This shows: on day 5 of the calendar, 4 days claimed, can claim today

-- Seed some items so the user has stuff in their item inventory
-- INSERT INTO user_items (user_id, item_type, quantity) VALUES
--   ('DEV_USER_ID', 'gold', 15000),
--   ('DEV_USER_ID', 'pull_ticket', 3),
--   ('DEV_USER_ID', 'small_xp_tome', 12),
--   ('DEV_USER_ID', 'medium_xp_tome', 4);
```

**Easiest dev testing flow:**
1. Apply `migration-daily-quests.sql`
2. Log in as admin (auto-login in dev mode)
3. Hit `GET /api/quests/daily` — rows auto-created, all progress at 0
4. Do a pull via `POST /api/pull` — triggers quest progress
5. Hit `GET /api/quests/daily` again — dq-2 shows 1/1 (complete!)
6. Hit `POST /api/quests/daily/claim` with `{ "quest_id": "dq-2" }` — get 30 Brains + 300 Gold
7. Hit `GET /api/login-calendar` — see day 1 available
8. Hit `POST /api/login-calendar/claim` — get 50 Brains, advance to day 2

### Step 12: Update Documentation

**Files to modify:**
- `zombie/worker/CLAUDE.md` — add quest + calendar routes
- `zombie/packages/engine/CLAUDE.md` — add daily-quests.ts to file map

## Database Changes

| Table | Purpose | PK |
|-------|---------|-----|
| `user_daily_quests` | Daily quest progress + claims | `user_id` |
| `user_weekly_missions` | Weekly mission progress + claims | `user_id` |
| `user_login_calendar` | 30-day calendar tracking | `user_id` |
| `user_items` | Generic item inventory | `(user_id, item_type)` |

No changes to existing tables. Old `daily_rewards` table stays.

## API Changes

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| GET | `/api/quests/daily` | Yes | Daily quest progress |
| POST | `/api/quests/daily/claim` | Yes | Claim quest reward |
| POST | `/api/quests/daily/claim-bonus` | Yes | Claim all-5 bonus |
| GET | `/api/quests/weekly` | Yes | Weekly mission progress |
| POST | `/api/quests/weekly/claim` | Yes | Claim mission reward |
| POST | `/api/quests/weekly/claim-bonus` | Yes | Claim all-7 bonus |
| GET | `/api/login-calendar` | Yes | Calendar state |
| POST | `/api/login-calendar/claim` | Yes | Claim today's reward |

Modified: `POST /api/pull` — adds fire-and-forget quest progress side effects.

## Engine Package Changes

- New file: `packages/engine/src/daily-quests.ts` (quest defs, calendar rewards, pure helpers)
- `types.ts`: Add `UserItem` interface
- `api-types.ts`: Add all quest/calendar request/response types
- `constants.ts`: Add `LOGIN_CALENDAR_CYCLE = 30`

## Security Considerations

- Zod validation on all claim endpoints
- All queries use `.bind()` parameterization
- Atomic batches for all reward grants
- Quest progress only incremented server-side (no client-facing progress setter)
- Fire-and-forget safety: quest failure never affects primary actions
- Column names from static map, not user input
- Rate limiting: 10/min for claims, 3/min for calendar

## Future Endpoint Wiring

When these endpoints are built, add quest progress helpers:

| Future Endpoint | Quest Triggers |
|----------------|----------------|
| `POST /api/campaign/complete` | dq-1, wq-1 |
| `POST /api/tower/complete` | dq-4, wq-4 |
| `POST /api/idle/claim` | dq-5, wq-5 |
| `POST /api/character/level-up` | dq-3, wq-3 |
| PvP win handler | wq-6 |

## Risks & Open Questions

1. **Gold representation**: Gold as `user_items` item type means it's not visible in `GET /api/user/me`. Consider adding `GET /api/user/items` endpoint.
2. **Transaction type reuse**: Using `'daily_login'` with `reference_id` prefix — acceptable for v1, audit via reference_id.
3. **Old daily-login coexistence**: Both endpoints grant daily rewards. New endpoint should check old endpoint's `last_login_date` to prevent double-dipping.
4. **Weekly unlock gating**: IMPL doc says unlock at stage 1-10 clear. Skipped for now — all players get weekly missions. Add gating when campaign exists.

## File Manifest

| # | File | Action |
|---|------|--------|
| 1 | `zombie/packages/engine/src/daily-quests.ts` | CREATE |
| 2 | `zombie/packages/engine/src/types.ts` | MODIFY |
| 3 | `zombie/packages/engine/src/api-types.ts` | MODIFY |
| 4 | `zombie/packages/engine/src/constants.ts` | MODIFY |
| 5 | `zombie/packages/engine/src/index.ts` | MODIFY |
| 6 | `zombie/packages/engine/src/__tests__/daily-quests.test.ts` | CREATE |
| 7 | `zombie/worker/src/db/migration-daily-quests.sql` | CREATE |
| 8 | `zombie/worker/src/lib/rewards.ts` | CREATE |
| 9 | `zombie/worker/src/lib/quest-progress.ts` | CREATE |
| 10 | `zombie/worker/src/routes/quests.ts` | CREATE |
| 11 | `zombie/worker/src/routes/login-calendar.ts` | CREATE |
| 12 | `zombie/worker/src/lib/validation.ts` | MODIFY |
| 13 | `zombie/worker/src/middleware/rate-limit.ts` | MODIFY |
| 14 | `zombie/worker/src/index.ts` | MODIFY |
| 15 | `zombie/worker/src/routes/pull.ts` | MODIFY |
| 16 | `zombie/worker/src/__tests__/helpers.ts` | MODIFY |
| 17 | `zombie/worker/src/__tests__/quests.test.ts` | CREATE |
| 18 | `zombie/worker/src/__tests__/login-calendar.test.ts` | CREATE |
| 19 | `zombie/worker/src/db/seed-quests-dev.sql` | CREATE |
| 20 | `zombie/worker/CLAUDE.md` | MODIFY |
| 21 | `zombie/packages/engine/CLAUDE.md` | MODIFY |
