# Plan: SFX Generation via ElevenLabs + R2 Upload + Wiring

**Status: IMPLEMENTED** (2026-02-14)

Generated 14 sound effects using the ElevenLabs Sound Effects API, wired into the mobile app.

**Completed:**
- 14 SFX generated via ElevenLabs API → `zombie/generated-sfx/`
- `SFX_ASSETS` map updated with all 14 new entries
- `sounds.ts` wrappers fixed (per-rarity reveals, currency, favorites, error, level_up, intro)
- Screen triggers wired (PullAnimation, CharacterGrid, CharacterDetail, LoginScreen)
- AUDIO.md + tools/CLAUDE.md updated with ElevenLabs Sound Effects API docs
- `.gitignore` updated to exclude `generated-sfx/`

**Remaining:** User must upload files to R2 (`upload-sfx.sh` commands in plan below).

**Skipping:** All battle SFX (battles not set up yet), voice lines (separate pipeline already exists).

---

## What We're Making

### Tier 1 — Core Feel (8 SFX)

| # | SFX Name | ElevenLabs Prompt | Duration | R2 Key |
|---|----------|-------------------|----------|--------|
| 1 | `reveal_common` | "Short subtle magical shimmer sound effect, understated sparkle, light tinkling, fantasy game UI" | ~0.5s | `assets/ui/audio/sfx/sfx_reveal_common.mp3` |
| 2 | `reveal_rare` | "Bright magical shimmer with a clear chime bell, sparkling, fantasy gacha game reveal, slightly more impressive than common" | ~0.8s | `assets/ui/audio/sfx/sfx_reveal_rare.mp3` |
| 3 | `reveal_epic` | "Resonant deep gong hit with cascading sparkles, magical reveal sound, impressive, fantasy game epic rarity reveal" | ~1.2s | `assets/ui/audio/sfx/sfx_reveal_epic.mp3` |
| 4 | `reveal_legendary` | "Epic thunder crack with golden metallic ring, powerful magical reveal, dramatic fantasy game legendary rarity, awe-inspiring" | ~1.5s | `assets/ui/audio/sfx/sfx_reveal_legendary.mp3` |
| 5 | `reveal_mythic` | "Deep heavy bass drop with ethereal choir hit and glass shattering into sparkles, most powerful magical reveal, mythic rarity, earth-shaking, divine" | ~2s | `assets/ui/audio/sfx/sfx_reveal_mythic.mp3` |
| 6 | `currency_spend` | "Coins falling and scattering away, money spent sound effect, light metallic coins dropping, game UI" | ~0.3s | `assets/ui/audio/sfx/sfx_currency_spend.mp3` |
| 7 | `currency_gain` | "Coins jingling upward, collecting money sound effect, bright cheerful metallic coins, rewarding game UI" | ~0.4s | `assets/ui/audio/sfx/sfx_currency_gain.mp3` |
| 8 | `level_up` | "Ascending magical chime cascade, leveling up sound effect, bright triumphant rising tones, fantasy game power up" | ~1s | `assets/ui/audio/sfx/sfx_level_up.mp3` |

### Tier 3 — UI Polish (4 SFX)

| # | SFX Name | ElevenLabs Prompt | Duration | R2 Key |
|---|----------|-------------------|----------|--------|
| 9 | `error` | "Low error buzz thunk, negative feedback sound effect, something went wrong, short dull impact, game UI failure" | ~0.3s | `assets/ui/audio/sfx/sfx_error.mp3` |
| 10 | `favorite_on` | "Warm heart pulse glow sound, soft positive confirmation, favoriting something, gentle warm magical chime, game UI" | ~0.3s | `assets/ui/audio/sfx/sfx_favorite_on.mp3` |
| 11 | `favorite_off` | "Soft gentle deflate sound, unfavoriting, subtle air release, understated negative, game UI" | ~0.2s | `assets/ui/audio/sfx/sfx_favorite_off.mp3` |
| 12 | `button_confirm` | "Heavy satisfying UI click with finality, confirming an important action, weightier than a normal tap, decisive game button press" | ~0.2s | `assets/ui/audio/sfx/sfx_button_confirm.mp3` |

### Intro/Login (2 items)

| # | Type | ElevenLabs Prompt | Duration | R2 Key |
|---|------|-------------------|----------|--------|
| 13 | SFX | "Dark eerie intro sting, zombie apocalypse game logo reveal, deep bass rumble building to a sharp hit, cinematic horror game intro" | ~3s | `assets/ui/audio/sfx/sfx_intro_sting.mp3` |
| 14 | SFX | "Eerie atmospheric drone with distant zombie moans, dark ambient horror background, desolate post-apocalyptic, unsettling, looping" | ~10s | `assets/ui/audio/sfx/sfx_login_ambience.mp3` |

> **Note on login BGM:** ElevenLabs Sound Effects can generate ambient drones/soundscapes (item 14) but NOT full music tracks with melody/rhythm. The existing `SCREEN_BGM` already has a `login` slot mapped to `bgm_login.mp3` — if you want actual music, you'd use Suno/Udio for that. The `sfx_login_ambience` above would layer underneath or replace the BGM slot as a creepy ambient bed.

---

## Step-by-Step Execution

### Step 1: Get ElevenLabs API Key

You'll need an ElevenLabs API key with Sound Effects credits.

1. Go to https://elevenlabs.io/app/settings/api-keys
2. Copy your API key
3. Save it locally (NOT in git):
   ```bash
   echo 'export ELEVENLABS_API_KEY="xi_your_key_here"' >> zombie/.env
   ```

### Step 2: Generate All 14 Sounds

ElevenLabs Sound Effects API endpoint:
```
POST https://api.elevenlabs.io/v1/sound-generation
Headers: xi-api-key: $ELEVENLABS_API_KEY
Body: { "text": "<prompt>", "duration_seconds": <duration> }
Response: raw audio bytes (MP3)
```

**Run this script** (creates a `generated-sfx/` folder with all 14 files):

```bash
#!/bin/bash
# generate-sfx.sh — Generate all SFX via ElevenLabs Sound Effects API
# Usage: source zombie/.env && bash generate-sfx.sh

set -euo pipefail

if [ -z "${ELEVENLABS_API_KEY:-}" ]; then
  echo "ERROR: Set ELEVENLABS_API_KEY first"
  exit 1
fi

OUTDIR="generated-sfx"
mkdir -p "$OUTDIR"
API="https://api.elevenlabs.io/v1/sound-generation"

generate() {
  local name="$1"
  local prompt="$2"
  local duration="$3"
  local outfile="$OUTDIR/sfx_${name}.mp3"

  if [ -f "$outfile" ]; then
    echo "SKIP $name (already exists)"
    return
  fi

  echo "Generating $name ($duration s)..."
  curl -s -X POST "$API" \
    -H "xi-api-key: $ELEVENLABS_API_KEY" \
    -H "Content-Type: application/json" \
    -d "{\"text\": \"$prompt\", \"duration_seconds\": $duration}" \
    --output "$outfile"

  # Check if we got a valid file (not an error JSON)
  if file "$outfile" | grep -q "JSON\|text"; then
    echo "ERROR generating $name:"
    cat "$outfile"
    rm "$outfile"
    return 1
  fi

  local size
  size=$(wc -c < "$outfile" | tr -d ' ')
  echo "  OK: $outfile ($size bytes)"
}

# Tier 1 — Core Feel
generate "reveal_common"    "Short subtle magical shimmer sound effect, understated sparkle, light tinkling, fantasy game UI" 0.5
generate "reveal_rare"      "Bright magical shimmer with a clear chime bell, sparkling, fantasy gacha game reveal, slightly more impressive than common" 0.8
generate "reveal_epic"      "Resonant deep gong hit with cascading sparkles, magical reveal sound, impressive, fantasy game epic rarity reveal" 1.2
generate "reveal_legendary" "Epic thunder crack with golden metallic ring, powerful magical reveal, dramatic fantasy game legendary rarity, awe-inspiring" 1.5
generate "reveal_mythic"    "Deep heavy bass drop with ethereal choir hit and glass shattering into sparkles, most powerful magical reveal, mythic rarity, earth-shaking, divine" 2.0

# Tier 1 — Currency + Level
generate "currency_spend"   "Coins falling and scattering away, money spent sound effect, light metallic coins dropping, game UI" 0.3
generate "currency_gain"    "Coins jingling upward, collecting money sound effect, bright cheerful metallic coins, rewarding game UI" 0.4
generate "level_up"         "Ascending magical chime cascade, leveling up sound effect, bright triumphant rising tones, fantasy game power up" 1.0

# Tier 3 — UI Polish
generate "error"            "Low error buzz thunk, negative feedback sound effect, something went wrong, short dull impact, game UI failure" 0.3
generate "favorite_on"      "Warm heart pulse glow sound, soft positive confirmation, favoriting something, gentle warm magical chime, game UI" 0.3
generate "favorite_off"     "Soft gentle deflate sound, unfavoriting, subtle air release, understated negative, game UI" 0.2
generate "button_confirm"   "Heavy satisfying UI click with finality, confirming an important action, weightier than a normal tap, decisive game button press" 0.2

# Intro/Login
generate "intro_sting"      "Dark eerie intro sting, zombie apocalypse game logo reveal, deep bass rumble building to a sharp hit, cinematic horror game intro" 3.0
generate "login_ambience"   "Eerie atmospheric drone with distant zombie moans, dark ambient horror background, desolate post-apocalyptic, unsettling, looping" 10.0

echo ""
echo "Done! Generated files:"
ls -la "$OUTDIR/"
echo ""
echo "Listen to each one and re-generate any you don't like by deleting the file and re-running."
```

**Listen to each file.** If any sound is off, delete that one file and re-run the script — it skips files that already exist. Tweak the prompt text as needed.

### Step 3: Upload All to R2

**The user runs this** (agents can't run deploy/upload commands):

```bash
#!/bin/bash
# upload-sfx.sh — Upload generated SFX to R2
# Usage: source zombie/.env && bash upload-sfx.sh

set -euo pipefail

BUCKET="zombie-gacha-assets-dev"
INDIR="generated-sfx"

for file in "$INDIR"/sfx_*.mp3; do
  name=$(basename "$file")
  key="$BUCKET/assets/ui/audio/sfx/$name"
  echo "Uploading $name → $key"
  cd zombie && npx wrangler r2 object put "$key" -f "../$file" --remote --ct audio/mpeg && cd ..
done

echo "Done! All SFX uploaded to R2."
```

### Step 4: Register in SFX_ASSETS Map

**File:** `apps/mobile/src/theme/ui-assets.ts`

Add the new entries to `SFX_ASSETS`:

```ts
export const SFX_ASSETS: Record<string, string> = {
  // Existing
  button_tap: 'audio/sfx/sfx_button_tap.mp3',
  pull_start: 'audio/sfx/sfx_pull_start.mp3',
  reveal: 'audio/sfx/sfx_reveal.mp3',        // keep as fallback
  purchase: 'audio/sfx/sfx_purchase.mp3',

  // Tier 1 — Per-rarity reveals
  reveal_common: 'audio/sfx/sfx_reveal_common.mp3',
  reveal_rare: 'audio/sfx/sfx_reveal_rare.mp3',
  reveal_epic: 'audio/sfx/sfx_reveal_epic.mp3',
  reveal_legendary: 'audio/sfx/sfx_reveal_legendary.mp3',
  reveal_mythic: 'audio/sfx/sfx_reveal_mythic.mp3',

  // Tier 1 — Currency + Level
  currency_spend: 'audio/sfx/sfx_currency_spend.mp3',
  currency_gain: 'audio/sfx/sfx_currency_gain.mp3',
  level_up: 'audio/sfx/sfx_level_up.mp3',

  // Tier 3 — UI Polish
  error: 'audio/sfx/sfx_error.mp3',
  favorite_on: 'audio/sfx/sfx_favorite_on.mp3',
  favorite_off: 'audio/sfx/sfx_favorite_off.mp3',
  button_confirm: 'audio/sfx/sfx_button_confirm.mp3',

  // Intro/Login
  intro_sting: 'audio/sfx/sfx_intro_sting.mp3',
  login_ambience: 'audio/sfx/sfx_login_ambience.mp3',
}
```

### Step 5: Update sounds.ts Convenience Wrappers

**File:** `apps/mobile/src/utils/sounds.ts`

Fix the functions that currently map to wrong sounds:

```ts
import type { Rarity } from '@zombie-gacha/engine'
import { playSFX } from './audio-manager'

/** Rarity → SFX name mapping */
const RARITY_REVEAL_SFX: Record<string, string> = {
  common: 'reveal_common',
  rare: 'reveal_rare',
  epic: 'reveal_epic',
  legendary: 'reveal_legendary',
  mythic: 'reveal_mythic',
}

export async function playReveal(rarity: Rarity): Promise<void> {
  const sfx = RARITY_REVEAL_SFX[rarity] ?? 'reveal'
  await playSFX(sfx)
}

export async function playPullStart(): Promise<void> {
  await playSFX('pull_start')
}

export async function playButtonTap(): Promise<void> {
  await playSFX('button_tap')
}

export async function playButtonConfirm(): Promise<void> {
  await playSFX('button_confirm')
}

export async function playNavigate(): Promise<void> {
  await playSFX('button_tap')
}

export async function playPurchaseSuccess(): Promise<void> {
  await playSFX('purchase')
}

export async function playError(): Promise<void> {
  await playSFX('error')
}

export async function playDailyReward(): Promise<void> {
  await playSFX('currency_gain')
}

export async function playLevelUp(): Promise<void> {
  await playSFX('level_up')
}

export async function playToggle(): Promise<void> {
  await playSFX('button_tap')
}

export async function playCurrencySpend(): Promise<void> {
  await playSFX('currency_spend')
}

export async function playCurrencyGain(): Promise<void> {
  await playSFX('currency_gain')
}

export async function playFavoriteOn(): Promise<void> {
  await playSFX('favorite_on')
}

export async function playFavoriteOff(): Promise<void> {
  await playSFX('favorite_off')
}

export async function playIntroSting(): Promise<void> {
  await playSFX('intro_sting')
}

export async function playNewCharacter(): Promise<void> {
  await playSFX('reveal')
}
```

### Step 6: Wire Into Screens

These are the specific screen changes to actually trigger the new sounds:

#### 6a. PullAnimationScreen — per-rarity reveals
Currently calls `playReveal()` with no rarity arg. Pass the rarity:
```ts
// In the reveal moment callback:
playReveal(result.rarity)  // was: playReveal() with no arg
```

#### 6b. PullResultsScreen — currency_spend on pull
Add `playCurrencySpend()` when the pull cost deduction is shown.

#### 6c. CharacterGridScreen — favorite sounds
Replace `playToggle()` with `playFavoriteOn()` / `playFavoriteOff()`:
```ts
// In the favorite toggle handler:
if (newState) {
  await playFavoriteOn()
} else {
  await playFavoriteOff()
}
```

#### 6d. CharacterDetailScreen — same favorite fix + level_up
- Replace `playToggle()` with `playFavoriteOn()` / `playFavoriteOff()`
- `playLevelUp()` is already called (now it'll play the real sound instead of `reveal`)

#### 6e. LoginScreen — intro sting + ambience
Play the intro sting on app launch / login screen mount:
```ts
useFocusEffect(
  useCallback(() => {
    playIntroSting()
    // login_ambience could play as a looping ambient layer
    // or use playBGM('login') if you put it in SCREEN_BGM
  }, [])
)
```

#### 6f. Daily reward claim — currency_gain
Wherever daily rewards are claimed, add `playCurrencyGain()`.

---

## Summary

| What | Count | ElevenLabs Credits |
|------|-------|--------------------|
| Tier 1 SFX (reveals + currency + level) | 8 | ~8 generations |
| Tier 3 SFX (error + favorites + confirm) | 4 | ~4 generations |
| Login/intro audio | 2 | ~2 generations |
| **Total** | **14** | **~14 generations** |

Expect to re-generate a few that don't sound right on first try — budget ~20-25 generations total.

### Files Changed (implementation)

| File | What Changes |
|------|--------------|
| `apps/mobile/src/theme/ui-assets.ts` | Add 14 entries to `SFX_ASSETS` |
| `apps/mobile/src/utils/sounds.ts` | Fix all wrappers + add new ones |
| `apps/mobile/src/screens/gacha/PullAnimationScreen.tsx` | Pass rarity to `playReveal()` |
| `apps/mobile/src/screens/gacha/PullResultsScreen.tsx` | Add `playCurrencySpend()` |
| `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` | `playFavoriteOn/Off` replaces `playToggle` |
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | Same favorite fix |
| `apps/mobile/src/screens/auth/LoginScreen.tsx` | Add `playIntroSting()` on mount |

### Order of Operations

```
1. YOU: Get ElevenLabs API key, save to zombie/.env
2. YOU: Run generate-sfx.sh, listen to results, re-gen any duds
3. YOU: Run upload-sfx.sh to push to R2
4. AGENT: Wire code changes (Steps 4-6 above)
5. Test in simulator
```
