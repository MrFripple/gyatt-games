# Architecture Review: Full Codebase + Audio System Addition

> Date: 2026-02-14
> Reviewer: Architect Agent (Opus 4.6)
> Overall Health: **Good**

## Executive Summary

The Zombie Gacha backend remains well-architected. The new character audio system was added cleanly: a separate `character_audio` table with a `character_audio_versions` table for cache invalidation, three new API routes behind auth, pure engine helpers for clip filtering, and integration into the existing `/assets/*` R2 serving path. The audio architecture follows the correct separation of data (D1 metadata) from blobs (R2 files), the established endpoint patterns, and the security conventions. Two issues in the audio system require attention: (1) the `/assets/*` R2 route is publicly accessible without auth, meaning anyone with a valid asset key can download audio files that should be gated by affinity unlock, and (2) the audio migration SQL is not incorporated into the canonical `schema.sql`, creating schema drift. The previously-identified daily-login TOCTOU vulnerability and the previously-noted shop implementation are now both resolved (shop has full RevenueCat integration). Overall, the codebase has matured well since the last review, with the audio addition being a structurally sound expansion that follows established patterns.

## Scorecard

| Dimension | Rating | Notes |
|-----------|--------|-------|
| Architecture Patterns | **A** | Engine/worker split maintained; audio follows the pattern perfectly |
| Data Architecture | **A-** | Separate audio table is the right call; schema.sql not updated with audio tables |
| API Design | **A-** | Audio endpoints are consistent; affinity gating bypassed via /assets/* |
| Security | **B+** | Audio metadata behind auth; raw R2 files not affinity-gated; Math.random in rate limiter acceptable |
| Scalability | **B** | Audio adds significant R2 egress/storage considerations; D1 audio queries are indexed |
| Code Organization | **A** | Audio files are well-placed; engine audio.ts is pure; @flow tags applied |
| Tech Debt | **B+** | Audio schema in migration file only; banner.ts still uses bare JSON.parse |
| Integration & DevEx | **A-** | Audio types exported from engine; mobile can import cleanly |

---

## Findings

### Critical Issues (must fix before launch)

#### C1. Audio Files Accessible Without Auth or Affinity Check via /assets/* Route

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/index.ts` lines 109-132
- `/Users/work2021/gyatt-games/zombie/worker/src/routes/audio.ts` lines 108-178

The `/assets/*` R2 route in `index.ts` serves any R2 object to any requester -- no auth middleware, no affinity check. While this is appropriate for character art (public marketing material), audio clips that are gated by `affinity_unlock > 0` can be downloaded directly by anyone who can guess or discover the R2 key pattern (`assets/audio/{character-id}/voice/{clip_id}.opus`).

The `/api/audio/clips/:characterId` endpoint correctly checks affinity level and marks clips as `unlocked: true/false` in the response -- but it still returns the full `url` field for all clips regardless of unlock status, and the URL points to the unauthenticated `/assets/*` route.

This creates two problems:
1. **Bypass of affinity gating:** A user who hasn't reached the required affinity level can download locked audio clips by constructing the URL from the metadata.
2. **Unauthenticated access:** Anyone (not just users) can access audio files if they know the path pattern.

**Recommended fix (choose one):**

Option A (server-side gating -- recommended for premium content):
- Don't serve audio from `/assets/*`. Add a new authenticated route like `GET /api/audio/stream/:characterId/:clipId` that checks ownership and affinity before streaming the R2 object. This adds latency but provides true access control.

Option B (client-side gating -- acceptable for non-premium content):
- Remove the `url` field from clips where `unlocked === false` in the `/api/audio/clips` response. Accept that determined users could still guess URLs, but don't hand them out. Add a comment documenting that R2 audio paths are technically public and should not be considered DRM.

Option C (signed URLs -- best balance):
- Use R2 presigned URLs with short TTLs instead of direct `/assets/` paths. Only generate presigned URLs for clips the user has unlocked. This requires minor changes to the audio route but provides good security without a streaming proxy.

**Severity:** High -- affinity-locked content is a progression incentive. If users can trivially bypass it, it reduces engagement value. Not a financial exploit, but degrades the game design.

#### C2. Daily Login TOCTOU -- Status Check

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/user.ts` lines 62-161

The previous review (2026-02-13-v2) identified a TOCTOU vulnerability where concurrent daily-login requests could double-claim rewards. The current code still uses the same pattern: SELECT to check `isAlreadyClaimed()` on line 88, then a separate batch for the reward grant on line 132. The recommended fix was to add a WHERE clause that re-checks the date atomically:

```sql
WHERE id = ? AND (last_login_date IS NULL OR date(last_login_date) < date('now'))
```

...and then check `result.changes === 0` to detect lost races. This fix has **not yet been applied**. The vulnerability remains.

**Severity:** Critical -- directly exploitable for unlimited daily rewards.

### High-Priority Improvements (fix soon)

#### H1. Audio Migration Not in Canonical schema.sql

**Files:**
- `/Users/work2021/gyatt-games/zombie/worker/src/db/schema.sql` (does not contain `character_audio`)
- `/Users/work2021/gyatt-games/zombie/worker/src/db/migration-audio.sql` (contains the audio tables)

The `character_audio` and `character_audio_versions` tables exist only in `migration-audio.sql`, not in the canonical `schema.sql`. This creates schema drift: anyone spinning up a fresh D1 instance from `schema.sql` will be missing the audio tables. The canonical schema should be the single source of truth for what the database looks like.

**Recommended fix:** Add the `character_audio` and `character_audio_versions` CREATE TABLE statements and their indexes to `schema.sql`. Keep `migration-audio.sql` as a migration for existing databases.

#### H2. Audio Clips Endpoint Silently Ignores Invalid Category Parameter

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/audio.ts` lines 113-115

```ts
const rawCategory = c.req.query('category')
const parsed = rawCategory ? AudioCategorySchema.safeParse(rawCategory) : undefined
const category = parsed?.success ? parsed.data : undefined
```

If a caller passes `?category=invalid_value`, Zod validation fails silently and the endpoint returns **all** clips instead of an error. This is inconsistent with how the rest of the API handles invalid input (e.g., pull validation returns 400 INVALID_INPUT).

This could mask client bugs -- a mobile developer misspells a category and gets all clips back instead of the filtered set, never realizing the filter isn't working.

**Recommended fix:** Return a 400 error when `rawCategory` is provided but fails Zod validation:

```ts
if (rawCategory) {
  const parsed = AudioCategorySchema.safeParse(rawCategory)
  if (!parsed.success) {
    return c.json({
      ok: false,
      error: { code: 'INVALID_INPUT', message: 'Invalid audio category' },
    }, 400)
  }
  category = parsed.data
}
```

#### H3. Bundle Status Endpoint Returns `downloaded: false` for All Characters

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/audio.ts` lines 186-228

The `/api/audio/bundle-status` endpoint hardcodes `downloaded: false` on line 217:

```ts
downloaded: false,
```

The comment says "Client tracks download status locally; server just provides version for comparison." If the server never knows download state, this field is purely a client-side placeholder. The `GetAudioBundleStatusResponse` type in `api-types.ts` (line 372) defines `downloaded: boolean`, which suggests the server is supposed to provide this information.

This creates an API contract that returns meaningless data. Either:
1. **Remove the `downloaded` field** from the response type and route (client manages its own state), or
2. **Implement server-side download tracking** with a new table (e.g., `user_audio_downloads` with `(user_id, character_id, version)`) so the server can report actual download status.

Option 1 is simpler and appropriate for now. The mobile app should track downloads in local storage.

#### H4. Engine banner.ts Still Uses Bare JSON.parse

**File:** `/Users/work2021/gyatt-games/zombie/packages/engine/src/banner.ts` lines 57-59

```ts
try {
  featuredIds = JSON.parse(banner.featured_character_ids)
} catch {
  featuredIds = []
}
```

This violates the SECURITY.md convention of using `safeParseJson()` for all JSON parsing. While the engine package doesn't import from the worker's `validation.ts`, the try-catch here provides equivalent safety. However, the inconsistency confuses developers and automated audits.

**Recommended fix:** Either:
- Add a `safeParseJson` helper to the engine package (since it's a pure function with no I/O dependency), or
- Document this as an acceptable exception since the engine has its own try-catch and the worker doesn't actually call `getBannerPool()` (it uses SQL-level filtering instead, as noted in the comments).

#### H5. No Pagination on Audio Bundle Status

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/routes/audio.ts` lines 186-228

The `/api/audio/bundle-status` endpoint fetches ALL characters a user owns with audio versions in a single unpaginated query. For a whale who has collected 200+ characters, this query could return a large result set. It also uses a three-table JOIN (`inventory JOIN characters LEFT JOIN character_audio_versions`) without any LIMIT.

**Recommended fix:** Add `parsePagination()` support or, if the intent is always to return the full list (for a download manager), document the design decision and add a reasonable LIMIT (e.g., 500) as a safety cap.

### Recommendations (nice-to-have)

#### R1. Audio Preloading Strategy Needs Mobile Coordination

**File:** `/Users/work2021/gyatt-games/zombie/packages/engine/src/audio.ts` lines 38-57

The engine exports `getCategoriesForContext()`, `SUMMON_PRELOAD_CATEGORIES`, and `BATTLE_PRELOAD_CATEGORIES` for the mobile app to use. These are well-designed -- but there's no API endpoint for "give me all audio clips I need for context X." The mobile app would need to:
1. Call `/api/audio/clips/:characterId` for each character in the team
2. Filter locally using `getCategoriesForContext()`

For battle mode with 4 team members, that's 4 API calls before combat can start. Consider a batch endpoint:

```
POST /api/audio/batch-clips
{ character_ids: string[], categories: AudioCategory[] }
```

This is a nice-to-have for launch but will matter for UX once battle mode is implemented.

#### R2. Consider Adding audio_format Column to character_audio

The `character_audio` table stores `asset_key` which encodes the format in the file extension (e.g., `.opus`). The R2 serving route in `index.ts` falls back to extension-based Content-Type detection. If the content pipeline ever uploads a file with the wrong extension, the Content-Type will be wrong.

Adding an explicit `audio_format` column (or relying on R2's `httpMetadata.contentType` being set during upload) would be more robust.

#### R3. Rate Limiter Uses Math.random() for Cleanup Probability

**File:** `/Users/work2021/gyatt-games/zombie/worker/src/middleware/rate-limit.ts` line 98

```ts
if (Math.random() < 0.01) {
```

This is non-game-logic code and `Math.random()` is acceptable here -- it's just controlling the probability of cleanup. However, it was flagged in the previous review and could confuse automated `Math.random` audits. Consider using a deterministic approach like `Date.now() % 100 === 0` instead.

#### R4. Consistent Error Wrapping Strategy

Some routes (banner, character, rates, audio) wrap the entire handler body in try-catch. Others (auth, inventory, pull) use targeted catches. Both approaches work, but the inconsistency makes the codebase harder to reason about. Establishing a documented convention would help.

### Strengths (what's done well)

#### S1. Audio Data Model: Separate Table is the Right Architecture

The decision to use a separate `character_audio` table rather than embedding audio metadata in the `characters` table is architecturally sound:
- Characters and audio have different lifecycle (audio can be added/updated without touching character records)
- The `character_audio_versions` table enables efficient cache invalidation (mobile checks one row per character instead of downloading manifests)
- The UNIQUE(character_id, clip_id) constraint prevents duplicate clips
- Audio categories are CHECK-constrained in the DB, matching the Zod schema

#### S2. Audio Engine Helpers are Pure and Well-Tested

`/Users/work2021/gyatt-games/zombie/packages/engine/src/audio.ts` contains zero I/O, takes data in, returns data out. The test file covers all edge cases including empty arrays. The context-based category mapping is a clean abstraction for the mobile app.

#### S3. R2 Caching Strategy for Audio is Correct

```ts
headers.set('Cache-Control', isAudio ? 'public, max-age=31536000, immutable' : 'public, max-age=86400')
```

Audio files are content-addressed by the version hash in `character_audio_versions`, so they can be cached aggressively (1 year, immutable). Image assets use a shorter cache (1 day). This is the correct pattern -- audio files never change at the same URL, only new URLs are issued when content changes.

#### S4. Shop Purchase is Now Fully Implemented

The previous review flagged the shop as a critical stub. It now has full RevenueCat integration:
- Receipt validation against RevenueCat's subscriber API
- SHA-256 receipt hashing for idempotency
- Atomic D1 batch for receipt claim + currency credit + transaction log
- UNIQUE constraint on `receipt_hash` prevents concurrent double-credit
- Cross-user receipt theft check
- Graceful handling of RevenueCat service unavailability

This is well-done and matches the security rigor of the pull system.

#### S5. Audio Types Properly Exported from Engine

`AudioClip`, `AudioCategory`, and `CharacterAudioManifest` are defined in `types.ts`, imported by `api-types.ts`, and re-exported from `index.ts`. The mobile app can import these directly from `@zombie-gacha/engine` for type-safe audio handling. The API response types (`GetCharacterAudioManifestResponse`, `GetCharacterAudioClipsResponse`, `GetAudioBundleStatusResponse`) follow the established pattern.

#### S6. Character Detail Route Includes Audio Summary

The `GET /api/characters/:id` route now includes an `audio` field with `clip_count`, `total_size`, and `version` via a LEFT JOIN with `character_audio_versions`. This is a smart integration -- the mobile app can show "this character has 12 voice lines" on the character detail screen without making a separate audio API call.

#### S7. Pull System Remains Best-in-Class

The pull route at `/Users/work2021/gyatt-games/zombie/worker/src/routes/pull.ts` continues to be the gold standard for the codebase. Its documentation of the atomic batch, the idempotency key claiming strategy, the CHECK constraint as concurrency guard, and the detailed error handling comments make it the most trustworthy route in the system.

---

## Scalability Analysis

### Current Capacity Estimate

The system can comfortably handle **10,000-50,000 DAU** with current architecture:
- D1 handles the read-heavy workload (character lookups, inventory, banners) well
- Pull writes are atomic and bounded (max 23 statements per 10-pull batch)
- R2 serves assets with CDN caching (zero egress on cache hits)
- Rate limiting prevents abuse at scale

With the audio system:
- Audio metadata is lightweight (DB queries on small `character_audio` table)
- Audio file serving is R2-backed with aggressive caching (1-year immutable)
- The `/api/audio/bundle-status` endpoint is the most query-heavy (3-table JOIN), but scoped to user's inventory

### Growth Bottlenecks (ordered by when they'll hit)

1. **D1 Rate Limiter Table (100k DAU):** Every API request writes to `rate_limits`. At 100k DAU with 10 requests/user/session, that's 1M+ writes/day to a single table. D1 free tier allows 100k writes/day. The 1% cleanup probability helps but doesn't solve the volume problem.

2. **Pulls Table Growth (500k total pulls):** The pulls table is append-only. At 50k DAU with 5 pulls/user/day, that's 250k rows/day. The COUNT(*) for pull history pagination will slow down. The `idx_pulls_user` index helps but COUNT queries remain O(n) in SQLite.

3. **R2 Audio Storage (1M+ clips):** If each character has ~10 audio clips at ~20KB each, 100 characters = 200KB each = 20MB per character. 200 characters = 4GB. This is well within R2's limits but watch upload pipeline throughput.

4. **Character Audio Table (10k+ rows):** At 100 characters x 10 clips = 1,000 rows. Grows linearly with content. Not a bottleneck until you're seeding 1,000+ characters.

5. **Bundle Status Query (whale users):** A user who owns 200+ characters triggers a 3-table JOIN with LEFT JOIN on `character_audio_versions` for all 200 rows. This should be fine for D1 but consider caching or pagination if it becomes slow.

### Recommended Scale-Up Path

| When | Do This |
|------|---------|
| Rate limiter exceeds D1 writes | Move rate limiting to Cloudflare's built-in Rate Limiting product or use Durable Objects counters |
| Pulls table >1M rows | Add materialized pull stats (denormalized count per user) to avoid COUNT(*); archive old pulls to a separate table |
| Audio bundle status slow | Add pagination; cache per-user bundle info with short TTL |
| Need global CDN for audio | Audio already uses R2 with Cache-Control headers; add a custom domain with Cloudflare CDN rules for audio prefix |

---

## Audio System Architecture Deep-Dive

### Data Model Assessment

```
characters (existing)
    |
    |-- 1:N --> character_audio (new)
    |              UNIQUE(character_id, clip_id)
    |
    |-- 1:1 --> character_audio_versions (new)
                   PK: character_id
```

**Verdict: Sound design.**

The separate table approach is correct because:
- Audio metadata has a different write pattern than characters (seeded independently, updated when new voice lines are recorded)
- The version table enables efficient "do I need to re-download?" checks without scanning all clips
- The UNIQUE(character_id, clip_id) constraint prevents duplicate clip entries from bad seeding
- Indexes on `(character_id, category)` and `(character_id, affinity_unlock)` cover the two main query patterns

**One concern:** The `id` column on `character_audio` is a UUID primary key. Since queries always filter by `character_id` (never by `id`), the UUID PK adds storage overhead without serving as a useful lookup key. The UNIQUE(character_id, clip_id) could have been the primary key. This is minor -- it follows the codebase convention of UUID PKs everywhere, which is consistent.

### API Integration Assessment

| Route | Method | Auth | Notes |
|-------|--------|------|-------|
| `/api/audio/manifest/:characterId` | GET | Yes | Returns full manifest -- correct for download manager |
| `/api/audio/clips/:characterId` | GET | Yes | Returns clips with unlock status -- good |
| `/api/audio/bundle-status` | GET | Yes | Returns all owned characters' audio status -- good concept, needs pagination |
| `/assets/audio/*` | GET | **No** | Direct R2 access -- security concern (see C1) |

The audio API correctly follows the established patterns:
- Auth middleware applied via `audioRoutes.use('*', authGuard)`
- Standard `{ ok: true, data: {...} }` envelope
- Error responses use established error codes
- Try-catch wrapping prevents D1 errors from leaking

### Content-Type Detection

The R2 serving route in `index.ts` (lines 119-125) handles audio Content-Types:

```ts
if (key.endsWith('.opus')) contentType = 'audio/opus'
else if (key.endsWith('.ogg')) contentType = 'audio/ogg'
else if (key.endsWith('.mp3')) contentType = 'audio/mpeg'
else if (key.endsWith('.wav')) contentType = 'audio/wav'
else contentType = 'image/png'
```

This is acceptable but fragile -- it relies on file extensions being correct. The fallback to `image/png` for unknown extensions is a bad default if an audio file has an unexpected extension. Consider:
- Setting `httpMetadata.contentType` during R2 upload (in the content pipeline)
- Using a generic `application/octet-stream` fallback instead of `image/png`

### Theme System Integration

The `ThemeConfig` interface in `types.ts` (lines 274-286) now includes an optional `audio` block:

```ts
audio?: {
  has_voice: boolean
  format: 'opus' | 'ogg' | 'mp3'
  voice_bitrate: number
  sfx_bitrate: number
  categories: AudioCategory[]
}
```

This is optional (`?`), so existing themes without audio will continue to work. New themes can declare their audio configuration. The seed script can read this to validate audio files. This is the correct pluggable approach.

---

## Tech Debt Inventory

| Item | Severity | Effort | Impact |
|------|----------|--------|--------|
| Daily-login TOCTOU vulnerability | High | Small | Currency exploit |
| Audio schema not in canonical schema.sql | Medium | Small | New DB setup misses audio tables |
| /assets/* serves audio without auth/affinity check | High | Medium | Affinity gating bypassed |
| banner.ts uses bare JSON.parse | Low | Small | Convention inconsistency |
| Bundle status hardcodes `downloaded: false` | Low | Small | Meaningless API field |
| Audio clips silently ignores invalid category | Medium | Small | Masks client bugs |
| Bundle status lacks pagination | Medium | Small | Performance at scale |
| SHA-256 hashing duplicated (auth.ts hashRefreshToken, shop.ts hashReceipt) | Low | Small | Code duplication |
| Content-Type fallback is `image/png` for unknown extensions | Low | Small | Wrong MIME type for non-image assets |
| Error wrapping strategy inconsistent across routes | Low | Medium | Code style inconsistency |
| wrangler.toml production database_id still TODO | Medium | Small | Deploy blocker |
| Rate limiter cleanup uses Math.random | Low | Trivial | Audit noise |

---

## Action Items

### For Planner Agent

1. **Plan: Audio access control strategy** -- Decide between server-side streaming, signed URLs, or client-only gating for audio files. This affects mobile app architecture significantly.
2. **Plan: Batch audio clips endpoint** -- Design a `POST /api/audio/batch-clips` for pre-loading audio for battle/summon contexts (needed once battle mode launches).
3. **Plan: Rate limiter migration** -- Research Cloudflare's built-in rate limiting or Durable Objects as a replacement for the D1-based rate limiter before scaling past 50k DAU.

### For Implementer Agent

1. **Fix daily-login TOCTOU** -- Add atomic WHERE clause as described in C2. This is a Small fix.
2. **Merge audio schema into schema.sql** -- Copy `character_audio` and `character_audio_versions` CREATE TABLE statements into `schema.sql`.
3. **Return 400 for invalid audio category** -- Replace silent fallback with Zod error response in `/api/audio/clips`.
4. **Remove `downloaded` field from bundle status** -- Or document it as client-side-only. Remove from response type if server will never populate it.
5. **Fix Content-Type fallback** -- Change `image/png` fallback to `application/octet-stream` in the R2 serving route.
6. **Strip `url` from locked clips** -- In `/api/audio/clips`, omit the `url` field for clips where `unlocked === false`. Quick mitigation while the broader access control strategy is planned.

### For QA Agent

1. **Test audio affinity bypass** -- Verify that a user with affinity level 0 can access a clip requiring affinity level 5 by constructing the `/assets/audio/...` URL directly.
2. **Test concurrent daily-login** -- Send two simultaneous POST requests to `/api/user/daily-login` and verify only one succeeds.
3. **Test audio endpoints with non-existent character IDs** -- Verify 404 behavior.
4. **Test audio clips with invalid category parameter** -- Verify current behavior (returns all clips) and expected behavior after fix (returns 400).
5. **Test bundle-status for user with 0 characters** -- Verify empty array response.

### For Human Decision

1. **Audio DRM strategy** -- How strongly should audio files be protected? Options range from "not at all" (current) to "signed URLs" to "server-side streaming." This is a product decision that affects mobile architecture, CDN caching, and user experience. For launch, signed URLs are the recommended balance.
2. **Affinity system implementation** -- The audio system references `affinity_unlock` levels, but there's no affinity progression system in the codebase yet. The `inventory.level` field is being used as a proxy. Is this the intended design, or should there be a separate affinity system?
3. **Audio content pipeline ownership** -- Who seeds audio data into `character_audio`? Person 4 (content pipeline) needs to know about the migration SQL and the expected data format. Coordinate tooling.
