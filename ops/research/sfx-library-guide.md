# SFX Library Guide

Reference doc for all sound effect sources available to the project. Covers what we downloaded, what's available externally, and how each maps to our 68 SFX function slots in `apps/mobile/src/utils/sounds.ts`.

---

## Downloaded Packs (in repo)

All downloaded packs live in `zombie/sfx-library/kenney/`. Format: OGG (convert to MP3 for R2 upload).

### 1. Kenney UI Audio

- **Location:** `zombie/sfx-library/kenney/kenney_ui-audio/Audio/`
- **Files:** 51 OGG files
- **License:** CC0 (public domain) -- free for commercial use, no attribution required
- **Source:** https://kenney.nl/assets/ui-audio
- **Download:** https://kenney.nl/media/pages/assets/ui-audio/e19c9b1814-1677590494/kenney_ui-audio.zip

**Contents:**

| Category | Files | Description |
|----------|-------|-------------|
| Clicks | `click1-5.ogg` | Clean button click sounds (5 variations) |
| Mouse clicks | `mouseclick1.ogg`, `mouserelease1.ogg` | Mouse-style click and release |
| Rollovers | `rollover1-6.ogg` | Hover/rollover sounds (6 variations) |
| Switches | `switch1-38.ogg` | Toggle/switch sounds (38 variations!) |

**Best for:** `playButtonTap`, `playButtonConfirm`, `playToggle`, `playToggleSwitch`, `playFilterClick`

---

### 2. Kenney RPG Audio

- **Location:** `zombie/sfx-library/kenney/kenney_rpg-audio/Audio/`
- **Files:** 51 OGG files
- **License:** CC0 (public domain)
- **Source:** https://kenney.nl/assets/rpg-audio
- **Download:** https://kenney.nl/media/pages/assets/rpg-audio/706161bc16-1677590336/kenney_rpg-audio.zip

**Contents:**

| Category | Files | Description |
|----------|-------|-------------|
| Books | `bookClose.ogg`, `bookFlip1-3.ogg`, `bookOpen.ogg`, `bookPlace1-3.ogg` | Page turns, book open/close |
| Belt/leather | `beltHandle1-2.ogg`, `clothBelt1-2.ogg`, `handleSmallLeather1-2.ogg`, `dropLeather.ogg` | Equipment/inventory sounds |
| Cloth | `cloth1-4.ogg` | Fabric rustling |
| Creaks | `creak1-3.ogg` | Door/wood creaking |
| Doors | `doorClose_1-4.ogg`, `doorOpen_1-2.ogg` | Door open/close |
| Weapons | `drawKnife1-3.ogg`, `knifeSlice1-2.ogg` | Blade draw and slash |
| Coins | `handleCoins.ogg`, `handleCoins2.ogg` | Coin jingling |
| Metal | `metalClick.ogg`, `metalLatch.ogg`, `metalPot1-3.ogg` | Metal clanks and clicks |
| Footsteps | `footstep00-09.ogg` | Walking sounds (10 variations) |
| Chopping | `chop.ogg` | Wood chop |

**Best for:** `playCurrencySpend`, `playCurrencyGain`, `playCoffinOpen` (door sounds), `playCardFlip` (book flip), `playPackSelect`, `playModalOpen`/`playModalClose`

---

### 3. Kenney Interface Sounds

- **Location:** `zombie/sfx-library/kenney/kenney_interface-sounds/Audio/`
- **Files:** 100 OGG files
- **License:** CC0 (public domain)
- **Source:** https://kenney.nl/assets/interface-sounds
- **Download:** https://kenney.nl/media/pages/assets/interface-sounds/d23a84242e-1677589452/kenney_interface-sounds.zip

**Contents:**

| Category | Files | Description |
|----------|-------|-------------|
| Back | `back_001-004.ogg` | Navigate-back sounds |
| Bong | `bong_001.ogg` | Deep resonant tone |
| Click | `click_001-005.ogg` | Clean UI clicks |
| Close | `close_001-004.ogg` | Close/dismiss sounds |
| Confirmation | `confirmation_001-004.ogg` | Positive confirm chimes |
| Drop | `drop_001-004.ogg` | Drop/place sounds |
| Error | `error_001-008.ogg` | Error/failure buzzes (8 variations!) |
| Glass | `glass_001-006.ogg` | Glass chime/clink sounds |
| Glitch | `glitch_001-004.ogg` | Digital glitch sounds |
| Maximize | `maximize_001-009.ogg` | Expand/grow sounds |
| Minimize | `minimize_001-009.ogg` | Shrink/collapse sounds |
| Open | `open_001-004.ogg` | Open/expand sounds |
| Pluck | `pluck_001-002.ogg` | String pluck tones |
| Question | `question_001-004.ogg` | Questioning/alert tones |
| Scratch | `scratch_001-005.ogg` | Scratch sounds |
| Scroll | `scroll_001-005.ogg` | Scroll/swipe sounds |
| Select | `select_001-008.ogg` | Selection highlight sounds |
| Switch | `switch_001-007.ogg` | Toggle switches |
| Tick | `tick_001-002.ogg`, `tick_004.ogg` | Tick/timer sounds |
| Toggle | `toggle_001-004.ogg` | Toggle sounds |

**Best for:** `playError`, `playDenied`, `playBackSwoosh` (back), `playModalOpen`/`playModalClose`, `playScreenTransition` (maximize/minimize), `playBannerSwipe` (scroll), `playStageSelect` (select), `playCountdownTick` (tick), `playNotificationPop` (glass/pluck), `playButtonConfirm` (confirmation)

This is the most versatile pack -- covers the majority of the 68 SFX slots.

---

### 4. Kenney Impact Sounds

- **Location:** `zombie/sfx-library/kenney/kenney_impact-sounds/Audio/`
- **Files:** 130 OGG files
- **License:** CC0 (public domain)
- **Source:** https://kenney.nl/assets/impact-sounds
- **Download:** https://kenney.nl/media/pages/assets/impact-sounds/8aa7b545c9-1677589768/kenney_impact-sounds.zip

**Contents:**

| Category | Files | Description |
|----------|-------|-------------|
| Footsteps | `footstep_carpet/concrete/grass/snow/wood_000-004.ogg` | 25 footstep sounds across 5 surfaces |
| Bell impacts | `impactBell_heavy_000-004.ogg` | Heavy bell hits |
| Generic impacts | `impactGeneric_light_000-004.ogg` | Light generic hits |
| Glass impacts | `impactGlass_heavy/light/medium_000-004.ogg` | Glass breaking/clinking (15 total) |
| Metal impacts | `impactMetal_heavy/light/medium_000-004.ogg` | Metal clangs (15 total) |
| Mining | `impactMining_000-004.ogg` | Pickaxe/mining hits |
| Plank | `impactPlank_medium_000-004.ogg` | Wood plank hits |
| Plate impacts | `impactPlate_heavy/light/medium_000-004.ogg` | Plate/armor hits (15 total) |
| Punches | `impactPunch_heavy/medium_000-004.ogg` | Punch/hit sounds (10 total) |
| Soft impacts | `impactSoft_heavy/medium_000-004.ogg` | Soft/dull thuds (10 total) |
| Tin | `impactTin_medium_000-004.ogg` | Tin can hits |
| Wood | `impactWood_heavy/light/medium_000-004.ogg` | Wood hits (15 total) |

**Best for:** `playCriticalHit` (punches), `playEnemyDeath` (soft heavy), `playShieldActivate` (metal), `playBossIntro` (bell heavy), `playLoginSlam` (plate heavy), `playSkillActivate` (generic light)

---

## External Packs (download manually)

These are too large or require browser-based download. Grab them manually.

### 5. SONNISS GDC Game Audio Bundle

- **Source:** https://sonniss.com/gameaudiogdc/
- **Size:** ~27.5 GB (2024 bundle, split into 9 zip files)
- **License:** Royalty-free, commercial use, no attribution required, unlimited projects, lifetime
- **Format:** WAV (high quality, studio grade)

The SONNISS bundle is the gold standard for free game audio. Thousands of professional-grade sounds released annually for GDC. Bundles from 2015-2024 are available (~200 GB total archive).

**What's inside:** Cinematic impacts, fantasy spells, UI polish, ambient drones, creature sounds, explosions, magical effects, orchestral hits. This is where you'd find high-quality rarity reveal stingers, boss intro horns, victory fanfares, and ambient login drones.

**Best for:** `playReveal` (rarity reveals), `playBossIntro`, `playBattleVictory`, `playBattleDefeat`, `playIntroSting`, `playCharacterUnlock`, `playAscension`, `playMaxLevel`, `playGuaranteedSparkle`, `playMultiPullActivate`

**How to download:**
1. Go to https://sonniss.com/gameaudiogdc/
2. Download whichever year's bundle looks interesting (2024 is latest, 9 parts)
3. Unzip into `zombie/sfx-library/sonniss/`

---

### 6. Free Fantasy 200 SFX Pack (TomMusic)

- **Source:** https://tommusic.itch.io/free-fantasy-200-sfx-pack
- **Size:** 317 MB
- **License:** Royalty-free, commercial + non-commercial, no attribution required (but appreciated). Not for resale/redistribution.
- **Format:** OGG + WAV
- **Rating:** 5.0/5 (25 ratings)

**What's inside:**

| Category | Count | Description |
|----------|-------|-------------|
| Bow & sword | 20+ | Weapon swing and hit sounds |
| Spells | 20+ | Magic spell casting effects |
| Ambient loops | 20+ | Day/night backgrounds with weather |
| Footsteps | 50+ | Multiple terrain types |
| Doors/chests/gates | Various | Opening, closing, unlocking |
| Mining/chopping | Various | Resource gathering |
| Water | Various | Rivers, waterfalls, streams |

**Best for:** `playSkillActivate`, `playCriticalHit`, `playHealBuff`, `playElementAdvantage`, `playSoulDrain`, `playSoulMerge`, `playRewardChest` (chest open), `playWaveStart`

**How to download:**
1. Go to https://tommusic.itch.io/free-fantasy-200-sfx-pack
2. Click "Download" (free / pay-what-you-want)
3. Unzip into `zombie/sfx-library/fantasy-200/`

---

## Suggested Mapping: Kenney Sounds to SFX Slots

Below is a recommended mapping from the downloaded Kenney files to the 68 `playSFX()` keys. Listen to each and swap as needed.

### UI / Navigation

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `button_tap` | `interface-sounds/click_003.ogg` | Interface Sounds |
| `button_confirm` | `interface-sounds/confirmation_002.ogg` | Interface Sounds |
| `toggle_switch` | `interface-sounds/toggle_002.ogg` | Interface Sounds |
| `filter_click` | `interface-sounds/switch_003.ogg` | Interface Sounds |
| `tab_whoosh` | `interface-sounds/scroll_003.ogg` | Interface Sounds |
| `banner_swipe` | `interface-sounds/scroll_001.ogg` | Interface Sounds |
| `back_swoosh` | `interface-sounds/back_002.ogg` | Interface Sounds |
| `screen_transition` | `interface-sounds/maximize_005.ogg` | Interface Sounds |
| `modal_open` | `interface-sounds/open_002.ogg` | Interface Sounds |
| `modal_close` | `interface-sounds/close_002.ogg` | Interface Sounds |
| `notification_pop` | `interface-sounds/pluck_001.ogg` | Interface Sounds |
| `sort_chime` | `interface-sounds/select_004.ogg` | Interface Sounds |
| `stage_select` | `interface-sounds/select_007.ogg` | Interface Sounds |
| `pack_select` | `interface-sounds/select_002.ogg` | Interface Sounds |
| `countdown_tick` | `interface-sounds/tick_001.ogg` | Interface Sounds |
| `skip_animation` | `interface-sounds/click_001.ogg` | Interface Sounds |

### Feedback / Error

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `error` | `interface-sounds/error_004.ogg` | Interface Sounds |
| `denied` | `interface-sounds/error_006.ogg` | Interface Sounds |

### Currency / Economy

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `currency_spend` | `rpg-audio/handleCoins.ogg` | RPG Audio |
| `currency_gain` | `rpg-audio/handleCoins2.ogg` | RPG Audio |
| `purchase_complete` | `interface-sounds/confirmation_004.ogg` | Interface Sounds |
| `premium_purchase` | `interface-sounds/glass_003.ogg` | Interface Sounds |
| `daily_refresh` | `interface-sounds/maximize_003.ogg` | Interface Sounds |

### Favorites

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `favorite_on` | `interface-sounds/pluck_002.ogg` | Interface Sounds |
| `favorite_off` | `interface-sounds/minimize_004.ogg` | Interface Sounds |
| `heartbeat` | `impact-sounds/impactSoft_heavy_002.ogg` | Impact Sounds |

### Cards / Gacha

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `card_flip` | `rpg-audio/bookFlip2.ogg` | RPG Audio |
| `coffin_open` | `rpg-audio/doorOpen_1.ogg` | RPG Audio |
| `pull_start` | `rpg-audio/metalLatch.ogg` | RPG Audio |

### Battle

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `critical_hit` | `impact-sounds/impactPunch_heavy_003.ogg` | Impact Sounds |
| `enemy_death` | `impact-sounds/impactSoft_medium_002.ogg` | Impact Sounds |
| `shield_activate` | `impact-sounds/impactMetal_medium_003.ogg` | Impact Sounds |
| `boss_intro` | `impact-sounds/impactBell_heavy_001.ogg` | Impact Sounds |
| `login_slam` | `impact-sounds/impactPlate_heavy_002.ogg` | Impact Sounds |
| `team_slot_in` | `interface-sounds/drop_002.ogg` | Interface Sounds |
| `team_slot_out` | `interface-sounds/drop_004.ogg` | Interface Sounds |
| `team_auto_fill` | `interface-sounds/maximize_008.ogg` | Interface Sounds |
| `team_clear` | `interface-sounds/minimize_008.ogg` | Interface Sounds |

### Progression

| SFX Key | Recommended File | Pack |
|---------|-----------------|------|
| `level_up` | `interface-sounds/confirmation_001.ogg` | Interface Sounds |
| `star_earn` | `interface-sounds/glass_001.ogg` | Interface Sounds |
| `register_success` | `interface-sounds/confirmation_003.ogg` | Interface Sounds |
| `idle_collect` | `rpg-audio/handleCoins2.ogg` | RPG Audio |
| `milestone_claim` | `interface-sounds/glass_005.ogg` | Interface Sounds |
| `reward_chest` | `rpg-audio/doorOpen_2.ogg` | RPG Audio |

### Needs External Pack (SONNISS or Fantasy 200)

These slots need more cinematic/magical sounds than Kenney provides:

| SFX Key | Why | Recommended Source |
|---------|-----|--------------------|
| `reveal_common` | Needs magical shimmer | SONNISS / Fantasy 200 |
| `reveal_rare` | Needs brighter shimmer | SONNISS / Fantasy 200 |
| `reveal_epic` | Needs dramatic reveal | SONNISS / Fantasy 200 |
| `reveal_legendary` | Needs epic reveal | SONNISS / Fantasy 200 |
| `reveal_mythic` | Needs earth-shaking reveal | SONNISS / Fantasy 200 |
| `intro_sting` | Needs cinematic horror sting | SONNISS |
| `login_ambience` | Needs ambient drone (looping) | SONNISS |
| `soul_drain` | Needs dark magical drain | Fantasy 200 |
| `soul_merge` | Needs magical merge | Fantasy 200 |
| `resurrect_again` | Needs resurrection sound | Fantasy 200 |
| `portal_open` | Needs magical portal | Fantasy 200 |
| `character_unlock` | Needs celebration fanfare | SONNISS |
| `ascension` | Needs grand power-up | SONNISS |
| `max_level` | Needs fanfare | SONNISS |
| `battle_victory` | Needs victory fanfare | SONNISS |
| `battle_defeat` | Needs defeat/loss sting | SONNISS |
| `wave_start` | Needs wave horn/alert | SONNISS / Fantasy 200 |
| `skill_activate` | Needs spell/ability cast | Fantasy 200 |
| `heal_buff` | Needs healing spell | Fantasy 200 |
| `element_advantage` | Needs elemental proc | Fantasy 200 |
| `guaranteed_sparkle` | Needs sparkle buildup | SONNISS |
| `multi_pull_activate` | Needs special activation | SONNISS |
| `pity_milestone` | Needs milestone chime | SONNISS |
| `new_badge` | Needs badge popup | SONNISS |
| `affinity_up` | Needs affinity rise | SONNISS |

---

## Conversion Notes

Kenney sounds are in OGG format. The mobile app expects MP3 on R2. To convert:

```bash
# Convert single file
ffmpeg -i input.ogg -codec:a libmp3lame -qscale:a 2 output.mp3

# Batch convert all OGG to MP3
for f in *.ogg; do
  ffmpeg -i "$f" -codec:a libmp3lame -qscale:a 2 "${f%.ogg}.mp3"
done
```

Quality flag `-qscale:a 2` gives ~190kbps VBR which is plenty for short SFX.

---

## Directory Structure

```
zombie/sfx-library/
  kenney/                          (DOWNLOADED - in repo)
    kenney_ui-audio/Audio/          51 files  - buttons, switches, clicks
    kenney_rpg-audio/Audio/         51 files  - coins, doors, weapons, books
    kenney_interface-sounds/Audio/ 100 files  - errors, confirms, scrolls, selects
    kenney_impact-sounds/Audio/    130 files  - punches, metal, glass, wood hits
  sonniss/                         (MANUAL DOWNLOAD - ~27 GB)
  fantasy-200/                     (MANUAL DOWNLOAD - 317 MB)
```

---

## License Summary

| Pack | License | Commercial | Attribution | Resale |
|------|---------|-----------|-------------|--------|
| Kenney UI Audio | CC0 | Yes | Not required | Allowed (CC0) |
| Kenney RPG Audio | CC0 | Yes | Not required | Allowed (CC0) |
| Kenney Interface Sounds | CC0 | Yes | Not required | Allowed (CC0) |
| Kenney Impact Sounds | CC0 | Yes | Not required | Allowed (CC0) |
| SONNISS GDC Bundle | Royalty-free | Yes | Not required | No |
| Fantasy 200 SFX | Royalty-free | Yes | Not required (appreciated) | No |

All packs are safe for commercial mobile game use with zero legal risk.
