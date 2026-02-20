# Plan: Character Audio Asset System

> Created: 2026-02-14
> Status: completed
> Priority: P2 (medium)
> Estimated Size: L

## Summary

Add a complete audio asset pipeline for Zombie Gacha characters: data model for audio references, R2 storage and CDN delivery of audio files, API endpoints for audio manifests and on-demand download, and a content pipeline for generating/processing audio using AI tools. This turns characters from silent art cards into personality-rich entities with voice lines and SFX -- a proven engagement and attachment driver in gacha games.

## Research References

- `ops/research/character-audio-assets.md` -- audio types, format recommendations, cost tiers, legal considerations
- `ops/research/ai-voice-agents-for-games.md` -- AI voice platform comparisons (referenced but not read in full)

## Prerequisites

- Phases 0-4 complete (auth, pulls, inventory, banners, characters) -- **DONE**
- R2 bucket configured with `ART_BUCKET` binding -- **DONE** (already serves character art at `/assets/*`)
- Character data seeded with `voice_lines` field in `characters.json` -- **DONE** (4 text lines per character already exist)
- Mobile app character detail screen exists -- **assumed available from Agent 5 inventory work**

## Scope

### In Scope
- Audio asset type taxonomy (voice lines, combat SFX, UI sounds per character)
- Database schema for audio asset metadata (new `character_audio` table)
- R2 storage layout and file naming conventions for audio files
- Audio manifest API endpoints (per-character audio bundle metadata)
- Audio file serving via existing R2 `/assets/*` route with proper Content-Type
- Engine package types for audio data model
- Theme JSON schema extension for audio references
- Content pipeline specification: how to generate audio with AI tools, process into shipping format, and upload to R2
- Mobile download/caching strategy documentation

### Out of Scope
- Real-time AI voice generation (server-side TTS at request time) -- too expensive, too latency-sensitive
- Audio middleware integration (FMOD/Wwise) -- mobile app team decides this
- Actual audio file creation (that is Person 4's content pipeline work)
- Music/BGM system (not per-character)
- Localization/multi-language voice packs (future enhancement, architecture will support it)
- Voice pack IAP monetization (separate plan after base system works)
- Mobile app audio playback implementation (Agent 5 inventory/character detail)

## Implementation Steps

### Step 1: Define audio types and engine types

**Files to create/modify:**
- `packages/engine/src/types.ts` -- add audio-related types

**Details:**

Add the following types to `packages/engine/src/types.ts` after the existing domain types:

```ts
// ---------------------------------------------------------------------------
// Audio Asset Types
// ---------------------------------------------------------------------------

/** Categories of audio that a character can have */
export type AudioCategory =
  | 'voice_profile'    // Profile screen / menu voice lines
  | 'voice_combat'     // Battle voice lines (attack, hit, defeat, victory)
  | 'voice_summon'     // Gacha pull reveal voice lines
  | 'voice_affinity'   // Unlocked via affinity level progression
  | 'sfx_combat'       // Combat sound effects (weapon swings, skill casts)
  | 'sfx_ui'           // UI interaction sounds (select, level-up)

/** Individual audio clip metadata */
export interface AudioClip {
  /** Unique clip ID within the character (e.g., "summon_intro_01") */
  id: string
  /** Which category this clip belongs to */
  category: AudioCategory
  /** Human-readable label (e.g., "Summon Introduction") */
  label: string
  /** The text transcript of the voice line (null for SFX) */
  transcript: string | null
  /** R2 object key relative to assets root (e.g., "audio/zw-c-001/voice/summon_intro_01.opus") */
  asset_key: string
  /** File size in bytes (for download progress) */
  file_size: number
  /** Duration in milliseconds */
  duration_ms: number
  /** Minimum affinity level required to hear/view this clip (0 = always available) */
  affinity_unlock: number
}

/** Per-character audio manifest -- everything the client needs to know about a character's audio */
export interface CharacterAudioManifest {
  character_id: string
  /** Total count of audio clips */
  clip_count: number
  /** Total download size of all clips in bytes */
  total_size: number
  /** Version hash for cache invalidation (changes when any clip is added/updated) */
  version: string
  /** Grouped clips by category */
  clips: AudioClip[]
}
```

These types define the full audio data model. Key design decisions:
- `AudioCategory` uses a flat union rather than nested hierarchy -- simpler to query and filter
- `affinity_unlock` ties into the existing affinity system from `characters.json` (Level 8 unlocks voice line set per the theme data)
- `asset_key` is the R2 path, not a full URL -- the client constructs the URL from the known base
- `version` enables efficient cache invalidation without checking every file

### Step 2: Add API types for audio endpoints

**Files to create/modify:**
- `packages/engine/src/api-types.ts` -- add audio request/response types

**Details:**

Add at the end of `api-types.ts`, before the closing comments:

```ts
// ---------------------------------------------------------------------------
// Audio
// ---------------------------------------------------------------------------

import type { AudioClip, AudioCategory, CharacterAudioManifest } from './types'

export interface GetCharacterAudioManifestResponse {
  manifest: CharacterAudioManifest
}

export interface GetCharacterAudioClipsParams {
  /** Filter by category */
  category?: AudioCategory
}

export interface GetCharacterAudioClipsResponse {
  character_id: string
  clips: (AudioClip & {
    /** Full URL to download this clip */
    url: string
    /** Whether the user has unlocked this clip (based on affinity) */
    unlocked: boolean
  })[]
}

export interface GetAudioBundleStatusResponse {
  /** Characters the user owns, with their audio download status */
  characters: {
    character_id: string
    character_name: string
    clip_count: number
    total_size: number
    version: string
    /** Whether the client has reported downloading this version */
    downloaded: boolean
  }[]
}
```

Update the `@flow` annotations at the top of `api-types.ts` to include:
```
@flow audio-manifest
@flow audio-clips
@flow audio-bundle-status
```

### Step 3: Create database migration for audio metadata

**Files to create/modify:**
- `worker/src/db/migration-audio.sql` -- new migration file

**Details:**

```sql
-- Character Audio Clips
-- Stores metadata for every audio file associated with a character.
-- Actual audio files live in R2 at the path specified by asset_key.
-- This table is seeded from theme audio manifests by the content pipeline.
CREATE TABLE IF NOT EXISTS character_audio (
  id TEXT PRIMARY KEY,
  character_id TEXT NOT NULL REFERENCES characters(id),
  clip_id TEXT NOT NULL,            -- e.g., "summon_intro_01"
  category TEXT NOT NULL CHECK (category IN (
    'voice_profile', 'voice_combat', 'voice_summon',
    'voice_affinity', 'sfx_combat', 'sfx_ui'
  )),
  label TEXT NOT NULL,              -- human-readable name
  transcript TEXT,                  -- text of voice line (NULL for SFX)
  asset_key TEXT NOT NULL,          -- R2 path: "audio/zw-c-001/voice/summon_intro_01.opus"
  file_size INTEGER NOT NULL,       -- bytes
  duration_ms INTEGER NOT NULL,     -- milliseconds
  affinity_unlock INTEGER DEFAULT 0, -- min affinity level to access (0 = always)
  created_at TEXT DEFAULT (datetime('now')),
  UNIQUE(character_id, clip_id)
);

-- Audio manifest versions -- one row per character, updated when audio changes.
-- Clients use this to know if they need to re-download a character's audio pack.
CREATE TABLE IF NOT EXISTS character_audio_versions (
  character_id TEXT PRIMARY KEY REFERENCES characters(id),
  clip_count INTEGER NOT NULL DEFAULT 0,
  total_size INTEGER NOT NULL DEFAULT 0,  -- sum of all clip file_size
  version TEXT NOT NULL,                   -- SHA-256 hash of clip metadata
  updated_at TEXT DEFAULT (datetime('now'))
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_character_audio_char ON character_audio(character_id, category);
CREATE INDEX IF NOT EXISTS idx_character_audio_affinity ON character_audio(character_id, affinity_unlock);
```

Key schema decisions:
- **Separate `character_audio` table** rather than cramming into the `characters` table -- audio metadata is structured, queryable, and per-clip rather than per-character
- **`character_audio_versions`** acts as a lightweight manifest cache so the client can check "do I need to update?" with a single row per character instead of scanning all clips
- **`UNIQUE(character_id, clip_id)`** prevents duplicate clips during re-seeding
- **`affinity_unlock`** is indexed because the API will filter clips by the user's affinity level

### Step 4: Add audio engine helpers (pure functions)

**Files to create/modify:**
- `packages/engine/src/audio.ts` -- new file with pure audio helpers

**Details:**

```ts
/**
 * Audio asset helpers -- pure functions for audio manifest logic.
 *
 * No I/O. These compute what clips are available to a user based on
 * their affinity level and ownership status.
 *
 * @flow audio-manifest
 * @flow audio-clips
 */

import type { AudioClip, AudioCategory } from './types'

/** Filter clips to only those the user has unlocked based on affinity level */
export function filterUnlockedClips(
  clips: AudioClip[],
  affinityLevel: number,
): AudioClip[] {
  return clips.filter((clip) => clip.affinity_unlock <= affinityLevel)
}

/** Filter clips by category */
export function filterClipsByCategory(
  clips: AudioClip[],
  category: AudioCategory,
): AudioClip[] {
  return clips.filter((clip) => clip.category === category)
}

/** Calculate total download size for a set of clips */
export function calculateBundleSize(clips: AudioClip[]): number {
  return clips.reduce((sum, clip) => sum + clip.file_size, 0)
}

/**
 * Determine which audio categories are relevant for a given game context.
 * Used by the mobile app to pre-load only the clips needed for the current screen.
 */
export function getCategoriesForContext(
  context: 'profile' | 'battle' | 'summon' | 'collection',
): AudioCategory[] {
  switch (context) {
    case 'profile':
      return ['voice_profile', 'voice_affinity', 'sfx_ui']
    case 'battle':
      return ['voice_combat', 'sfx_combat']
    case 'summon':
      return ['voice_summon', 'sfx_ui']
    case 'collection':
      return ['voice_profile', 'sfx_ui']
  }
}

/** Audio clip IDs that should be pre-loaded during gacha pull animation */
export const SUMMON_PRELOAD_CATEGORIES: AudioCategory[] = ['voice_summon']

/** Audio clip IDs that must be pre-loaded before battle starts (no latency tolerance) */
export const BATTLE_PRELOAD_CATEGORIES: AudioCategory[] = ['voice_combat', 'sfx_combat']
```

Update `packages/engine/src/index.ts` barrel export to include:
```ts
export * from './audio'
```

### Step 5: Create audio API routes

**Files to create/modify:**
- `worker/src/routes/audio.ts` -- new route file
- `worker/src/index.ts` -- mount the new route

**Details:**

Create `worker/src/routes/audio.ts`:

```ts
/**
 * Audio routes -- serve character audio manifests and clip metadata.
 *
 * GET /manifest/:characterId  -- Full audio manifest for a character
 * GET /clips/:characterId     -- Audio clips with unlock status (filterable by category)
 * GET /bundle-status          -- All owned characters' audio download status
 *
 * Audio files themselves are served via the existing /assets/* R2 route in index.ts.
 * These routes only serve metadata -- the client uses the metadata to know what to download.
 *
 * @flow audio-manifest
 * @flow audio-clips
 * @flow audio-bundle-status
 */

import { Hono } from 'hono'
import type { Env, Variables } from '../index'
import type { AudioClip, AudioCategory } from '@zombie-gacha/engine'
import { authGuard } from '../middleware/auth'
import { query, queryOne } from '../lib/db'

export const audioRoutes = new Hono<{ Bindings: Env; Variables: Variables }>()

audioRoutes.use('*', authGuard)

const VALID_CATEGORIES = new Set<string>([
  'voice_profile', 'voice_combat', 'voice_summon',
  'voice_affinity', 'sfx_combat', 'sfx_ui',
])

/**
 * GET /manifest/:characterId
 * Returns the audio manifest for a single character.
 * No affinity filtering -- just raw metadata for the client's download manager.
 */
audioRoutes.get('/manifest/:characterId', async (c) => {
  const characterId = c.req.param('characterId')
  const db = c.env.DB

  try {
    // Check character exists
    const version = await queryOne<{ character_id: string; clip_count: number; total_size: number; version: string }>(
      db,
      'SELECT character_id, clip_count, total_size, version FROM character_audio_versions WHERE character_id = ?',
      [characterId],
    )

    if (!version) {
      return c.json({
        ok: true,
        data: {
          manifest: {
            character_id: characterId,
            clip_count: 0,
            total_size: 0,
            version: '',
            clips: [],
          },
        },
      })
    }

    const clips = await query<AudioClip>(
      db,
      `SELECT clip_id as id, category, label, transcript, asset_key, file_size, duration_ms, affinity_unlock
       FROM character_audio
       WHERE character_id = ?
       ORDER BY category, clip_id`,
      [characterId],
    )

    return c.json({
      ok: true,
      data: {
        manifest: {
          character_id: characterId,
          clip_count: version.clip_count,
          total_size: version.total_size,
          version: version.version,
          clips,
        },
      },
    })
  } catch (err) {
    console.error('Error fetching audio manifest:', err)
    return c.json({
      ok: false,
      error: { code: 'INTERNAL_ERROR', message: 'Failed to fetch audio manifest' },
    }, 500)
  }
})

/**
 * GET /clips/:characterId?category=voice_combat
 * Returns audio clips with unlock status based on user's affinity level.
 * Optional category filter.
 */
audioRoutes.get('/clips/:characterId', async (c) => {
  const characterId = c.req.param('characterId')
  const userId = c.get('userId')
  const db = c.env.DB

  const rawCategory = c.req.query('category')
  const category = rawCategory && VALID_CATEGORIES.has(rawCategory) ? rawCategory : undefined

  try {
    // Get user's affinity level for this character (from inventory level field)
    const inventoryRow = await queryOne<{ level: number }>(
      db,
      'SELECT level FROM inventory WHERE user_id = ? AND character_id = ?',
      [userId, characterId],
    )
    const affinityLevel = inventoryRow?.level ?? 0

    // Build query with optional category filter
    const conditions = ['ca.character_id = ?']
    const params: unknown[] = [characterId]

    if (category) {
      conditions.push('ca.category = ?')
      params.push(category)
    }

    const clips = await query<AudioClip & { affinity_unlock: number }>(
      db,
      `SELECT ca.clip_id as id, ca.category, ca.label, ca.transcript,
              ca.asset_key, ca.file_size, ca.duration_ms, ca.affinity_unlock
       FROM character_audio ca
       WHERE ${conditions.join(' AND ')}
       ORDER BY ca.category, ca.affinity_unlock, ca.clip_id`,
      params,
    )

    // Build base URL for audio assets
    // In production this would be the CDN URL; in dev it's the worker URL
    const baseUrl = new URL(c.req.url).origin

    return c.json({
      ok: true,
      data: {
        character_id: characterId,
        clips: clips.map((clip) => ({
          ...clip,
          url: `${baseUrl}/assets/${clip.asset_key}`,
          unlocked: clip.affinity_unlock <= affinityLevel,
        })),
      },
    })
  } catch (err) {
    console.error('Error fetching audio clips:', err)
    return c.json({
      ok: false,
      error: { code: 'INTERNAL_ERROR', message: 'Failed to fetch audio clips' },
    }, 500)
  }
})

/**
 * GET /bundle-status
 * Returns audio download status for all characters the user owns.
 * Used by the mobile app's download manager to show "X of Y characters have audio".
 */
audioRoutes.get('/bundle-status', async (c) => {
  const userId = c.get('userId')
  const db = c.env.DB

  try {
    const characters = await query<{
      character_id: string
      character_name: string
      clip_count: number
      total_size: number
      version: string
    }>(
      db,
      `SELECT i.character_id, c.name as character_name,
              COALESCE(av.clip_count, 0) as clip_count,
              COALESCE(av.total_size, 0) as total_size,
              COALESCE(av.version, '') as version
       FROM inventory i
       JOIN characters c ON i.character_id = c.id
       LEFT JOIN character_audio_versions av ON i.character_id = av.character_id
       WHERE i.user_id = ?
       ORDER BY c.name`,
      [userId],
    )

    return c.json({
      ok: true,
      data: {
        characters: characters.map((ch) => ({
          ...ch,
          // Client tracks download status locally; server just provides version for comparison
          downloaded: false,
        })),
      },
    })
  } catch (err) {
    console.error('Error fetching audio bundle status:', err)
    return c.json({
      ok: false,
      error: { code: 'INTERNAL_ERROR', message: 'Failed to fetch audio bundle status' },
    }, 500)
  }
})
```

Mount in `worker/src/index.ts`:

```ts
import { audioRoutes } from './routes/audio'
// ...
app.route('/api/audio', audioRoutes)
```

### Step 6: Update the R2 asset serving route for audio Content-Types

**Files to create/modify:**
- `worker/src/index.ts` -- update the `/assets/*` handler

**Details:**

The existing `/assets/*` route already serves from R2 and returns proper Content-Type from `httpMetadata`. However, it defaults to `image/png`. Update the fallback to detect audio files:

```ts
app.get('/assets/*', async (c) => {
  const key = c.req.path.slice(1) // strip leading "/"
  const object = await c.env.ART_BUCKET.get(key)
  if (!object) {
    return c.notFound()
  }
  const headers = new Headers()

  // Determine Content-Type: prefer R2 metadata, fall back based on extension
  let contentType = object.httpMetadata?.contentType
  if (!contentType) {
    if (key.endsWith('.opus')) contentType = 'audio/opus'
    else if (key.endsWith('.ogg')) contentType = 'audio/ogg'
    else if (key.endsWith('.mp3')) contentType = 'audio/mpeg'
    else if (key.endsWith('.wav')) contentType = 'audio/wav'
    else contentType = 'image/png'
  }

  headers.set('Content-Type', contentType)
  // Audio files are immutable (content-addressed by version hash) -- cache aggressively
  const isAudio = key.startsWith('assets/audio/')
  headers.set('Cache-Control', isAudio ? 'public, max-age=31536000, immutable' : 'public, max-age=86400')
  // Allow range requests for audio streaming
  if (isAudio) {
    headers.set('Accept-Ranges', 'bytes')
  }
  return new Response(object.body, { headers })
})
```

Key points:
- Opus files get `audio/opus` Content-Type
- Audio assets get 1-year cache (immutable) because they are versioned via the manifest
- `Accept-Ranges: bytes` enables partial content requests for streaming playback

### Step 7: Define R2 storage layout and file naming conventions

**No code changes** -- this is a specification for the content pipeline (Person 4).

**R2 bucket layout:**

```
assets/
  characters/                    # existing character art
    zw-c-001_rotlyn.png
    zw-c-001_rotlyn_alt.png
  audio/                         # NEW: character audio files
    zw-c-001/                    # one directory per character ID
      voice/                     # voice lines (Opus format)
        summon_intro_01.opus
        battle_attack_01.opus
        battle_attack_02.opus
        battle_hit_01.opus
        battle_defeat_01.opus
        battle_victory_01.opus
        profile_hello_01.opus
        profile_idle_01.opus
        profile_idle_02.opus
        affinity_05_01.opus      # unlocks at affinity level 5
        affinity_08_01.opus      # unlocks at affinity level 8
      sfx/                       # sound effects (Opus format)
        weapon_swing_01.opus
        weapon_impact_01.opus
        skill_cast_01.opus
        select_01.opus
    zw-c-002/
      voice/
        ...
      sfx/
        ...
  audio/shared/                  # shared SFX not tied to a specific character
    ui/
      button_tap.opus
      level_up.opus
      rarity_reveal_common.opus
      rarity_reveal_legendary.opus
      rarity_reveal_mythic.opus
    pull/
      pull_animation_loop.opus
      pull_reveal_sting.opus
```

**File naming convention:**
- `{category}_{subcategory}_{variation_number}.opus`
- Category matches AudioCategory prefix: `summon_`, `battle_`, `profile_`, `affinity_`
- Subcategory is specific to the line type: `intro`, `attack`, `hit`, `defeat`, `victory`, `hello`, `idle`
- Variation number is zero-padded 2 digits: `01`, `02`, `03`
- All audio shipped as Opus codec, `.opus` extension
- Mono, 48 kbps for voice lines; 64 kbps for SFX with wider frequency content

**Size budget (per character, single language):**
- 10-15 voice clips at ~3s average, 48kbps Opus = ~18 KB each = ~180-270 KB voice
- 5-8 SFX clips at ~1s average, 64kbps = ~8 KB each = ~40-64 KB SFX
- **Total per character: ~220-340 KB** (well within mobile budget)
- 20 characters at launch: ~4.5-6.8 MB total audio (trivial for on-demand download)

### Step 8: Extend theme JSON schema for audio definitions

**Files to create/modify:**
- `packages/engine/src/types.ts` -- add `AudioDefinition` to ThemeConfig
- Theme JSON documentation (this plan serves as spec)

**Details:**

Add to `types.ts` inside the `ThemeConfig` interface:

```ts
/** Audio configuration for the theme */
audio?: {
  /** Whether this theme has character voice lines */
  has_voice: boolean
  /** Default audio format */
  format: 'opus' | 'ogg' | 'mp3'
  /** Default bitrate for voice lines in kbps */
  voice_bitrate: number
  /** Default bitrate for SFX in kbps */
  sfx_bitrate: number
  /** Audio categories available in this theme */
  categories: AudioCategory[]
}
```

**Extend `characters.json` per-character entry** (content pipeline specification):

The existing `voice_lines` field in `characters.json` already has text transcripts for 4 voice line types (`summon`, `battle_start`, `victory`, `affinity_5`). Extend this to be the source of truth for audio clip definitions:

```jsonc
{
  "id": "zw-c-001",
  "name": "Rotlyn",
  // ... existing fields ...
  "voice_lines": {
    "summon": "You need someone hit? I'm your girl.",
    "battle_start": "Finally. My fists were getting restless.",
    "victory": "Still undefeated. Even death can't change that.",
    "affinity_5": "You're the first person who stuck around after seeing what I am."
  },
  "audio_clips": [
    {
      "clip_id": "summon_intro_01",
      "category": "voice_summon",
      "label": "Summon Introduction",
      "transcript": "You need someone hit? I'm your girl.",
      "file": "voice/summon_intro_01.opus",
      "affinity_unlock": 0
    },
    {
      "clip_id": "battle_attack_01",
      "category": "voice_combat",
      "label": "Attack",
      "transcript": null,
      "file": "voice/battle_attack_01.opus",
      "affinity_unlock": 0
    },
    {
      "clip_id": "battle_start_01",
      "category": "voice_combat",
      "label": "Battle Start",
      "transcript": "Finally. My fists were getting restless.",
      "file": "voice/battle_start_01.opus",
      "affinity_unlock": 0
    },
    {
      "clip_id": "battle_victory_01",
      "category": "voice_combat",
      "label": "Victory",
      "transcript": "Still undefeated. Even death can't change that.",
      "file": "voice/battle_victory_01.opus",
      "affinity_unlock": 0
    },
    {
      "clip_id": "affinity_05_01",
      "category": "voice_affinity",
      "label": "Affinity Level 5",
      "transcript": "You're the first person who stuck around after seeing what I am.",
      "file": "voice/affinity_05_01.opus",
      "affinity_unlock": 5
    },
    {
      "clip_id": "weapon_swing_01",
      "category": "sfx_combat",
      "label": "Weapon Swing",
      "transcript": null,
      "file": "sfx/weapon_swing_01.opus",
      "affinity_unlock": 0
    }
  ]
}
```

The existing `voice_lines` field stays for backward compatibility (text-only display). The new `audio_clips` array adds the actual audio file references. The seed script reads `audio_clips` and populates the `character_audio` table.

### Step 9: Create audio seed script extension

**Files to create/modify:**
- `tools/seed-audio.ts` -- new script (owned by Person 4, documented here as spec)

**Details:**

This is a specification for Person 4's content pipeline. The seed script should:

1. Read `characters.json` for each theme
2. For each character with an `audio_clips` array:
   a. For each clip entry, verify the audio file exists in `themes/{theme}/audio/{character_id}/{clip.file}`
   b. Read file size using `fs.stat()`
   c. Read duration using ffprobe or a lightweight Opus header parser
   d. Insert into `character_audio` table
3. After all clips for a character are inserted:
   a. Calculate `clip_count` and `total_size`
   b. Compute `version` as SHA-256 of concatenated `clip_id + file_size + duration_ms` for all clips
   c. Upsert into `character_audio_versions`
4. Upload audio files to R2 at `audio/{character_id}/{clip.file}` with correct `Content-Type: audio/opus` metadata

**R2 upload command pattern** (extends existing `tools/upload-assets.ts`):

```bash
# Upload a character's audio directory to R2
wrangler r2 object put zombie-gacha-assets/assets/audio/zw-c-001/voice/summon_intro_01.opus \
  --file=themes/zombie-waifus/audio/zw-c-001/voice/summon_intro_01.opus \
  --content-type=audio/opus
```

### Step 10: Define the AI audio generation pipeline

**No code changes** -- this is a production process specification for Person 4.

**Recommended approach: B-Tier (Indie+) from research**

Budget: ~$1K-5K for 20 characters at launch.

**Voice line generation workflow:**

1. **Script preparation:**
   - Each character already has personality traits, backstory, and 4 text voice lines in `characters.json`
   - Expand to 10-15 lines per character using this template:

   | Clip ID | Category | Line Type | Example |
   |---------|----------|-----------|---------|
   | `summon_intro_01` | voice_summon | First acquisition | "You need someone hit? I'm your girl." |
   | `battle_attack_01` | voice_combat | Attack grunt | Short vocalization, no words |
   | `battle_attack_02` | voice_combat | Attack shout | Character-specific battle cry |
   | `battle_hit_01` | voice_combat | Taking damage | Pain reaction |
   | `battle_defeat_01` | voice_combat | Defeated | "No... not yet..." |
   | `battle_victory_01` | voice_combat | Victory | "Still undefeated." |
   | `battle_start_01` | voice_combat | Battle begins | "Finally. My fists were getting restless." |
   | `profile_hello_01` | voice_profile | Menu greeting | "Hey, Summoner." |
   | `profile_idle_01` | voice_profile | Idle chatter 1 | Personality-revealing line |
   | `profile_idle_02` | voice_profile | Idle chatter 2 | Different personality angle |
   | `affinity_05_01` | voice_affinity | Affinity Lv5 | Deeper connection line |
   | `affinity_08_01` | voice_affinity | Affinity Lv8 | Intimate/vulnerable line |

2. **AI voice generation (ElevenLabs recommended):**
   - Cost: $5-22/month (Starter or Creator plan)
   - Use pre-made synthetic voices (no real-person likeness risk)
   - Assign one unique voice per character -- vary age, tone, accent
   - Generate 3 takes per line, manually select the best
   - Use emotion tags/style settings to match character personality
   - Export as WAV (source), then batch-convert to Opus

3. **SFX generation:**
   - Combat SFX: Use ElevenLabs Sound Effects or OptimizerAI ($10/mo)
   - Text prompts: "sword swing woosh", "ice magic cast crackling", "fist impact meaty punch"
   - UI SFX: Source from SONNISS GameAudioGDC free library or sfxr.me for stylized sounds
   - Apply per-character filtering (heavier sounds for tanks, sharper for DPS)

4. **Audio processing pipeline (using ffmpeg):**

   ```bash
   # Convert WAV source to Opus for shipping
   # Voice lines: mono, 48kbps, 22050 Hz sample rate
   ffmpeg -i input.wav -c:a libopus -b:a 48k -ac 1 -ar 22050 -application voip output.opus

   # SFX: mono, 64kbps, 44100 Hz (preserve transients)
   ffmpeg -i input.wav -c:a libopus -b:a 64k -ac 1 -ar 44100 -application audio output.opus

   # Batch convert all WAV files in a character directory
   for f in *.wav; do
     ffmpeg -i "$f" -c:a libopus -b:a 48k -ac 1 -ar 22050 -application voip "${f%.wav}.opus"
   done
   ```

5. **Quality checklist per character:**
   - [ ] All clips play without artifacts
   - [ ] Volume normalized across all clips (use ffmpeg loudnorm filter)
   - [ ] No clipping or distortion
   - [ ] Duration under 5s for combat lines, under 10s for profile lines
   - [ ] File size within budget (under 25 KB per voice clip, under 15 KB per SFX clip)
   - [ ] Transcript matches audio content
   - [ ] Character voice is consistent across all clips
   - [ ] Emotion/tone matches the line context

**Legal compliance checklist:**
- [ ] Using platform-provided synthetic voices (no real-person likeness)
- [ ] Commercial license active for AI voice platform
- [ ] No AI voice cloning of real people
- [ ] AI tool, model version, and settings documented per character
- [ ] All SFX properly licensed (check per-file CC licenses from Freesound)

### Step 11: Update character detail route to include audio summary

**Files to create/modify:**
- `worker/src/routes/character.ts` -- add audio clip count to character detail

**Details:**

In the `GET /:id` handler, add a LEFT JOIN to `character_audio_versions` to include a summary:

```ts
const character = await queryOne<Character & {
  owned: number;
  quantity: number;
  audio_clip_count: number;
  audio_total_size: number;
  audio_version: string | null;
}>(
  db,
  `SELECT c.*,
          CASE WHEN i.id IS NOT NULL THEN 1 ELSE 0 END as owned,
          COALESCE(i.quantity, 0) as quantity,
          COALESCE(av.clip_count, 0) as audio_clip_count,
          COALESCE(av.total_size, 0) as audio_total_size,
          av.version as audio_version
   FROM characters c
   LEFT JOIN inventory i ON c.id = i.character_id AND i.user_id = ?
   LEFT JOIN character_audio_versions av ON c.id = av.character_id
   WHERE c.id = ?`,
  [userId, id],
)
```

And include in the response:
```ts
return c.json({
  ok: true,
  data: {
    character: {
      ...character,
      owned: character.owned === 1,
      audio: {
        clip_count: character.audio_clip_count,
        total_size: character.audio_total_size,
        version: character.audio_version,
      },
    },
  },
})
```

Update `GetCharacterDetailResponse` in `api-types.ts`:
```ts
export interface GetCharacterDetailResponse {
  character: Character & {
    owned: boolean
    quantity: number
    audio?: {
      clip_count: number
      total_size: number
      version: string | null
    }
  }
}
```

### Step 12: Add Zod validation for audio query params

**Files to create/modify:**
- `worker/src/lib/validation.ts` -- add audio-related validation

**Details:**

```ts
// ---------------------------------------------------------------------------
// Zod schemas -- audio
// ---------------------------------------------------------------------------

export const AudioCategorySchema = z.enum([
  'voice_profile', 'voice_combat', 'voice_summon',
  'voice_affinity', 'sfx_combat', 'sfx_ui',
])
```

This is lightweight since audio routes primarily use query params validated inline (same pattern as character routes), but having the enum in Zod allows future use in request body validation if audio management endpoints are added.

## Database Changes

### New Tables

| Table | Purpose | Rows (at launch, 20 chars) |
|-------|---------|---------------------------|
| `character_audio` | Per-clip metadata (one row per audio file) | ~200-300 rows |
| `character_audio_versions` | Per-character manifest cache | 20 rows |

### New Indexes

| Index | Table | Columns | Purpose |
|-------|-------|---------|---------|
| `idx_character_audio_char` | character_audio | (character_id, category) | Fast clip lookup by character + category filter |
| `idx_character_audio_affinity` | character_audio | (character_id, affinity_unlock) | Fast unlocked clip filtering |

### No Changes to Existing Tables

The existing `characters` table is NOT modified. Audio data lives in its own table with a foreign key reference. This avoids schema migration risk for the core table.

## API Changes

### New Endpoints

| Method | Path | Auth | Purpose |
|--------|------|------|---------|
| GET | `/api/audio/manifest/:characterId` | Yes | Full audio manifest for one character |
| GET | `/api/audio/clips/:characterId` | Yes | Audio clips with unlock status, filterable by category |
| GET | `/api/audio/bundle-status` | Yes | All owned characters' audio download status |

### Modified Endpoints

| Method | Path | Change |
|--------|------|--------|
| GET | `/api/characters/:id` | Add optional `audio` field with clip_count, total_size, version |
| GET | `/assets/*` | Add audio Content-Type detection (opus, ogg, mp3) and aggressive caching |

### Request/Response Shapes

**GET /api/audio/manifest/:characterId**
```json
{
  "ok": true,
  "data": {
    "manifest": {
      "character_id": "zw-c-001",
      "clip_count": 12,
      "total_size": 245760,
      "version": "a1b2c3d4...",
      "clips": [
        {
          "id": "summon_intro_01",
          "category": "voice_summon",
          "label": "Summon Introduction",
          "transcript": "You need someone hit? I'm your girl.",
          "asset_key": "audio/zw-c-001/voice/summon_intro_01.opus",
          "file_size": 18432,
          "duration_ms": 2800,
          "affinity_unlock": 0
        }
      ]
    }
  }
}
```

**GET /api/audio/clips/:characterId?category=voice_combat**
```json
{
  "ok": true,
  "data": {
    "character_id": "zw-c-001",
    "clips": [
      {
        "id": "battle_attack_01",
        "category": "voice_combat",
        "label": "Attack",
        "transcript": null,
        "asset_key": "audio/zw-c-001/voice/battle_attack_01.opus",
        "file_size": 12288,
        "duration_ms": 1200,
        "affinity_unlock": 0,
        "url": "https://api.zombiegacha.com/assets/audio/zw-c-001/voice/battle_attack_01.opus",
        "unlocked": true
      }
    ]
  }
}
```

## Engine Package Changes

### New File: `packages/engine/src/audio.ts`

| Function | Signature | Purpose |
|----------|-----------|---------|
| `filterUnlockedClips` | `(clips: AudioClip[], affinityLevel: number) => AudioClip[]` | Filter to clips the user has unlocked |
| `filterClipsByCategory` | `(clips: AudioClip[], category: AudioCategory) => AudioClip[]` | Filter clips by type |
| `calculateBundleSize` | `(clips: AudioClip[]) => number` | Sum file sizes for download estimation |
| `getCategoriesForContext` | `(context: 'profile' \| 'battle' \| 'summon' \| 'collection') => AudioCategory[]` | Map game screen to relevant audio types |

### New Types in `packages/engine/src/types.ts`

| Type | Kind | Purpose |
|------|------|---------|
| `AudioCategory` | Union | The 6 audio categories |
| `AudioClip` | Interface | Single audio file metadata |
| `CharacterAudioManifest` | Interface | Per-character audio bundle metadata |

### New Types in `packages/engine/src/api-types.ts`

| Type | Kind | Purpose |
|------|------|---------|
| `GetCharacterAudioManifestResponse` | Interface | Manifest endpoint response |
| `GetCharacterAudioClipsResponse` | Interface | Clips endpoint response |
| `GetAudioBundleStatusResponse` | Interface | Bundle status endpoint response |

## Security Considerations

1. **No new attack surfaces for currency/pulls** -- audio is read-only data, no mutations to game state.

2. **Auth required on all audio endpoints** -- prevents scraping entire audio library. The existing `authGuard` middleware is used.

3. **R2 asset serving is read-only** -- the `/assets/*` route only calls `ART_BUCKET.get()`, never `put()` or `delete()`. Audio files follow the same pattern.

4. **Affinity-gated clips** -- the API filters clip URLs based on the user's actual affinity level from the database. The clips still exist in R2 (someone could guess the path), but:
   - R2 paths are not predictable without the manifest
   - Unlocking a few voice lines early has zero economic impact
   - If this becomes a concern, use signed R2 URLs (future enhancement, not needed at launch)

5. **Cache headers** -- audio files are served with `immutable` cache headers. If a clip needs replacement, a new `version` hash in the manifest triggers re-download under a new path.

6. **No user input stored** -- audio routes are all GET endpoints reading server-seeded data. No Zod validation needed on request bodies (only query params, validated inline).

7. **Error handling** -- all routes catch errors and return generic `INTERNAL_ERROR`, following the existing pattern. No D1 error details leak.

## Testing Strategy

### Engine Tests (`packages/engine/src/__tests__/audio.test.ts`)

```ts
describe('filterUnlockedClips', () => {
  it('returns all clips when affinity is max level')
  it('filters out clips above current affinity level')
  it('returns empty array when no clips unlock at level 0')
  it('handles empty clips array')
})

describe('filterClipsByCategory', () => {
  it('filters to only the requested category')
  it('returns empty when no clips match')
})

describe('calculateBundleSize', () => {
  it('sums file sizes correctly')
  it('returns 0 for empty array')
})

describe('getCategoriesForContext', () => {
  it('returns combat categories for battle context')
  it('returns summon categories for summon context')
  it('returns profile categories for profile context')
})
```

### Worker Tests (`worker/src/__tests__/audio.test.ts`)

```ts
describe('GET /api/audio/manifest/:characterId', () => {
  it('returns manifest for character with audio')
  it('returns empty manifest for character without audio')
  it('requires authentication')
})

describe('GET /api/audio/clips/:characterId', () => {
  it('returns all clips with unlock status')
  it('filters by category query param')
  it('marks clips as unlocked based on user affinity level')
  it('marks clips as locked when affinity is too low')
  it('requires authentication')
})

describe('GET /api/audio/bundle-status', () => {
  it('returns audio status for all owned characters')
  it('returns empty list for user with no characters')
  it('requires authentication')
})

describe('GET /assets/audio/*', () => {
  it('returns audio file with correct Content-Type for .opus')
  it('returns audio file with correct Content-Type for .ogg')
  it('returns 404 for non-existent audio file')
  it('sets immutable cache headers for audio files')
})
```

### Edge Cases

- Character exists but has zero audio clips (returns empty manifest)
- Character has audio but user does not own them (clips endpoint still works -- showing codex)
- User's affinity level is exactly at the unlock threshold (should unlock)
- Very large manifests (character with 50+ clips) -- pagination not needed at this scale
- Concurrent requests for same manifest (R2 caching handles this)

## Integration Points

### Mobile App (`apps/mobile/`)

The mobile app needs to:

1. **Character detail screen** -- show audio clip count badge, play button for unlocked voice lines
2. **Download manager** -- use `/api/audio/bundle-status` to show download progress, use `/api/audio/manifest/:id` to get file list, download from `/assets/audio/*` URLs
3. **Battle system** -- pre-load `voice_combat` and `sfx_combat` clips before battle starts using `BATTLE_PRELOAD_CATEGORIES` from engine
4. **Pull animation** -- play `voice_summon` clip during character reveal using `SUMMON_PRELOAD_CATEGORIES` from engine
5. **Profile screen** -- play `voice_profile` clips on idle, play `voice_affinity` clips when affinity milestones are reached
6. **Audio caching** -- store downloaded Opus files in device cache, check manifest `version` to invalidate

**API contract additions to `packages/engine/src/api-types.ts` affect mobile directly.** Person 3 (mobile) needs to update the API client to handle the new response shapes.

### Content Pipeline (`themes/`, `tools/`)

Person 4 needs to:
1. Generate audio files following the naming convention in Step 7
2. Add `audio_clips` arrays to `characters.json` entries
3. Run the audio seed script to populate D1
4. Upload audio files to R2

### Theme System

The `audio` field added to `ThemeConfig` allows themes to declare whether they support voice lines. A theme with `has_voice: false` means the mobile app should not show audio-related UI for that theme's characters.

## Risks & Open Questions

1. **Opus codec support on React Native** -- Opus is the recommended format, but React Native's default audio player may not support it natively. The mobile team needs to confirm Opus playback support or use a library like `expo-av` (which supports Opus on both platforms as of SDK 51+). If Opus is not supported, fall back to OGG Vorbis.

2. **R2 egress for audio** -- Cloudflare R2 has zero egress fees, which is perfect. However, if audio files are served through a custom domain (Workers route), they do consume Workers request limits. At scale, consider using R2 public access or a custom domain with caching to reduce Workers invocations.

3. **Audio file size estimation needs validation** -- the ~220-340 KB per character estimate assumes 10-15 clips at 48 kbps Opus. Actual sizes depend on generation quality and silence trimming. Person 4 should generate a few sample clips and measure before committing to the budget.

4. **Affinity level as unlock gate** -- the current schema uses `inventory.level` as the affinity proxy. If the affinity system becomes more complex (separate XP, multiple affinity tracks), the unlock check in the audio clips route will need updating. For now, `inventory.level` is sufficient.

5. **When to generate audio** -- audio generation requires effort from Person 4 before any audio clips can be seeded and served. This plan can be implemented (DB schema, routes, types) without any actual audio files existing. The content pipeline work is independent and can happen in parallel.

6. **Human decision needed: voice approach** -- should we start with AI voices (ElevenLabs, ~$22/month) or text-only with SFX? The research recommends B-Tier (AI voices + AI SFX) for indie budget. This plan assumes AI voices but the system works equally well with text-only (just no voice clips, only SFX).

7. **Human decision needed: shared SFX** -- should UI sounds (button taps, level-up chimes, rarity reveal stings) be per-character or shared globally? This plan places them in `audio/shared/` but the system supports both approaches. Shared SFX reduce total asset size significantly.

## File Manifest

Files listed in implementation order:

| # | File | Action | Owner |
|---|------|--------|-------|
| 1 | `packages/engine/src/types.ts` | Modify -- add AudioCategory, AudioClip, CharacterAudioManifest types | Backend |
| 2 | `packages/engine/src/api-types.ts` | Modify -- add audio endpoint request/response types, update GetCharacterDetailResponse | Backend |
| 3 | `worker/src/db/migration-audio.sql` | Create -- character_audio and character_audio_versions tables | Backend |
| 4 | `packages/engine/src/audio.ts` | Create -- pure audio helper functions | Backend |
| 5 | `packages/engine/src/index.ts` | Modify -- add `export * from './audio'` | Backend |
| 6 | `worker/src/routes/audio.ts` | Create -- audio manifest, clips, bundle-status routes | Backend |
| 7 | `worker/src/index.ts` | Modify -- mount audioRoutes, update `/assets/*` Content-Type handling | Backend |
| 8 | `worker/src/routes/character.ts` | Modify -- add audio summary to character detail | Backend |
| 9 | `worker/src/lib/validation.ts` | Modify -- add AudioCategorySchema | Backend |
| 10 | `packages/engine/src/__tests__/audio.test.ts` | Create -- engine audio helper tests | Backend |
| 11 | `worker/src/__tests__/audio.test.ts` | Create -- audio route integration tests | Backend |
| 12 | `themes/zombie-waifus/characters.json` | Modify -- add audio_clips arrays per character | Person 4 |
| 13 | `tools/seed-audio.ts` | Create -- audio metadata seeder | Person 4 |
| 14 | `themes/zombie-waifus/audio/` | Create -- audio file directory structure | Person 4 |
