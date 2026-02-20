# Plan: Sound Effects & Voice Line Integration

Where to add audio throughout the app, what sounds to use, and when characters should speak.

**Reference:** `zombie/docs/AUDIO.md` for the full audio pipeline (R2 storage, asset tokens, playback API).

---

## Current State

### What Exists
- **BGM:** 4 tracks mapped (login, home, gacha, battle) — files not yet in R2
- **SFX:** 4 effects mapped (button_tap, pull_start, reveal, purchase) — files not yet in R2
- **Voice Lines:** 2 of 20 characters voiced (Glaze, Permafrost) — 4 lines each (summon, battle_start, victory, affinity_5)
- **Playback infra:** Fully built — `playBGM()`, `playSFX()`, `playVoiceLine()` all work, respect sound toggle

### What's Missing
- SFX variety (everything maps to the same 4 clips, many reused)
- Voice lines for 18 characters
- No voice triggers in actual gameplay flow (only in detail screen buttons)
- No BGM for inventory, shop, campaign screens
- No battle SFX (hits, skills, deaths)
- No ambient/environmental audio

---

## Part 1: SFX — New Sound Effects to Create

### SFX to Add to `SFX_ASSETS` Map

| SFX Name | Description | Duration | Used Where |
|----------|-------------|----------|------------|
| `pull_start` | Rising whoosh + magic energy building (existing) | ~1s | Pull button press |
| `reveal_common` | Short shimmer, understated | ~0.5s | Common pull reveal |
| `reveal_rare` | Brighter shimmer with a chime | ~0.8s | Rare pull reveal |
| `reveal_epic` | Resonant gong + sparkle cascade | ~1.2s | Epic pull reveal |
| `reveal_legendary` | Thunder crack + golden ring | ~1.5s | Legendary pull reveal |
| `reveal_mythic` | Deep bass drop + choir hit + shatter | ~2s | Mythic pull reveal |
| `button_tap` | Soft UI click (existing) | ~0.1s | Generic buttons |
| `button_confirm` | Heavier click with finality | ~0.2s | Confirm/submit actions |
| `purchase` | Cash register cha-ching (existing) | ~0.5s | Purchase success |
| `currency_gain` | Coins jingling upward | ~0.4s | Daily reward claim, battle rewards |
| `currency_spend` | Coins falling away | ~0.3s | Spending currency (pull cost deducted) |
| `favorite_on` | Warm heart pulse | ~0.3s | Favorite toggle ON |
| `favorite_off` | Soft deflate | ~0.2s | Favorite toggle OFF |
| `level_up` | Ascending chime cascade | ~1s | Character level up |
| `filter_change` | Soft whoosh/swipe | ~0.15s | Filter bar changes |
| `error` | Low buzz/thunk | ~0.3s | Error states, failed actions |
| `daily_claim` | Gift unwrap sparkle | ~0.8s | Daily login reward claimed |
| `nav_transition` | Subtle whoosh | ~0.2s | Tab navigation |
| `battle_start_sfx` | War horn blast | ~1.5s | Battle begins |
| `battle_hit` | Meaty impact thud | ~0.2s | Attack lands |
| `battle_crit` | Sharper impact + glass crack | ~0.3s | Critical hit |
| `battle_heal` | Gentle chime + shimmer | ~0.4s | Healing applied |
| `battle_death` | Body collapse + soul wisp | ~0.6s | Unit defeated |
| `battle_victory` | Triumphant brass fanfare | ~2s | Battle won |
| `battle_defeat` | Low mournful horn | ~1.5s | Battle lost |
| `wave_clear` | Quick ascending arpeggio | ~0.5s | Wave/stage cleared |

---

## Part 2: Where to Add SFX in the User Flow

### Login / Register
| Trigger | SFX | Notes |
|---------|-----|-------|
| Tap "Login" or "Register" submit | `button_confirm` | Confirms form submission |
| Login success | `currency_gain` | Satisfying entry confirmation |
| Login error | `error` | Failed auth |

### Home Screen
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | BGM crossfade to `home` | Already mapped |
| Tap any Quick Link button | `nav_transition` | Resurrect, Campaign, Collection |
| Tap "Claim" daily reward | `daily_claim` | Before the reward animation |
| Daily reward currency received | `currency_gain` | After reward granted |

### Gacha / Pull
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | BGM crossfade to `gacha` | Already mapped |
| Swipe/tap banner in carousel | `button_tap` | Carousel interaction |
| Tap 1x or 10x Pull button | `pull_start` | Already mapped — build anticipation |
| Currency deducted (pull cost shown) | `currency_spend` | Subtle loss feedback |
| Pull animation — reveal moment | `reveal_{rarity}` | **Per-rarity reveal SFX** (currently one `reveal` for all) |
| New character obtained (first time) | Character's `summon` voice line | **KEY MOMENT — see Part 3** |
| Duplicate character obtained | `currency_gain` (lighter) | Dupe = currency/shards, not voice |
| Tap "Resurrect Again" | `button_tap` | Return to carousel |
| Tap "View Collection" | `nav_transition` | Navigate away |

### Inventory / Collection Grid
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | BGM crossfade to `inventory` | Needs new BGM track |
| Search bar focus | _(none)_ | Silent — typing is its own feedback |
| Filter change (rarity/element/class) | `filter_change` | Subtle swipe sound |
| Sort change | `filter_change` | Same treatment |
| Tap character card | `button_tap` | Navigate to detail |
| Long-press favorite toggle ON | `favorite_on` + haptic | Warm confirmation |
| Long-press favorite toggle OFF | `favorite_off` + haptic | Subtle deflate |
| Pull-to-refresh | _(none)_ | OS handles the haptic |

### Character Detail Screen
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | Character's `summon` voice line (auto-play) | **Hear the character greet you** — see Part 3 |
| Tap favorite button | `favorite_on` / `favorite_off` | Match grid behavior |
| Tap "Level Up" | `level_up` | Ascending chime |
| Level up success | Character's `victory` voice line | Character reacts to getting stronger |
| Tap Stats tab | `button_tap` | Tab switch |
| Tap Skills tab | `button_tap` | Tab switch |
| Tap Lore tab | `button_tap` | Tab switch |
| Tap voice line button (manual) | Plays that voice line | Already implemented |

### Campaign
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | BGM crossfade to `campaign` | Needs new BGM track |
| Tap chapter | `button_tap` | Chapter select |
| Tap stage node | `button_confirm` | More weight — committing to a stage |
| Tap "Form Team" | `nav_transition` | |

### Team Formation
| Trigger | SFX | Notes |
|---------|-----|-------|
| Tap to add character to slot | `button_confirm` | Slot filled |
| Tap to remove character from slot | `button_tap` | Slot cleared |
| Tap "Start Battle" | `battle_start_sfx` | War horn — battle is about to begin |
| Team lead character | Character's `battle_start` voice line | **Leader speaks before combat** — see Part 3 |

### Battle Screen
| Trigger | SFX | Notes |
|---------|-----|-------|
| Battle begins | BGM crossfade to `battle` | Already mapped |
| Each attack lands | `battle_hit` | Per-turn feedback |
| Critical hit | `battle_crit` | Replaces normal hit SFX |
| Heal ability used | `battle_heal` | Healing turn |
| Unit defeated (enemy) | `battle_death` | Enemy dies |
| Unit defeated (ally) | `battle_death` + ally's `defeat` voice (if exists) | Player's character falls |
| Wave cleared | `wave_clear` | Between waves |
| Battle won | `battle_victory` SFX + team lead's `victory` voice line | **Triumph moment** — see Part 3 |
| Battle lost | `battle_defeat` | Mournful |
| Tap speed toggle (1x/2x/3x) | `button_tap` | |
| Tap auto/manual toggle | `button_tap` | |

### Shop
| Trigger | SFX | Notes |
|---------|-----|-------|
| Screen appears | BGM crossfade to `shop` | Needs new BGM track |
| Tap pack card | `button_tap` | Browse |
| Tap "Purchase" | `button_confirm` | Initiate purchase |
| Purchase success | `purchase` + `currency_gain` | Both — cha-ching + coins |
| Purchase error | `error` | Failed IAP |
| Tab switch (Packs/Daily/Premium) | `button_tap` | |

---

## Part 3: Voice Lines — When Characters Should Speak

This is the emotional core. Voice lines make characters feel alive. Each trigger below should play the character's voice clip from R2 via the worker proxy.

### Voice Line Slots (Current: 4 per character)

| Slot | Category | Transcript Style | When Played |
|------|----------|-----------------|-------------|
| `summon` | `voice_summon` | Introduction / greeting | First pull, detail screen open |
| `battle_start` | `voice_combat` | Battle cry / rallying line | Battle begins (team lead) |
| `victory` | `voice_combat` | Post-battle celebration | Battle won, level up |
| `affinity_5` | `voice_affinity` | Intimate / personal | Unlocked at affinity 5, plays in detail screen |

### Voice Line Slots (Proposed: expand to 8 per character)

| Slot | Category | Transcript Style | When Played | Affinity Required |
|------|----------|-----------------|-------------|-------------------|
| `summon` | `voice_summon` | "Hello, I'm here" — character introduces themselves | Gacha reveal (new char), Detail screen open | 0 |
| `battle_start` | `voice_combat` | Battle cry, rallying call | Battle begins (team lead) | 0 |
| `victory` | `voice_combat` | Celebration, relief, boasting | Battle won (team lead), Level up | 0 |
| `defeat` | `voice_combat` | Pain, frustration, defiance | Unit KO'd in battle | 0 |
| `skill_use` | `voice_combat` | Short attack bark, "Take this!" | Skill activation (randomly, ~30% chance) | 0 |
| `idle` | `voice_profile` | Casual / waiting comment | Detail screen after 10s idle, Home screen if set as favorite | 2 |
| `affinity_5` | `voice_affinity` | Personal, warm, vulnerable | Affinity 5 unlock scene, Detail screen button | 5 |
| `affinity_10` | `voice_affinity` | Deeply personal, confession | Affinity 10 unlock scene, Detail screen button | 10 |

### Exact Triggers in User Flow

#### 1. Gacha Pull Reveal — `summon` voice line
**When:** A NEW character is obtained for the first time (not a dupe).
**Which character:** The revealed character.
**Timing:** Plays AFTER the rarity reveal SFX finishes, during the character portrait display. 1-2 second delay so it doesn't overlap the reveal SFX.
**Multi-pull:** Only the highest-rarity new character speaks. If multiple new characters of the same rarity, pick the first one.

```
[Pull animation] → [Rarity SFX: reveal_legendary] → [1s pause] → [Character: "Bonjour! Would you like something sweet?"]
```

#### 2. Character Detail Screen Open — `summon` voice line
**When:** User navigates to any character's detail screen.
**Which character:** The character being viewed.
**Timing:** Auto-plays ~0.5s after the screen transition completes. Gives the effect of the character greeting you.
**Repeat behavior:** Plays every time you open the screen (it's a greeting).

```
[Screen transition] → [0.5s] → [Character: "Sergeant Frost. Drop and give me twenty."]
```

#### 3. Battle Start — `battle_start` voice line
**When:** Battle begins (first turn starts).
**Which character:** The team LEADER (slot 1 / first character in formation).
**Timing:** Plays right as the battle BGM kicks in, overlapping slightly for drama.

```
[Team Formation → "Start Battle"] → [Battle BGM starts] → [Leader: "Hold formation! Nobody moves until I say!"]
```

#### 4. Battle Victory — `victory` voice line
**When:** All enemies defeated, victory overlay appears.
**Which character:** The team leader (or the last surviving ally if leader was KO'd).
**Timing:** Plays with the `battle_victory` SFX, overlapping. The voice should start ~0.5s after the fanfare begins.

```
[Last enemy falls] → [battle_victory SFX] → [0.5s] → [Leader: "Parfait! Now, who needs patching up?"]
```

#### 5. Character KO — `defeat` voice line (new slot)
**When:** A player's character is reduced to 0 HP.
**Which character:** The defeated character.
**Timing:** Plays with the `battle_death` SFX.

#### 6. Level Up — `victory` voice line
**When:** Character successfully levels up.
**Which character:** The character being leveled.
**Timing:** Plays after the `level_up` SFX, with a 0.3s gap.

```
[Tap "Level Up"] → [level_up SFX] → [0.3s] → [Character: "Acceptable. Barely."]
```

#### 7. Skill Activation (Battle) — `skill_use` voice line (new slot)
**When:** A character uses their special ability (not basic attack).
**Which character:** The acting character.
**Timing:** Immediate, overlaps with the hit SFX.
**Frequency:** ~30% chance to play per skill use (avoid repetition fatigue).

#### 8. Idle Greeting — `idle` voice line (new slot)
**When:** Detail screen has been open 10+ seconds with no interaction.
**Which character:** The character being viewed.
**Timing:** After 10s idle, then not again for 60s.
**Also:** Home screen, if the character is set as home favorite, plays once on screen load.

#### 9. Affinity Unlock — `affinity_5` / `affinity_10` voice lines
**When:** Character reaches affinity milestone.
**Which character:** The character who hit the milestone.
**Timing:** Part of an unlock celebration UI (modal or toast).

---

## Part 4: BGM — Background Music Gaps

| Screen | BGM Key | Status | Description |
|--------|---------|--------|-------------|
| Login | `login` | Mapped | Eerie ambient, piano |
| Home | `home` | Mapped | Upbeat, welcoming |
| Gacha | `gacha` | Mapped | Mysterious, anticipation |
| Battle | `battle` | Mapped | Intense, driving |
| Inventory | `inventory` | **MISSING** | Calm, contemplative — browsing your collection |
| Shop | `shop` | **MISSING** | Upbeat commercial, playful |
| Campaign | `campaign` | **MISSING** | Adventure, map exploration feel |
| Character Detail | _(inherit inventory)_ | — | Same as inventory, no change needed |
| Team Formation | _(inherit campaign)_ | — | Same as campaign |

**Action:** Create 3 new BGM tracks (inventory, shop, campaign) and add them to `SCREEN_BGM`.

---

## Part 5: Voice Line Scripts for All 20 Characters

Each character needs lines written to match their personality from `characters.json` backstories. Below are the 4 core slots (summon, battle_start, victory, affinity_5) for all 20.

### Already Voiced (2/20)

**Glaze (zw-c-010) — Frost Healer — French pastry chef**
- summon: "Bonjour! Would you like something sweet? I have just the thing."
- battle_start: "Stay close, mon ami. I will keep you whole... and frosted."
- victory: "Parfait! Now, who needs patching up? I brought dessert."
- affinity_5: "You always taste my experiments without flinching. That is true courage... and true love."

**Permafrost (zw-c-019) — Frost Tank — Military drill instructor**
- summon: "Sergeant Frost. Drop and give me twenty."
- battle_start: "Hold formation! Nobody moves until I say!"
- victory: "Acceptable. Barely."
- affinity_5: "At ease, soldier. ...you did good today."

### Need Voice Lines (18/20)

**Rotlyn (zw-c-001) — Decay DPS — Underground boxer, 19**
- summon: "Hey. You the one callin' shots? ...Cool. Let's break somethin'."
- battle_start: "Ain't no ref in the apocalypse. That's my kinda fight."
- victory: "Told you. Hands rated E for everybody."
- affinity_5: "Nobody ever stuck around before. ...Don't make me get used to it."

**Stumbles (zw-c-002) — Frost Tank — Mountaineer, clumsy but durable**
- summon: "Oh! Hi! I, uh... I didn't fall. The ground just got closer."
- battle_start: "I'll try not to trip into anyone! ...No promises."
- victory: "We won?! ...I mean, yeah! Of course we won!"
- affinity_5: "You never laugh when I fall. You just help me up. That means... everything."

**Emberly (zw-c-003) — Flame DPS — Firefighter, ironic**
- summon: "Emberly, former firefighter. Yeah, I see the irony. Let's move."
- battle_start: "Fire doesn't ask permission. Neither do I."
- victory: "Another fire put out. ...By starting a bigger one."
- affinity_5: "I used to save people from flames. Now I AM the flame. But with you... I remember why I saved them."

**Whisper (zw-c-004) — Shadow Support — 911 operator**
- summon: "...I hear you. I've always been listening."
- battle_start: "Stay calm. I'll guide you through this."
- victory: "All units clear. ...Good work, everyone."
- affinity_5: "I spent years listening to other people's worst moments. You're the first person who asked about mine."

**Patch (zw-c-005) — Holy Healer — Pediatric nurse**
- summon: "Hi, sweetie! Let's get you all patched up!"
- battle_start: "Nobody's dying on my watch. That's a promise."
- victory: "See? Everyone's okay! Gold stars all around!"
- affinity_5: "I lost so many patients at the end. But I won't lose you. Not ever."

**Gnawer (zw-c-006) — Decay Tank — Competitive eater**
- summon: "Gnawer's in the house! You got snacks? ...I'll eat anything."
- battle_start: "I'm STARVING. And those guys look crunchy."
- victory: "Ugh, they tasted terrible. Got anything else?"
- affinity_5: "Everyone thinks I'm just hungry. But you... you see I'm filling a hole that ain't in my stomach."

**Flicker (zw-c-007) — Flame Support — Fire dancer, street performer**
- summon: "Ooh, a new audience! Watch this... don't blink!"
- battle_start: "Every fight's a performance! Let's make it beautiful!"
- victory: "And THAT is how you bring down the house! *laughs*"
- affinity_5: "I always performed for strangers. You're the first person I'd dance for... just because."

**Shiv (zw-c-008) — Shadow DPS — Cat burglar**
- summon: "...Don't look for my name. You won't find it."
- battle_start: "In. Out. Nobody sees us. Simple."
- victory: "Clean job. No evidence."
- affinity_5: "I've stolen a lot of things. But you... you gave me something I can't steal. Trust."

**Sporemother (zw-c-009) — Decay Support — Mycologist**
- summon: "Fascinating! A new ecosystem to cultivate. Hold still..."
- battle_start: "Nature doesn't fight. It decomposes. Much more efficient."
- victory: "Excellent data. The spores are thriving."
- affinity_5: "My mushrooms grow where things die. But near you... they bloom."

**Kindle (zw-c-011) — Flame Healer — 74-year-old grandmother**
- summon: "Oh, hello dear. Come in, come in. Have you eaten?"
- battle_start: "I didn't survive seventy-four years to stop now. Stand behind abuela."
- victory: "There we go. Now sit down, I'm making soup."
- affinity_5: "I lost my grandchildren in the outbreak. But you... you feel like family."

**Tombstone (zw-c-012) — Shadow Tank — Gravedigger, 30 years**
- summon: "Marcus Webb. I dig graves. ...Used to, anyway."
- battle_start: "I've already dug yours. Let's see if you fill it."
- victory: "...Still standing. Guess the hole's not for me today."
- affinity_5: "I've put a thousand people in the ground. You're the first one who made me want to stay above it."

**Eulogy (zw-c-013) — Shadow Healer — Funeral director / priest**
- summon: "Father Ashford. I handle... the departed. Both kinds, now."
- battle_start: "Let us pray. ...Briefly."
- victory: "Rest in peace. ...I mean them, not us."
- affinity_5: "I've given a thousand eulogies. I never expected someone to give me a reason to keep living."

**Bastion (zw-c-014) — Holy Tank — Police officer**
- summon: "Officer Bastion. Area secure. ...Well, secure-ish."
- battle_start: "Protect and serve! That doesn't stop just because I'm dead!"
- victory: "All threats neutralized. Filing the report... later."
- affinity_5: "I took an oath to protect people. You're the first person who made me feel protected too."

**Halo (zw-c-015) — Holy DPS — Olympic sprinter, 22**
- summon: "Destiny Monroe, gold medalist! ...Posthumously, but still!"
- battle_start: "On your marks... forget it. GO!"
- victory: "New personal best! What? I'm always competing."
- affinity_5: "I ran my whole life. Toward the finish line, away from everything else. You're the first person I stopped for."

**Sleet (zw-c-016) — Frost DPS — Mail carrier**
- summon: "Danny Park, postal service. Rain, shine, or apocalypse — I deliver."
- battle_start: "Special delivery: pain. Sign here."
- victory: "Package delivered. No returns."
- affinity_5: "I walked every street in this city alone. You're the first person who walked with me."

**Matchstick (zw-c-017) — Flame DPS — Pyrotechnics intern, 23**
- summon: "Faye Lin! Fireworks specialist! ...Well, intern. But WATCH THIS!"
- battle_start: "BIG BOOM TIME! Stand back! ...Further. ...FURTHER!"
- victory: "Did you SEE that?! That was AMAZING! ...Was anyone recording?!"
- affinity_5: "Everyone says I'm too much. Too loud, too explosive. You're the first person who never told me to turn it down."

**Grubbs (zw-c-018) — Decay DPS — Pest exterminator**
- summon: "Grubbs. Exterminator. ...Ironic, right?"
- battle_start: "I used to kill bugs. Now I kill whatever you point me at."
- victory: "Job's done. Bill's in the mail."
- affinity_5: "Nobody remembers the exterminator's name. But you... you remember mine. Even though I don't."

**Hymn (zw-c-020) — Holy Healer — Church choir singer**
- summon: "Angela Wright. I sing for the departed... and the undeparted."
- battle_start: "Let me sing you a lullaby. ...A violent one."
- victory: "The choir sings of victory today. Hallelujah."
- affinity_5: "My voice used to fill a cathedral. Now it fills the silence between us. And that's enough."

---

## Part 6: Implementation Priority

### Phase A — Quick Wins (use existing infra)
1. Wire up `summon` voice line auto-play on CharacterDetail screen open
2. Wire up `victory` voice line on level-up success
3. Add per-rarity reveal SFX (split current single `reveal` into 5 variants)
4. Add `currency_spend` SFX on pull cost deduction
5. Add `favorite_on` / `favorite_off` SFX (replace generic `button_tap`)
6. Remove sound test buttons from Collection grid (move to Settings or delete)

### Phase B — Battle Audio
1. Add `battle_start` voice line trigger when battle begins (team lead speaks)
2. Add `victory` voice line trigger on battle victory (team lead speaks)
3. Add `battle_hit`, `battle_crit`, `battle_heal`, `battle_death` SFX
4. Add `battle_victory` / `battle_defeat` SFX

### Phase C — New Voice Lines (content pipeline)
1. Write voice configs for all 18 unvoiced characters (scripts in Part 5 above)
2. Generate MP3s via ElevenLabs API using existing pipeline
3. Upload to R2 at `assets/audio/voice/{charname}/{slot}.mp3`
4. Seed `character_audio` DB table with metadata
5. Wire up `summon` voice line on gacha pull reveal (new character only)

### Phase D — Expanded Voice Slots
1. Add `defeat`, `skill_use`, `idle` voice line slots to voice configs
2. Generate and upload
3. Wire up `defeat` on character KO in battle
4. Wire up `skill_use` with 30% random chance on ability use
5. Wire up `idle` on detail screen 10s timeout

### Phase E — Missing BGM
1. Create `bgm_inventory.mp3`, `bgm_shop.mp3`, `bgm_campaign.mp3`
2. Upload to R2
3. Add to `SCREEN_BGM` map
4. Add `playBGM()` calls to those screens

---

## Part 7: File Changes Summary

| File | Changes |
|------|---------|
| `apps/mobile/src/theme/ui-assets.ts` | Add new SFX entries to `SFX_ASSETS`, new BGM to `SCREEN_BGM` |
| `apps/mobile/src/utils/sounds.ts` | Add new convenience wrappers (per-rarity reveal, favorite, battle SFX) |
| `apps/mobile/src/screens/gacha/PullResultsScreen.tsx` | Trigger `summon` voice on new character reveal |
| `apps/mobile/src/screens/gacha/PullAnimationScreen.tsx` | Trigger per-rarity reveal SFX |
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | Auto-play `summon` voice on mount, `victory` voice on level-up |
| `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` | Remove sound test buttons, use proper `favorite_on`/`favorite_off` SFX |
| `apps/mobile/src/screens/campaign/BattleScreen.tsx` | Add all battle SFX triggers + team lead voice lines |
| `apps/mobile/src/screens/campaign/TeamFormationScreen.tsx` | Play team lead `battle_start` voice on "Start Battle" |
| `apps/mobile/src/screens/shop/ShopScreen.tsx` | Add `playBGM('shop')` on mount |
| `apps/mobile/src/screens/campaign/ChapterSelectScreen.tsx` | Add `playBGM('campaign')` on mount |
| `themes/zombie-waifus/voice-configs/*.json` | 18 new voice config files |
| `worker/src/db/` | Seed script for character_audio rows |
