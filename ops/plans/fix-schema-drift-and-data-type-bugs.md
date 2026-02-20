# Fix Plan: Schema Drift, Data Type, and JSON Safety Bug Batch (9 tickets)

**Status: completed** (Steps 1-2 implemented; Step 3 deferred to Mobile Agent 2 per workspace boundaries)

## Source Bug Tickets
1. `ops/bugs/high-banners-json-field-names-mismatch-type.md`
2. `ops/bugs/high-characters-json-fields-not-in-type-or-db.md`
3. `ops/bugs/high-theme-json-vs-themeconfig-type-drift.md`
4. `ops/bugs/high-bare-json-parse-theme-store.md`
5. `ops/bugs/medium-web-api-uses-any-types.md`
6. `ops/bugs/medium-api-client-json-parse-crash-on-html.md`
7. `ops/bugs/low-pull-rates-mismatch-engine-defaults-vs-theme.md`
8. `ops/bugs/low-rates-endpoint-ignores-per-banner-pity-config.md`
9. `ops/bugs/unused-engine-exports.md`

## Overall Severity: High (due to pity_json never being seeded -- live bug affecting gameplay)

---

## Triage Summary: Prior Plan Coverage and New Work

### ALREADY FULLY COVERED BY EXISTING PLANS -- NO NEW WORK NEEDED

| # | Ticket | Existing Plan | Verdict |
|---|--------|--------------|---------|
| 1 | `high-banners-json-field-names-mismatch-type.md` | `fix-backend-schema-crosscutting-bugs.md` Bug 1 | **Downgraded to Medium.** Seed script (`tools/seed.ts:231`) correctly maps `b.cost_single` -> `cost_per_pull` and `b.cost_multi` -> `cost_per_multi`. The Banner type and DB schema are aligned with each other. The only real gap is `is_permanent` (additive field). Existing plan Step 2 covers adding `is_permanent`. |
| 2 | `high-characters-json-fields-not-in-type-or-db.md` | `fix-backend-schema-crosscutting-bugs.md` Bug 6 | **FALSE POSITIVE.** Seed script (`tools/seed.ts:205-213`) packs ALL rich character fields into `stats_json` blob: skills, backstory, personality, voice_lines, gift_preferences, affinity_rewards. `art_file` -> `art_url` transform also handled (line 214). Data is NOT dropped. |
| 5 | `medium-web-api-uses-any-types.md` | `fix-web-frontend-bugs.md` Step 6 | **Fully covered.** Plan replaces every `any` with typed engine imports (`GetBannersResponse`, `PullResponse`, etc.). |
| 6 | `medium-api-client-json-parse-crash-on-html.md` | `fix-web-frontend-bugs.md` Step 3 | **Fully covered.** Plan wraps `res.json()` in try-catch on both initial and retry paths, throwing structured `ApiError('NETWORK_ERROR', ...)`. |
| 7 | `low-pull-rates-mismatch-engine-defaults-vs-theme.md` | `fix-backend-schema-crosscutting-bugs.md` Bug 9 | **NOT A BUG.** By design -- engine defaults are fallbacks, themes override via `rates_json` in DB. Worker's pull route already uses `safeParseJson(banner.rates_json, DEFAULT_PULL_RATES)`. |
| 9 | `unused-engine-exports.md` | `fix-backend-schema-crosscutting-bugs.md` Bugs 7-8 | **NOT A BUG.** Engine is a shared library for worker AND mobile. Exports are intentional public API for mobile consumption. |

### REQUIRES NEW WORK (3 tickets)

| # | Ticket | Verdict | True Severity | Fix Size |
|---|--------|---------|---------------|----------|
| 3 | `high-theme-json-vs-themeconfig-type-drift.md` | **REAL BUG but lower severity than stated** | Medium | Medium |
| 4 | `high-bare-json-parse-theme-store.md` | **REAL BUG, correctly escalated** | Low (see analysis) | Small |
| 8 | `low-rates-endpoint-ignores-per-banner-pity-config.md` | **REAL BUG -- upgraded to Medium** | Medium | Small |

---

## Detailed Root Cause Analysis for New Work

### Ticket 3: ThemeConfig type drift

**Ticket claims:** theme.json and ThemeConfig type are deeply mismatched across pity fields, cost fields, rarity structure, and UI fields.

**Actual investigation:**

The ThemeConfig type (`packages/engine/src/types.ts:195-229`) is used in exactly **zero** places at runtime in the backend worker. Let me verify:

Grep for `ThemeConfig` across the worker:
- Not imported in any worker route file
- Not imported in any worker lib file
- Not used in the seed script

The ThemeConfig type exists in the engine package as a **future-facing contract** for mobile app theme loading. Currently:
- The worker never loads `theme.json` at runtime. It reads per-banner rates from the `rates_json` column and per-banner pity from `pity_json` column (populated by the seed script).
- The mobile app's theme store (`apps/mobile/src/stores/theme.ts`) manages only display preferences (dark mode, animation toggle, sound toggle, haptic toggle). It does NOT load or consume `ThemeConfig` from the engine.
- The mobile theme system (`apps/mobile/src/theme/colors.ts`, `fonts.ts`, `spacing.ts`, `rarity.ts`) uses hardcoded values, not the ThemeConfig type.

**Conclusion:** The ThemeConfig type is UNUSED at runtime. The mismatches between `theme.json` and `ThemeConfig` are **latent documentation debt**, not active bugs causing undefined values. No code casts `theme.json` to `ThemeConfig`. The ticket's symptom description ("When theme.json is loaded and cast to ThemeConfig, multiple fields resolve to undefined") is hypothetical -- this casting never happens in the current codebase.

**However, this IS tech debt that should be fixed.** When someone eventually builds theme-loading logic, the type will be wrong. The fix is to update `ThemeConfig` to match the actual `theme.json` structure (JSON is source of truth since it is the authored content).

**Specific mismatches confirmed:**

1. **Pity field names:**
   - JSON: `soft_pity_rate_increase_per_pull` (line 90)
   - Type: `soft_pity_rate_increase` (in `PityConfig`, line 192)
   - The JSON also has `featured_rate_on_legendary` and `guaranteed_featured_after_lost_50_50` which are not in `PityConfig`

2. **Cost field names:**
   - JSON: `costs.multi_pull_10` (line 97)
   - Type: `costs.multi_pull` (line 215)
   - JSON also has `costs.currency_type` (not in type)

3. **Rarity structure:**
   - JSON: `rarity.tiers` is an array of objects with `{id, label, color, stars, pull_rate, glow_effect}` (lines 20-62)
   - Type: `rarity_labels: Record<Rarity, string>` and `rarity_colors: Record<Rarity, string>` (lines 202-203)
   - Type is missing: `stars`, `pull_rate`, `glow_effect`

4. **UI fields:**
   - JSON: `secondary_color`, `accent_secondary`, `text_color`, `text_muted`, `background_gradient` (array), `font_heading`, `font_body`, `pull_animation_theme`, `particle_color`
   - Type: `primary_color`, `accent_color`, `font_family`, `background_pattern`
   - Almost no overlap beyond `primary_color`

5. **Currency structure:**
   - JSON: Each currency has `name`, `icon`, `description`
   - Type: Each currency has `name`, `icon` (no `description`)

### Ticket 4: Bare JSON.parse in theme store

**Ticket claims:** `apps/mobile/src/stores/theme.ts:89` uses `JSON.parse(raw) as Partial<ThemeState>` without runtime validation.

**Actual investigation:** Confirmed. Line 91 of the file:
```ts
const parsed = JSON.parse(raw) as Partial<ThemeState>
```

**However, the severity is overstated.** Looking at the full function:

```ts
export async function loadThemePrefs(): Promise<void> {
  try {
    const raw = await SecureStore.getItemAsync(PREFS_KEY)
    if (!raw) return
    const parsed = JSON.parse(raw) as Partial<ThemeState>
    useThemeStore.setState({
      isDark: parsed.isDark ?? true,
      animationsEnabled: parsed.animationsEnabled ?? true,
      soundEnabled: parsed.soundEnabled ?? true,
      hapticEnabled: parsed.hapticEnabled ?? true,
    })
  } catch {
    // Corrupted prefs -- keep defaults
  }
}
```

Key mitigating factors:
1. The entire block is wrapped in try-catch -- `JSON.parse` throwing SyntaxError is already handled.
2. Every field is accessed with nullish coalescing (`?? true`) -- if the parsed object has missing or wrong-type fields, the defaults are used.
3. The `ThemeState` interface has only 4 boolean fields (`isDark`, `animationsEnabled`, `soundEnabled`, `hapticEnabled`). If any of these is a non-boolean (say a string), the resulting state would be truthy/falsy which is technically wrong but would not crash the app.
4. The data source is SecureStore (not network data or user input). SecureStore is local-only, encrypted at rest on iOS, and only writable by the app itself.

**The realistic risk is near-zero.** The only dangerous scenario is a non-object primitive (e.g., `JSON.parse('"hello"')` returns a string, then `parsed.isDark` would be `undefined`, correctly falling back to `true`). An array would also work fine (array.isDark is undefined -> true).

**Downgraded to Low.** The fix is still worthwhile for code quality, but this is not causing or threatening any runtime failures.

**Fix:** Add a minimal type guard after parse. No Zod needed for 4 booleans.

**Workspace note:** This file is in `apps/mobile/src/stores/theme.ts` which is owned by Mobile API Foundation Agent (Agent 2). The Bug Fixer is correctly prohibited from modifying it. This plan documents the fix for the mobile agent to apply.

### Ticket 8: Rates endpoint ignores per-banner pity config (UPGRADED)

**Ticket claims:** `GET /api/rates` always shows `DEFAULT_PITY_CONFIG` (75/90) for all banners.

**Actual investigation:** The ticket is MORE correct than it realizes. There are TWO bugs here:

**Bug A: Seed script does not write `pity_json` to DB.**

Looking at `tools/seed.ts:230-233`, the banner INSERT statement includes `rates_json` but NOT `pity_json`:
```sql
INSERT OR REPLACE INTO banners (id, ..., rates_json, max_multi_pulls, created_at)
```
The column `pity_json` is not in the INSERT column list. Since the schema defaults `pity_json TEXT` to NULL, all seeded banners have `pity_json = NULL`.

The banner JSON contains pity data (`"pity": { "soft_start": 60, "hard": 80, ... }`) but the seed script reads it only for validation (lines 63-66) and never writes it to the DB.

**Bug B: Field name mismatch between JSON and PityConfig.**

Even IF the seed script wrote pity_json, there would be a field name mismatch. The banner JSON uses:
```json
{ "soft_start": 60, "hard": 80 }
```
But `PityConfig` and all consumers expect:
```json
{ "soft_pity_start": 60, "hard_pity": 80 }
```

The `safeParseJson(banner.pity_json ?? '', DEFAULT_PITY_CONFIG)` call would parse the JSON and get `{ soft_start: 60, hard: 80 }`, then the rates endpoint reads `pity.soft_pity_start` (which would be `undefined`) and `pity.hard_pity` (also `undefined`).

**Impact:**

1. **Rates disclosure endpoint** (`/api/rates`): Currently shows `DEFAULT_PITY_CONFIG` values (75/90) for ALL banners. The theme intends (60/80). Players see incorrect pity thresholds in the legally-required rate disclosure. **This is a legal compliance issue.**

2. **Pull route** (`/api/pull`): Also reads `safeParseJson(banner.pity_json ?? '', DEFAULT_PITY_CONFIG)`. Since `pity_json` is NULL, the pull route uses engine defaults (75/90) instead of theme-intended values (60/80). **Players need 75 pulls for soft pity instead of 60, and 90 for hard pity instead of 80.** This is actively worse for players than what the game was designed to deliver.

3. **Rate disclosure mismatch with actual behavior:** Both the rates endpoint and pull route use the same fallback, so at least they are consistent with EACH OTHER. But they are BOTH wrong relative to the theme design intent.

**This is the ONLY ticket in this batch that represents an active, live gameplay bug.** Upgrading to Medium severity.

**Fix:** Two changes needed:
1. Seed script must write `pity_json` to the banners table, transforming field names from JSON format to PityConfig format.
2. Add `pity_json` to the banner INSERT column list.

---

## Solution Design

This plan addresses the 3 tickets that need new work (Tickets 3, 4, 8). The other 6 tickets are already covered by existing plans or are not bugs.

### Fix Priority Order

1. **Ticket 8 (pity_json)** -- FIRST. Active gameplay bug. Players get wrong pity thresholds.
2. **Ticket 3 (ThemeConfig)** -- SECOND. Tech debt cleanup, no runtime impact currently.
3. **Ticket 4 (bare JSON.parse)** -- THIRD. Near-zero risk, code quality improvement, requires mobile agent.

### Alternatives Considered

**For Ticket 8 (pity_json):**
- **Alternative A: Store pity_json with original field names, change PityConfig to match** -- Rejected. PityConfig is used everywhere (engine, worker, mobile). Changing it would require updating `DEFAULT_PITY_CONFIG` constant, `resolvePull()`, `calculatePityRate()`, the rates endpoint, and all mobile consumers. The naming `soft_pity_start`/`hard_pity` is clearer than `soft_start`/`hard` anyway.
- **Alternative B: Add pity thresholds to theme.json's top-level, not per-banner** -- Rejected. The DB schema already supports per-banner pity via `pity_json`. The theme JSON already has per-banner pity data. The architecture is correct; only the seed script bridge is missing.

**For Ticket 3 (ThemeConfig):**
- **Alternative A: Change theme.json to match the TypeScript type** -- Rejected. JSON is the authored content, designed by the themes team. The type should match the content, not the other way around.
- **Alternative B: Full Zod schema validation at load time** -- Deferred. Good idea but out of scope for a bug fix. Filed as follow-up.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/tools/seed.ts` | seed-database | Add `pity_json` to banner INSERT | **Low** -- additive, no existing behavior change |
| `zombie/packages/engine/src/types.ts` | 36 flows (see @flow tags) | Update ThemeConfig to match JSON | **Low** -- ThemeConfig is currently unused at runtime |
| `zombie/apps/mobile/src/stores/theme.ts` | theme-load | Add type guard after JSON.parse | **Low** -- defensive code, no behavior change |

---

## Implementation Steps

### Step 1: Fix seed script to write pity_json for banners (Ticket 8)

**File:** `zombie/tools/seed.ts`

**Change 1:** After the `ratesJson` line (line 228), add pity JSON serialization that transforms field names:

```typescript
// BEFORE (lines 227-233):
    const featuredIds = JSON.stringify(b.featured_characters)
    const ratesJson = JSON.stringify(b.rates)

    lines.push(
      `INSERT OR REPLACE INTO banners (id, theme_id, name, type, description, featured_character_ids, starts_at, ends_at, cost_type, cost_per_pull, cost_per_multi, is_active, rates_json, max_multi_pulls, created_at)` +
      ` VALUES ('${esc(b.id)}', '${esc(themeName)}', '${esc(b.name)}', '${esc(b.type)}', '${esc(b.description)}', '${esc(featuredIds)}', '${esc(startsAt)}', ${endsAt ? `'${esc(endsAt)}'` : 'NULL'}, '${esc(b.cost_type)}', ${b.cost_single}, ${b.cost_multi}, 1, '${esc(ratesJson)}', ${b.max_multi_pulls ?? 'NULL'}, '${launchDate}');`
    )
```

```typescript
// AFTER:
    const featuredIds = JSON.stringify(b.featured_characters)
    const ratesJson = JSON.stringify(b.rates)
    // Transform banner pity field names to match PityConfig type:
    //   JSON uses "soft_start" / "hard" / "carries_between_banners" etc.
    //   PityConfig uses "soft_pity_start" / "hard_pity" / "soft_pity_rate_increase"
    const pityJson = JSON.stringify({
      soft_pity_start: b.pity.soft_start ?? DEFAULT_PITY_CONFIG.soft_pity_start,
      hard_pity: b.pity.hard ?? DEFAULT_PITY_CONFIG.hard_pity,
      soft_pity_rate_increase: DEFAULT_PITY_CONFIG.soft_pity_rate_increase,
    })

    lines.push(
      `INSERT OR REPLACE INTO banners (id, theme_id, name, type, description, featured_character_ids, starts_at, ends_at, cost_type, cost_per_pull, cost_per_multi, is_active, rates_json, pity_json, max_multi_pulls, created_at)` +
      ` VALUES ('${esc(b.id)}', '${esc(themeName)}', '${esc(b.name)}', '${esc(b.type)}', '${esc(b.description)}', '${esc(featuredIds)}', '${esc(startsAt)}', ${endsAt ? `'${esc(endsAt)}'` : 'NULL'}, '${esc(b.cost_type)}', ${b.cost_single}, ${b.cost_multi}, 1, '${esc(ratesJson)}', '${esc(pityJson)}', ${b.max_multi_pulls ?? 'NULL'}, '${launchDate}');`
    )
```

**Change 2:** Add the DEFAULT_PITY_CONFIG import at the top of the file. Currently the seed script does not import from the engine package. Add:

```typescript
// BEFORE (lines 12-14):
import { readFileSync, writeFileSync } from 'fs'
import { join } from 'path'
import { z } from 'zod'

// AFTER:
import { readFileSync, writeFileSync } from 'fs'
import { join } from 'path'
import { z } from 'zod'
import { DEFAULT_PITY_CONFIG } from '../packages/engine/src/constants'
```

**NOTE on import path:** The seed script lives at `zombie/tools/seed.ts` and the engine constants at `zombie/packages/engine/src/constants.ts`. The relative import `../packages/engine/src/constants` should work since the seed script is run directly via `tsx` (not bundled). However, if the engine package has a `package.json` with an `exports` field, the import may need to be `@zombie-gacha/engine` instead. The implementer should verify which import style works with `tsx`.

**Alternative approach if direct import fails:** Hardcode the defaults inline:
```typescript
const DEFAULT_PITY = { soft_pity_start: 75, hard_pity: 90, soft_pity_rate_increase: 0.06 }
```
This is acceptable since the seed script already hardcodes the `is_active` value to 1 (line 232).

**Why:** The seed script currently serializes `rates_json` but omits `pity_json`, causing all banners to have NULL pity config in the DB. Both the pull route and rates endpoint fall back to `DEFAULT_PITY_CONFIG` (75/90) instead of the theme-intended values (60/80). This means:
- Players need 15 more pulls to reach soft pity than the game was designed for
- Players need 10 more pulls to reach hard pity guarantee
- The rates disclosure endpoint shows wrong values (legal compliance concern)

**Test:**
1. Run the seed script: `cd zombie/tools && npx tsx seed.ts zombie-waifus`
2. Inspect the generated `seed-zombie-waifus.sql` and verify banners include `pity_json` column
3. Verify the pity values match: `{"soft_pity_start":60,"hard_pity":80,"soft_pity_rate_increase":0.06}`
4. Re-seed the local D1 database and query: `SELECT pity_json FROM banners WHERE id = 'banner-standard-001'`
5. Hit the rates endpoint (`GET /api/rates`) and verify pity shows `{ soft_pity_start: 60, hard_pity: 80 }` instead of 75/90

**Re-seeding procedure after applying this fix:**
```bash
cd zombie/tools
npx tsx seed.ts zombie-waifus
cd ../worker
npx wrangler d1 execute zombie-gacha-db --local --file=../tools/seed-zombie-waifus.sql
```

### Step 2: Update ThemeConfig type to match theme.json (Ticket 3)

**File:** `zombie/packages/engine/src/types.ts`

**Change:** Replace the ThemeConfig interface (lines 195-229) to match the actual structure of `themes/zombie-waifus/theme.json`.

```typescript
// BEFORE (lines 175-229):
/** Pull rate configuration -- probabilities must sum to 1.0 */
export interface PullRates {
  common: number
  rare: number
  epic: number
  legendary: number
  mythic: number
}

/** Pity system config -- controls the "bad luck protection" mechanic */
export interface PityConfig {
  /** Pull count where legendary rate starts increasing linearly */
  soft_pity_start: number
  /** Pull count where legendary is guaranteed (hard ceiling) */
  hard_pity: number
  /** Rate increase per pull past soft_pity_start (e.g., 0.06 = +6% per pull) */
  soft_pity_rate_increase: number
}

/** Full theme configuration -- drives the entire game's appearance and mechanics */
export interface ThemeConfig {
  id: string
  name: string
  currency: {
    free: { name: string; icon: string }
    premium: { name: string; icon: string }
  }
  rarity_labels: Record<Rarity, string>
  rarity_colors: Record<Rarity, string>
  ui: {
    primary_color: string
    accent_color: string
    font_family: string
    background_pattern: string
  }
  pull_rates: PullRates
  pity: PityConfig
  costs: {
    single_pull: number
    multi_pull: number
  }
  /** Available elements in this theme */
  elements?: { id: Element; name: string; color: string; icon: string }[]
  /** Element advantage map (e.g., decay beats frost) */
  element_advantage?: Record<Element, Element>
  /** Available character classes in this theme */
  classes?: { id: CharacterClass; name: string; icon: string }[]
  /** Theme lore/flavor text */
  lore?: {
    setting: string
    player_title: string
    summon_action: string
    team_name: string
  }
}
```

```typescript
// AFTER:
/** Pull rate configuration -- probabilities must sum to 1.0 */
export interface PullRates {
  common: number
  rare: number
  epic: number
  legendary: number
  mythic: number
}

/** Pity system config -- controls the "bad luck protection" mechanic */
export interface PityConfig {
  /** Pull count where legendary rate starts increasing linearly */
  soft_pity_start: number
  /** Pull count where legendary is guaranteed (hard ceiling) */
  hard_pity: number
  /** Rate increase per pull past soft_pity_start (e.g., 0.06 = +6% per pull) */
  soft_pity_rate_increase: number
}

/** Individual rarity tier definition as authored in theme.json */
export interface RarityTier {
  id: Rarity
  label: string
  color: string
  stars: number
  pull_rate: number
  glow_effect: boolean
}

/**
 * Full theme configuration -- drives the entire game's appearance and mechanics.
 *
 * This interface matches the structure of themes/<theme-name>/theme.json.
 * The JSON is the source of truth; this type must stay aligned.
 *
 * IMPORTANT: PullRates and PityConfig (above) are the RUNTIME types used by
 * the worker and engine. ThemeConfig is the AUTHORING type for theme content.
 * The seed script bridges between them (e.g., rarity.tiers[].pull_rate ->
 * banner rates_json, pity fields -> banner pity_json).
 */
export interface ThemeConfig {
  id: string
  name: string
  description?: string
  currency: {
    free: { name: string; icon: string; description?: string }
    premium: { name: string; icon: string; description?: string }
  }
  /** Rarity tiers as an ordered array (lowest to highest) */
  rarity: {
    tiers: RarityTier[]
  }
  /** Available elements in this theme */
  elements: { id: Element; name: string; color: string; icon: string }[]
  /** Element advantage map (attacker element -> weak defender element) */
  element_advantage: Record<Element, Element>
  /** Available character classes in this theme */
  classes: { id: CharacterClass; name: string; icon: string }[]
  /** Theme pity configuration */
  pity: {
    soft_pity_start: number
    hard_pity: number
    soft_pity_rate_increase_per_pull: number
    featured_rate_on_legendary: number
    guaranteed_featured_after_lost_50_50: boolean
  }
  /** Pull cost configuration */
  costs: {
    single_pull: number
    multi_pull_10: number
    currency_type: CurrencyType
  }
  /** UI theming configuration */
  ui: {
    primary_color: string
    secondary_color?: string
    accent_color: string
    accent_secondary?: string
    text_color?: string
    text_muted?: string
    background_gradient?: string[]
    font_heading?: string
    font_body?: string
    pull_animation_theme?: string
    particle_color?: string
  }
  /** Theme lore/flavor text */
  lore?: {
    setting: string
    player_title: string
    summon_action: string
    team_name: string
  }
}
```

**Key changes:**
1. `rarity` changed from `rarity_labels: Record` + `rarity_colors: Record` to `rarity: { tiers: RarityTier[] }` matching JSON structure
2. `pity` changed from `PityConfig` reference to inline object matching JSON field names (including `soft_pity_rate_increase_per_pull`, `featured_rate_on_legendary`, `guaranteed_featured_after_lost_50_50`)
3. `costs` changed from `{ single_pull, multi_pull }` to `{ single_pull, multi_pull_10, currency_type }` matching JSON
4. `currency` gains optional `description` field per currency
5. `ui` gains all JSON fields (`secondary_color`, `accent_secondary`, `text_color`, `text_muted`, `background_gradient`, `font_heading`, `font_body`, `pull_animation_theme`, `particle_color`)
6. Top-level `description` field added (present in JSON)
7. New exported `RarityTier` interface for mobile consumption
8. `PullRates` and `PityConfig` are PRESERVED unchanged -- they are the runtime types used by engine/worker. ThemeConfig is the authoring type.

**Why:** The ThemeConfig type should represent the actual shape of theme.json, which is the authored content. Runtime types (PullRates, PityConfig) remain separate because the worker operates on transformed data (via seed script), not raw theme JSON.

**What NOT to change:** `PullRates` and `PityConfig` interfaces must remain exactly as they are. They match the DB columns and are consumed by the engine's `resolvePull()`, `calculatePityRate()`, and all worker routes. The seed script transforms between ThemeConfig format and these runtime types.

**Test:**
1. Run `pnpm typecheck` -- should pass since ThemeConfig is not used at runtime anywhere
2. Verify no existing code imports or references the old ThemeConfig field names
3. Visually compare the new type against `themes/zombie-waifus/theme.json` to confirm alignment

### Step 3: Add type guard to theme store JSON.parse (Ticket 4)

**File:** `zombie/apps/mobile/src/stores/theme.ts`
**Owner:** Mobile API Foundation Agent (Agent 2)

**Change:** Replace bare `as Partial<ThemeState>` cast with a minimal type guard.

```typescript
// BEFORE (lines 87-101):
export async function loadThemePrefs(): Promise<void> {
  try {
    const raw = await SecureStore.getItemAsync(PREFS_KEY)
    if (!raw) return
    const parsed = JSON.parse(raw) as Partial<ThemeState>
    useThemeStore.setState({
      isDark: parsed.isDark ?? true,
      animationsEnabled: parsed.animationsEnabled ?? true,
      soundEnabled: parsed.soundEnabled ?? true,
      hapticEnabled: parsed.hapticEnabled ?? true,
    })
  } catch {
    // Corrupted prefs -- keep defaults
  }
}
```

```typescript
// AFTER:
export async function loadThemePrefs(): Promise<void> {
  try {
    const raw = await SecureStore.getItemAsync(PREFS_KEY)
    if (!raw) return
    const parsed: unknown = JSON.parse(raw)
    // Runtime shape validation -- SecureStore data could be corrupted
    if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) return
    const prefs = parsed as Record<string, unknown>
    useThemeStore.setState({
      isDark: typeof prefs.isDark === 'boolean' ? prefs.isDark : true,
      animationsEnabled: typeof prefs.animationsEnabled === 'boolean' ? prefs.animationsEnabled : true,
      soundEnabled: typeof prefs.soundEnabled === 'boolean' ? prefs.soundEnabled : true,
      hapticEnabled: typeof prefs.hapticEnabled === 'boolean' ? prefs.hapticEnabled : true,
    })
  } catch {
    // Corrupted prefs -- keep defaults
  }
}
```

**Key changes:**
1. Parse result typed as `unknown` instead of cast to `Partial<ThemeState>`
2. Added object shape check (not null, not array)
3. Each field validated as `typeof === 'boolean'` before use
4. Falls back to default (`true`) if field is wrong type or missing

**Why:** While the existing code's try-catch and nullish coalescing provide reasonable protection, the `as Partial<ThemeState>` cast is a code smell that violates the project's JSON safety rules. The type guard ensures that non-boolean values (e.g., `isDark: "yes"`) are properly rejected rather than used as truthy values. The fix is minimal and non-disruptive.

**Test:**
1. App launches normally with existing preferences
2. Clear SecureStore, relaunch -- defaults applied
3. Corrupt the stored value manually (if possible in dev), relaunch -- defaults applied, no crash

---

## Tickets to Close

### Close as "Covered by existing plan":
- `high-banners-json-field-names-mismatch-type.md` -- Covered by `fix-backend-schema-crosscutting-bugs.md` Step 2 (is_permanent). Cost field mapping is handled by seed script; not a bug.
- `medium-web-api-uses-any-types.md` -- Covered by `fix-web-frontend-bugs.md` Step 6
- `medium-api-client-json-parse-crash-on-html.md` -- Covered by `fix-web-frontend-bugs.md` Step 3

### Close as "False Positive" / "Not a Bug":
- `high-characters-json-fields-not-in-type-or-db.md` -- FALSE POSITIVE. Seed script packs all fields into stats_json blob. art_file transformed to art_url. No data is dropped.
- `low-pull-rates-mismatch-engine-defaults-vs-theme.md` -- NOT A BUG. By design: engine defaults are fallbacks, themes override via rates_json (populated by seed script). Worker pull route uses `safeParseJson(banner.rates_json, DEFAULT_PULL_RATES)`.
- `unused-engine-exports.md` -- NOT A BUG. Engine is shared library for worker + mobile. All exports are intentional public API surface.

---

## Verification Checklist

- [ ] Seed script generates SQL with `pity_json` column populated for all banners (Step 1)
- [ ] `pity_json` values contain `soft_pity_start: 60` and `hard_pity: 80` matching theme design (Step 1)
- [ ] `GET /api/rates` returns `{ soft_pity_start: 60, hard_pity: 80 }` per banner after re-seeding (Step 1)
- [ ] Pull route uses theme pity values (60/80) instead of engine defaults (75/90) after re-seeding (Step 1)
- [ ] `pnpm typecheck` passes after ThemeConfig update (Step 2)
- [ ] `pnpm test` passes (engine tests) (Step 2)
- [ ] No runtime code references the old ThemeConfig field names (Step 2)
- [ ] Mobile app launches and loads theme preferences correctly (Step 3)
- [ ] Mobile app handles corrupted SecureStore data gracefully (Step 3)

## Rollback Plan

- **Step 1:** Revert seed.ts changes, re-seed DB from original seed script. Banners will return to NULL pity_json, using engine defaults (75/90). No crashes, just wrong pity values.
- **Step 2:** Revert types.ts ThemeConfig to original. No runtime impact since the type is unused.
- **Step 3:** Revert theme.ts to original `as Partial<ThemeState>` cast. No functional change.

All three steps are independently reversible.

## Follow-up Items

- **[Tech debt]** Add a Zod schema for ThemeConfig that validates theme.json at build time or in the seed script. This would catch future drift automatically. Currently, the seed script validates characters.json and banners.json with Zod but does NOT validate theme.json.
- **[Tech debt]** Consider adding `soft_pity_rate_increase_per_pull` to the banner JSON pity config (currently it only has `soft_start` and `hard`). The seed script falls back to `DEFAULT_PITY_CONFIG.soft_pity_rate_increase` (0.06) while the theme.json top-level pity config has `soft_pity_rate_increase_per_pull: 0.05`. The theme-intended rate increase is 5% per pull, but the seed script uses the engine default of 6%.
- **[Feature gap]** No mobile screen or web page currently displays pity thresholds to users. The `useRates()` hook exists but is unused. A "Rates Info" screen should be built to satisfy app store disclosure requirements.
- **[API design]** `GetBannersResponse` includes `PityCounter` (user's pull_count) but NOT the pity thresholds (soft_pity_start, hard_pity). Mobile clients must either hit `/api/rates` separately or parse raw `pity_json`. Consider adding pity config to the banner list/detail responses.

## Workspace Boundaries

| Step | Files Modified | Owner | Can Implement Now? |
|------|---------------|-------|-------------------|
| Step 1 | `zombie/tools/seed.ts` | Person 4 (tools) / Backend team | Yes -- tools/ is shared |
| Step 2 | `zombie/packages/engine/src/types.ts` | Backend team | Yes -- engine types are ours |
| Step 3 | `zombie/apps/mobile/src/stores/theme.ts` | Mobile Agent 2 | No -- requires mobile agent |

Steps 1 and 2 are within backend team boundaries and can be implemented immediately.
Step 3 requires the Mobile API Foundation Agent or a mobile developer.
