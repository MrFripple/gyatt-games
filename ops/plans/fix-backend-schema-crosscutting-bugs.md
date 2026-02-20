# Fix Plan: Backend, Schema, and Cross-Cutting Bug Consolidation

## Status: completed

## Source Bug Tickets
- `ops/bugs/medium-no-idempotency-key-on-pulls.md`
- `ops/bugs/medium-daily-cycle-length-mismatch.md`
- `ops/bugs/high-banners-json-field-names-mismatch-type.md`
- `ops/bugs/high-characters-json-fields-not-in-type-or-db.md`
- `ops/bugs/low-user-stats-collection-not-scoped-by-theme.md`
- `ops/bugs/low-engine-constants-unused-by-worker.md`
- `ops/bugs/low-pull-rates-mismatch-engine-defaults-vs-theme.md`
- `ops/bugs/low-wrangler-database-id-placeholder.md`
- `ops/bugs/unused-engine-exports.md`
- `ops/bugs/shop-todo-comments-untracked.md`
- `ops/bugs/medium-duplicate-format-countdown.md`

## Overall Severity: High (due to banner cost field mismatch)

---

## Triage Summary: Bug-by-Bug Verdicts

### REAL BUGS (require code changes)

| # | Ticket | Verdict | Severity | Fix Size |
|---|--------|---------|----------|----------|
| 1 | `high-banners-json-field-names-mismatch-type.md` | **REAL BUG but mitigated by seed script** | Downgraded to Medium | Small |
| 2 | `medium-daily-cycle-length-mismatch.md` | **REAL BUG** | Medium | Trivial (1 line) |
| 3 | `medium-no-idempotency-key-on-pulls.md` | **REAL BUG but only in web client** | Medium | Small |
| 4 | `low-user-stats-collection-not-scoped-by-theme.md` | **REAL BUG** | Low | Small |
| 5 | `medium-duplicate-format-countdown.md` | **REAL BUG** (mobile-only) | Low | Small |

### FALSE POSITIVES / NOT BUGS / DESIGN DECISIONS

| # | Ticket | Verdict | Rationale |
|---|--------|---------|-----------|
| 6 | `high-characters-json-fields-not-in-type-or-db.md` | **FALSE POSITIVE** | The seed script already handles this correctly |
| 7 | `low-engine-constants-unused-by-worker.md` | **NOT A BUG** | Design decision -- engine is a shared package |
| 8 | `unused-engine-exports.md` | **NOT A BUG** | Same as above -- these are shared APIs |
| 9 | `low-pull-rates-mismatch-engine-defaults-vs-theme.md` | **NOT A BUG** | By design -- engine has defaults, themes override |
| 10 | `low-wrangler-database-id-placeholder.md` | **NOT A BUG** | Infra setup task, not a code defect |
| 11 | `shop-todo-comments-untracked.md` | **NOT A BUG** | Process observation -- plans already exist |

---

## Detailed Root Cause Analysis

### Bug 1: Banner JSON field names vs TypeScript type (REAL BUG, downgraded)

**Ticket claims:** `cost_single`/`cost_multi` in JSON never reach the DB because the type uses `cost_per_pull`/`cost_per_multi`.

**Actual investigation:** The ticket is partially correct about the *naming mismatch* between JSON and TypeScript type, but the severity is overstated. Here is why:

The seed script (`zombie/tools/seed.ts` lines 224-233) explicitly reads `b.cost_single` and `b.cost_multi` from the banner JSON and maps them into the SQL INSERT as `cost_per_pull` and `cost_per_multi`:

```sql
INSERT OR REPLACE INTO banners (..., cost_per_pull, cost_per_multi, ...)
  VALUES (..., ${b.cost_single}, ${b.cost_multi}, ...)
```

So at runtime, the DB columns `cost_per_pull` and `cost_per_multi` DO contain the correct values (160 and 1440). The TypeScript `Banner` type and DB schema are aligned with each other (both use `cost_per_pull`/`cost_per_multi`). The pull route (`worker/src/routes/pull.ts:183`) reads `banner.cost_per_pull` and `banner.cost_per_multi` from D1 rows, and these columns exist and are populated.

**What IS broken:** The `is_permanent` field from JSON is not in the `Banner` type or DB schema. The seed script does not seed it either. This is a minor data gap -- `is_permanent` can be inferred from `ends_at IS NULL`, so it is not functionally broken.

**Real fix needed:** Add `is_permanent` to the Banner type and DB schema for data completeness. The cost field names are a documentation/consistency issue between JSON content and the TypeScript type, but they are NOT causing runtime failures because the seed script bridges them.

### Bug 2: Daily cycle length mismatch (REAL BUG)

**Ticket claims:** `balance.json` says 28-day cycle, `constants.ts` says 30, `daily-rewards.json` has 30 entries.

**Actual investigation:** Confirmed. `balance.json` line 292 has `"cycle": 28` while the actual reward entries in `daily-rewards.json` have 30 items (days 1-30). The engine constant `DAILY_REWARD_CYCLE` in `constants.ts:63` is 30. The `daily-login.ts:51` function `getRewardDay()` uses `DAILY_REWARD_CYCLE` (30) as its default.

The worker's daily-login route (`user.ts:96`) calls `getRewardDay(newStreak)` which uses the engine constant (30). So the runtime behavior is correct -- the 28 in `balance.json` is an inert data inconsistency that no code currently reads. However, it is a latent bug: if any future code reads `balance.json` for cycle length, it would get the wrong value.

**Fix:** Change `balance.json` line 292 from `"cycle": 28` to `"cycle": 30`. Also update the `login_calendar.rewards` array to include days 29 and 30 (currently the balance.json calendar only goes to day 28, diverging from daily-rewards.json which has 30 entries).

### Bug 3: No idempotency key in web client pulls (REAL BUG)

**Ticket claims:** Web client at `apps/web/src/api.ts:118-122` never sends an idempotency key.

**Actual investigation:** Confirmed. The web client's pull function (`apps/web/src/api.ts:135-138`) sends:
```ts
body: JSON.stringify({ banner_id: bannerId, count })
```
No `idempotency_key` field. Compare to the mobile client (`apps/mobile/src/api/usePull.ts:63`) which correctly generates `crypto.randomUUID()`. The server-side idempotency system works (it is implemented in `worker/src/routes/pull.ts:159-168`), but the web client does not participate in it.

**Note:** The ticket was escalated because it references `apps/web/` which is outside the bug fixer's workspace boundaries. This is correctly escalated.

### Bug 4: User stats not scoped by theme (REAL BUG)

**Ticket claims:** Collection completion counts all characters across all themes.

**Actual investigation:** Confirmed. `worker/src/routes/user.ts:194-197`:
```sql
SELECT rarity, COUNT(*) as count FROM characters GROUP BY rarity
```
This query has no `WHERE theme_id = ?` filter. If multiple themes exist in the DB, the total character count includes all themes, making the completion percentage misleadingly low.

Currently only one theme (`zombie-waifus`) exists, so this is not yet visible. But it is a latent bug that will manifest when a second theme is added.

### Bug 5: Duplicate formatCountdown (REAL BUG, mobile-only)

**Ticket claims:** Three `formatCountdown` implementations with different output formats.

**Actual investigation:** Confirmed. Three implementations exist:
1. `apps/mobile/src/utils/format.ts:78-93` -- canonical version, outputs "1d 0h 00m" / "1h 01m 01s" / "0m 59s"
2. `apps/mobile/src/screens/shop/EventsScreen.tsx:33-42` -- local, outputs "3d 0h" / "1h 5m" (no seconds, no zero-padding)
3. `apps/mobile/src/components/shop/DailyDeal.tsx:28-34` -- local, outputs "HH:MM:SS" clock format

This is a mobile-only issue. The fix is straightforward: delete the two local implementations and import from `utils/format.ts`. If different display styles are needed, add a format option to the canonical version.

### Bug 6: Characters JSON fields not in type or DB (FALSE POSITIVE)

**Ticket claims:** Rich character fields (skills, backstory, voice_lines, etc.) are silently dropped and never reach the client.

**Actual investigation:** The seed script (`tools/seed.ts:203-219`) DOES handle these fields. It packs them ALL into the `stats_json` column:
```ts
const statsJson = JSON.stringify({
  stats: c.stats,
  skills: c.skills,
  backstory: c.backstory,
  personality: c.personality,
  voice_lines: c.voice_lines,
  gift_preferences: c.gift_preferences,
  affinity_rewards: c.affinity_rewards,
})
```
And it transforms `art_file` to a full URL:
```ts
const artUrl = `${assetBaseUrl}/${c.art_file}`
```

So ALL character data IS in the database (serialized in `stats_json`) and `art_url` IS a full URL. The data is not "silently dropped" -- it is available via `safeParseJson(character.stats_json)`. The Character TypeScript type correctly has `stats_json: string | null`.

**This is a false positive.** The design intentionally uses a flexible JSON blob (`stats_json`) rather than dedicated columns for theme-specific content. This is the correct approach -- different themes may have different content structures, and a JSON blob avoids schema migrations per theme.

The only valid sub-point is that parsing `stats_json` on the client requires knowing the structure. This is a documentation issue, not a bug.

### Bugs 7 & 8: Unused engine exports/constants (NOT BUGS)

**Ticket claims:** Engine exports like `canAfford`, `calculatePullCost`, `RARITY_TIER`, `DEFAULT_ELEMENT_ADVANTAGE` are unused by the worker.

**Actual investigation:** The engine package (`packages/engine/`) is explicitly designed as a shared library used by BOTH the worker AND the mobile app. The worker does not need every export, but the mobile app does (or will). The engine's `CLAUDE.md` states: "This package is the single source of truth for the zombie-gacha platform. Both the Cloudflare Worker (backend) and React Native app (frontend) import from here."

The Bug Fixer correctly identified these as "not a bug" in the escalation notes. **Close as won't-fix.** Optionally add JSDoc annotations.

### Bug 9: Pull rates mismatch (NOT A BUG)

**Ticket claims:** Engine default rates differ from theme.json rates.

**Actual investigation:** This is by design. The engine provides sensible defaults (`DEFAULT_PULL_RATES`). Themes override them via `theme.json`. At runtime, the worker loads per-banner rates from the DB (`rates_json` column) and falls back to engine defaults if absent (`pull.ts:236`):
```ts
const bannerRates = safeParseJson(banner.rates_json ?? '', DEFAULT_PULL_RATES)
```

The seed script writes the theme rates into `rates_json`, so banners use theme-specific rates. The engine defaults are only used as fallbacks. This is correct architecture. **Not a bug.**

### Bug 10: Wrangler database_id placeholder (NOT A BUG)

**Ticket claims:** `database_id = "TODO_REPLACE_AFTER_CREATION"` blocks deployment.

**Actual investigation:** This is an infrastructure setup step, not a code defect. The `wrangler.toml` comment says "Create with: wrangler d1 create zombie-gacha-db" and the database ID must be filled in after creation. Per the CLAUDE.md memory rules, agents must NEVER store infrastructure IDs in git. The placeholder is intentional. **Not a bug -- close as "by design".**

### Bug 11: Shop TODO comments untracked (NOT A BUG)

**Ticket claims:** TODO comments in `shop.ts` not tracked in planning system.

**Actual investigation:** A plan already exists: `ops/plans/fix-shop-purchase-revenuecat-integration.md`. The TODOs in `shop.ts` are well-documented stubs (lines 75 and 86-91) with clear context about Phase 4 / Person 5 ownership. **Not a bug -- close as "already tracked".**

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `themes/zombie-waifus/balance.json` | user-daily-login | Data fix: cycle 28 -> 30 | Low -- inert data, no code reads this currently |
| `packages/engine/src/types.ts` | banner-list, banner-detail, pull-execute, seed-database | Add `is_permanent` to Banner | Low -- additive field only |
| `worker/src/db/schema.sql` | banner-list, banner-detail, seed-database | Add `is_permanent` column | Low -- additive DDL, no migration needed for new DBs |
| `apps/web/src/api.ts` | pull-execute | Add idempotency_key to pull request | Low -- isolated web client change |
| `worker/src/routes/user.ts` | user-stats | Add theme_id filter to stats query | Low -- single query change, backward compatible |
| `apps/mobile/src/screens/shop/EventsScreen.tsx` | event-list | Delete local formatCountdown, import from utils | Low -- display-only change |
| `apps/mobile/src/components/shop/DailyDeal.tsx` | shop-list | Delete local formatCountdown, import from utils | Low -- display-only change |
| `tools/seed.ts` | seed-database | Add is_permanent to banner INSERT | Low -- seed script enhancement |

## Solution Design

The fix is a set of **5 independent, low-risk changes** that can be applied in any order. None depend on each other. Each targets a different file/area with minimal cross-cutting impact.

**Why this approach:** Each fix is isolated and independently verifiable. No big-bang refactoring needed. The "high severity" banner ticket turned out to be largely a false alarm (seed script already bridges the naming gap), so the actual work is much smaller than the tickets suggested.

### Alternatives Considered
- **Alternative: Rename DB columns from `cost_per_pull` to `cost_single`** -- Rejected. This would require a migration, update every worker route that reads banner costs, and change the TypeScript type. The current mapping via the seed script works fine. The naming difference between theme JSON and DB/type is acceptable -- the seed script is the correct place to bridge content format to schema format.
- **Alternative: Add dedicated DB columns for skills, backstory, etc.** -- Rejected. The `stats_json` blob approach is the correct design for theme-specific content that varies per game. Adding 7 new columns would create rigid schema dependencies.
- **Alternative: Remove unused engine exports** -- Rejected. They serve the mobile app. Removing them would break the shared package contract.

---

## Implementation Steps

### Step 1: Fix daily cycle length in balance.json

**File:** `zombie/themes/zombie-waifus/balance.json`
**Change:** Line 292, change `"cycle": 28` to `"cycle": 30`
**Why:** Aligns the balance config with the actual reward data (30 entries in daily-rewards.json) and the engine constant (DAILY_REWARD_CYCLE = 30). Prevents future code from reading the wrong cycle length.
**Test:** Verify balance.json `login_calendar.cycle` equals 30. Verify daily-rewards.json has exactly 30 entries. Verify `constants.ts` `DAILY_REWARD_CYCLE` equals 30. All three sources now agree.

```json
// Before (line 292):
"cycle": 28,

// After:
"cycle": 30,
```

Also add days 29 and 30 to the `login_calendar.rewards` array in balance.json. Currently that array has 28 entries (days 1-28) while daily-rewards.json has 30. Note: the balance.json rewards use a DIFFERENT format (object-style rewards like `{ "brains": 200 }`) vs daily-rewards.json (database-ready format like `{ "reward_type": "free_currency", "reward_amount": 120 }`). The daily-rewards.json is the DB seed source; balance.json is the game design document. Add the missing days to balance.json to keep the design doc complete:

```json
// After day 28 entry, add:
{ "day": 29, "reward": { "brains": 120 } },
{ "day": 30, "reward": { "brains": 1440, "note": "Full multi-pull worth of Brains as cycle capstone" } }
```

### Step 2: Add is_permanent to Banner type and schema

**File:** `zombie/packages/engine/src/types.ts`
**Change:** Add `is_permanent: number` to the `Banner` interface after `is_active`.

```typescript
// Before (line 109):
  is_active: number

// After:
  is_active: number
  /** Whether this banner is permanent (never ends). Derived from ends_at === null but stored for query convenience. */
  is_permanent: number
```

**File:** `zombie/worker/src/db/schema.sql`
**Change:** Add `is_permanent INTEGER DEFAULT 0` to the banners table after `is_active`.

```sql
-- Before (line 58):
  is_active INTEGER DEFAULT 1,

-- After:
  is_active INTEGER DEFAULT 1,
  is_permanent INTEGER DEFAULT 0,
```

**File:** `zombie/tools/seed.ts`
**Change:** Add `is_permanent` to the banner INSERT statement (line 231-233).

```typescript
// Before:
lines.push(
  `INSERT OR REPLACE INTO banners (id, theme_id, name, type, description, featured_character_ids, starts_at, ends_at, cost_type, cost_per_pull, cost_per_multi, is_active, rates_json, max_multi_pulls, created_at)` +
  ` VALUES ('${esc(b.id)}', '${esc(themeName)}', '${esc(b.name)}', '${esc(b.type)}', '${esc(b.description)}', '${esc(featuredIds)}', '${esc(startsAt)}', ${endsAt ? `'${esc(endsAt)}'` : 'NULL'}, '${esc(b.cost_type)}', ${b.cost_single}, ${b.cost_multi}, 1, '${esc(ratesJson)}', ${b.max_multi_pulls ?? 'NULL'}, '${launchDate}');`
)

// After:
lines.push(
  `INSERT OR REPLACE INTO banners (id, theme_id, name, type, description, featured_character_ids, starts_at, ends_at, cost_type, cost_per_pull, cost_per_multi, is_active, is_permanent, rates_json, max_multi_pulls, created_at)` +
  ` VALUES ('${esc(b.id)}', '${esc(themeName)}', '${esc(b.name)}', '${esc(b.type)}', '${esc(b.description)}', '${esc(featuredIds)}', '${esc(startsAt)}', ${endsAt ? `'${esc(endsAt)}'` : 'NULL'}, '${esc(b.cost_type)}', ${b.cost_single}, ${b.cost_multi}, 1, ${b.is_permanent ? 1 : 0}, '${esc(ratesJson)}', ${b.max_multi_pulls ?? 'NULL'}, '${launchDate}');`
)
```

**Why:** The `is_permanent` flag from banner JSON was being silently dropped. While it CAN be inferred from `ends_at IS NULL`, having it as a first-class field simplifies queries (e.g., "show all permanent banners") and aligns the data model with the content source.
**Test:** Run `pnpm typecheck` to verify the type change compiles. Run seed script to verify SQL generation includes `is_permanent`.

### Step 3: Add idempotency key to web client pull requests

**File:** `zombie/apps/web/src/api.ts`
**Change:** Update the `pull.execute` function to include `idempotency_key`.

```typescript
// Before (lines 134-138):
export const pull = {
  execute: (bannerId: string, count: 1 | 10) =>
    request<{ results: any[]; currency_balance: { free: number; premium: number } }>(
      '/pull', { method: 'POST', body: JSON.stringify({ banner_id: bannerId, count }) }
    ),

// After:
export const pull = {
  execute: (bannerId: string, count: 1 | 10) =>
    request<{ results: any[]; currency_balance: { free: number; premium: number } }>(
      '/pull', { method: 'POST', body: JSON.stringify({ banner_id: bannerId, count, idempotency_key: crypto.randomUUID() }) }
    ),
```

**Why:** The mobile client already sends idempotency keys (see `apps/mobile/src/api/usePull.ts:63`). The web client must do the same to prevent double-charge on network retry or double-click. The server-side deduplication system is already built and operational (`pull.ts:159-168`).
**Test:** In the browser console, inspect network requests when pulling to verify `idempotency_key` appears in the request body. Verify the response includes the echoed `idempotency_key`.

### Step 4: Scope user stats collection by theme

**File:** `zombie/worker/src/routes/user.ts`
**Change:** Add `theme_id` parameter to the total characters query. Since the current system only has one theme, we scope by looking at what themes the user's collected characters belong to. The simplest approach: scope to the active theme. However, since there is no "current theme" concept in the API yet, the most backward-compatible fix is to scope both queries to the same set of themes.

Option A (minimal, backward-compatible): Scope the total count to only themes the user has characters from. This way, if a user only has theme-1 characters, they see completion relative to theme-1 only.

```typescript
// Before (lines 193-197):
      // 3. Total characters by rarity
      query<{ rarity: Rarity; count: number }>(
        db,
        'SELECT rarity, COUNT(*) as count FROM characters GROUP BY rarity',
      ),

// After:
      // 3. Total characters by rarity (scoped to themes user has characters from)
      query<{ rarity: Rarity; count: number }>(
        db,
        `SELECT rarity, COUNT(*) as count FROM characters
         WHERE theme_id IN (SELECT DISTINCT c.theme_id FROM inventory i JOIN characters c ON i.character_id = c.id WHERE i.user_id = ?)
         GROUP BY rarity`,
        [userId],
      ),
```

**Edge case:** If the user has zero characters (brand new account), the subquery returns empty set, giving 0 total. This is fine because `totalChars = 0` leads to `completion_pct = 0` which is correct (line 247: `totalChars > 0 ? totalOwned / totalChars : 0`).

**Alternative (if a default theme concept exists):** Accept `theme_id` query parameter and filter both queries. But this changes the API contract, so option A is preferred as a non-breaking fix.

**Why:** When multiple themes are added, the unscoped query would show misleadingly low completion percentages.
**Test:** With only one theme seeded, verify stats response unchanged. Verify that if a second theme were added, completion only counts the relevant theme.

### Step 5: Consolidate mobile formatCountdown implementations

**File:** `zombie/apps/mobile/src/screens/shop/EventsScreen.tsx`
**Change:** Delete the local `formatCountdown` function (lines 33-42) and import from utils. Note that the local version takes milliseconds while the canonical version takes seconds. The caller also passes milliseconds. Two options: (a) convert at the call site, or (b) add an overload to the canonical version. Option (a) is simpler.

```typescript
// Before (lines 33-42):
function formatCountdown(ms: number): string {
  if (ms <= 0) return 'Ended'
  const hours = Math.floor(ms / 3_600_000)
  const minutes = Math.floor((ms % 3_600_000) / 60_000)
  if (hours >= 24) {
    const days = Math.floor(hours / 24)
    return `${days}d ${hours % 24}h`
  }
  return `${hours}h ${minutes}m`
}

// After: DELETE the function entirely. Add import at top:
import { formatCountdown } from '../../utils/format'

// And update the usage (line 80) from milliseconds to seconds:
// Before:
{formatCountdown(eventEnd - now)}

// After:
{formatCountdown(Math.floor((eventEnd - now) / 1000))}
```

**File:** `zombie/apps/mobile/src/components/shop/DailyDeal.tsx`
**Change:** Delete the local `formatCountdown` function (lines 28-34) and import from utils.

```typescript
// Before (lines 27-34):
/** Format remaining time as "HH:MM:SS" */
function formatCountdown(ms: number): string {
  if (ms <= 0) return '00:00:00'
  const hours = Math.floor(ms / 3_600_000)
  const minutes = Math.floor((ms % 3_600_000) / 60_000)
  const seconds = Math.floor((ms % 60_000) / 1_000)
  return [hours, minutes, seconds].map((n) => String(n).padStart(2, '0')).join(':')
}

// After: DELETE the function entirely. Add import at top:
import { formatCountdown } from '../../utils/format'

// And update the usage (line 93) from milliseconds to seconds:
// Before:
<Text style={styles.countdown}>{formatCountdown(remaining)}</Text>

// After:
<Text style={styles.countdown}>{formatCountdown(Math.floor(remaining / 1000))}</Text>
```

**Note on format difference:** The DailyDeal previously used HH:MM:SS clock format while the canonical version uses "1h 01m 01s". This is a visual consistency improvement. If the HH:MM:SS format is specifically desired for daily deals, add a `style` option to the canonical function:

```typescript
// Optional enhancement to apps/mobile/src/utils/format.ts:
export function formatCountdown(totalSeconds: number, style: 'default' | 'clock' = 'default'): string {
  if (totalSeconds <= 0) return style === 'clock' ? '00:00:00' : 'Expired'

  const hours = Math.floor(totalSeconds / 3600)
  const minutes = Math.floor((totalSeconds % 3600) / 60)
  const seconds = Math.floor(totalSeconds % 60)

  if (style === 'clock') {
    return [hours, minutes, seconds].map((n) => String(n).padStart(2, '0')).join(':')
  }

  // default style
  const days = Math.floor(totalSeconds / 86400)
  const dHours = Math.floor((totalSeconds % 86400) / 3600)
  if (days > 0) {
    return `${days}d ${dHours}h ${String(minutes).padStart(2, '0')}m`
  }
  if (hours > 0) {
    return `${hours}h ${String(minutes).padStart(2, '0')}m ${String(seconds).padStart(2, '0')}s`
  }
  return `${minutes}m ${String(seconds).padStart(2, '0')}s`
}
```

**Why:** Three divergent implementations create visual inconsistency and maintenance burden. The canonical version should be the single source of truth.
**Test:** Verify both screens render countdown timers with consistent formatting.

---

## Tickets to Close as Won't-Fix

The following tickets should be moved to `ops/bugs/resolved/` with a closing note:

### `low-engine-constants-unused-by-worker.md` and `unused-engine-exports.md`
**Close reason:** Not a bug. The engine package is a shared library consumed by both worker and mobile. Exports used only by mobile or only by tests are intentional public API surface. The Bug Fixer's escalation notes already correctly identify this. Optional: add JSDoc `@consumer mobile` annotations for documentation clarity.

### `low-pull-rates-mismatch-engine-defaults-vs-theme.md`
**Close reason:** By design. Engine defaults are fallbacks; themes override them via `rates_json` in the DB (populated by seed script). The worker's pull route (`pull.ts:236`) already uses `safeParseJson(banner.rates_json, DEFAULT_PULL_RATES)` which correctly prioritizes per-banner rates. The `useRates()` hook existing but being unused by any mobile screen is a feature gap (no "Rates" screen built yet), not a bug.

### `low-wrangler-database-id-placeholder.md`
**Close reason:** Infrastructure setup task, not a code defect. The placeholder is intentional per the project's rule against committing infrastructure IDs to git. The user must create the D1 database and fill in the ID.

### `shop-todo-comments-untracked.md`
**Close reason:** The Phase 4 shop work is already tracked in `ops/plans/fix-shop-purchase-revenuecat-integration.md`. The TODO comments in `shop.ts` are well-documented stubs with clear ownership notes (Person 5).

### `high-characters-json-fields-not-in-type-or-db.md`
**Close reason:** False positive. The seed script (`tools/seed.ts:203-219`) correctly packs ALL rich character fields (skills, backstory, personality, voice_lines, gift_preferences, affinity_rewards) into the `stats_json` column as serialized JSON. The `art_file` to `art_url` transformation is also handled by the seed script (line 214: `const artUrl = ${assetBaseUrl}/${c.art_file}`). The data IS in the database and available to the API. The `stats_json` blob approach is the correct architecture for theme-specific content that varies per game.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes after Step 2 (Banner type change)
- [ ] `pnpm test` passes (engine tests)
- [ ] Seed script generates SQL with `is_permanent` column
- [ ] balance.json `login_calendar.cycle` equals 30 and has 30 reward entries
- [ ] Web client pull requests include `idempotency_key` in request body
- [ ] User stats endpoint returns correct completion percentage (same as before with single theme)
- [ ] Mobile countdown timers render consistently after Step 5

## Rollback Plan

Each step is independent. If any step causes issues:
- Step 1: Revert balance.json to `"cycle": 28` (no runtime impact since no code reads it)
- Step 2: Remove `is_permanent` from type/schema/seed (additive-only, so removing it is clean)
- Step 3: Remove `idempotency_key` from web client (server handles missing key gracefully)
- Step 4: Revert the stats query to unscoped (only matters with multiple themes)
- Step 5: Revert to local formatCountdown functions in each mobile file

## Follow-up Items

- **Tech debt:** Consider adding a `ThemeConfig` Zod schema that validates theme.json against the TypeScript `ThemeConfig` type, similar to how the seed script validates characters.json. This would catch future type/JSON drift at build time.
- **API design:** When multi-theme support is added, the user stats endpoint should accept an optional `theme_id` query parameter. The Step 4 fix handles the common case but a proper design decision is needed for the multi-theme UX.
- **Mobile rates screen:** The `useRates()` hook exists but no screen consumes it. This is a feature gap, not a bug. Track as a separate feature ticket.
- **JSDoc documentation:** Optionally add `@consumer mobile` / `@consumer worker` annotations to engine exports for clarity.

## Workspace Boundaries

| Step | Files Modified | Owner |
|------|---------------|-------|
| Step 1 | `themes/zombie-waifus/balance.json` | Person 4 (themes) |
| Step 2 | `packages/engine/src/types.ts`, `worker/src/db/schema.sql`, `tools/seed.ts` | Us (backend) + Person 4 (tools) |
| Step 3 | `apps/web/src/api.ts` | Web developer |
| Step 4 | `worker/src/routes/user.ts` | Us (backend) |
| Step 5 | `apps/mobile/src/**` | Person 3 (mobile) / Agent 6 (Shop) |

Steps 2 and 4 are within backend team boundaries and can be implemented immediately.
Steps 1, 3, and 5 affect other teams' files -- coordinate or assign accordingly.
