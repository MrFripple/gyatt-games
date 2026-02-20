# Sound Expansion Prompt — Paste Into New Chat

---

## Context: What's Already Done

We have a zombie gacha game (React Native + Expo) with a full audio system already built. Here's the current state:

### Audio Architecture
- **Audio manager**: `zombie/apps/mobile/src/utils/audio-manager.ts` — expo-av singleton handling BGM (looping), SFX (preloaded one-shots), and voice lines (streamed)
- **Sound wrappers**: `zombie/apps/mobile/src/utils/sounds.ts` — domain-specific functions like `playCardFlip()`, `playBattleVictory()`, etc.
- **Asset registry**: `zombie/apps/mobile/src/theme/ui-assets.ts` — `SFX_ASSETS` map (47 entries) + `SCREEN_BGM` map (4 entries) mapping names to R2 file paths
- **Generated files**: `zombie/generated-sfx/` — all MP3s live here before R2 upload

### SFX Already Generated & Wired (47 total)
Reveals (5 per-rarity), currency (spend/gain), button (tap/confirm), card_flip, soul_drain, coffin_open, portal_open, heartbeat, favorites (on/off), filter_click, sort_chime, tab_whoosh, banner_swipe, pack_select, purchase_complete, denied, error, level_up, new_badge, intro_sting, login_slam, login_ambience, resurrect_again, pull_start, team_slot_in/out, team_auto_fill, team_clear, battle_victory/defeat, stage_select, back_swoosh, register_success, ascension, idle_collect, milestone_claim, reward_chest, toggle_switch, notification_pop, star_earn, skill_activate, wave_start

### BGM Already Generated (4 tracks)
`bgm_login.mp3`, `bgm_home.mp3`, `bgm_battle.mp3`, `bgm_gacha.mp3`

### Screens WITH Sound
Login, Home, BannerCarousel, PullAnimation, PullResults, PullRevealCard, CharacterCard, CharacterDetail, CharacterGrid, FilterBar, MainTabs, Battle, Shop, TeamFormation, ChapterSelect, StageGrid, StageDetail, Register, UpgradePanel

### ElevenLabs API Reference
- **Sound Effects endpoint**: `POST https://api.elevenlabs.io/v1/sound-generation`
- **Auth header**: `xi-api-key: $ELEVENLABS_API_KEY`
- **Body**: `{ "text": "<description>", "duration_seconds": <0.5-30>, "prompt_influence": 0.3 }`
- **Response**: Raw MP3 bytes
- **Full docs**: `zombie/docs/ELEVENLABS.md`
- **Previous generation plan**: `ops/plans/sfx-generation-and-wiring.md`
- **Generation script template**: `zombie/generate-sfx-v2.sh`
- **Upload script template**: `zombie/upload-sfx-v2.sh`
- **Min duration**: 0.5s (API rejects anything lower)
- **Cost**: 40 credits per second of audio
- **API key**: `sk_55a681e85f88fda6024d73d1408333a29eacafdcfa7b4049`

### R2 Upload Pattern
```bash
cd zombie
npx wrangler r2 object put "zombie-gacha-assets-dev/assets/ui/audio/sfx/sfx_NAME.mp3" \
  --file "generated-sfx/sfx_NAME.mp3" --remote --content-type audio/mpeg
```
For BGM:
```bash
npx wrangler r2 object put "zombie-gacha-assets-dev/assets/ui/audio/music/bgm_NAME.mp3" \
  --file "generated-sfx/bgm_NAME.mp3" --remote --content-type audio/mpeg
```

Cloudflare creds for upload:
- CLOUDFLARE_ACCOUNT_ID=c082986fb54402931e5063ff95b2d110
- CLOUDFLARE_API_TOKEN=wDQN9YXAOD2kgjD3VTE74Bb_oeKRnv7jpzFU77X3

---

## What I Need Built

### 1. Landing Page Music (BGM)
The login/landing screen needs its own atmospheric BGM track. Currently `bgm_login.mp3` exists but it may need replacing or a new track. This is a zombie/dark fantasy gacha game — the landing page should feel eerie, atmospheric, and premium. Think dark ambient with subtle pulse, not cheesy horror.

Generate a new `bgm_landing.mp3` via ElevenLabs (or note if ElevenLabs music gen isn't good enough and we need Suno/Udio instead). Wire it into `SCREEN_BGM` and make sure `LoginScreen.tsx` plays it.

### 2. Login Button Sound
When the player hits the "Sign In" button on the login screen, there should be a satisfying, weighty sound — like a heavy door opening or a seal breaking. Something that says "entering the game world." Currently `playLoginSlam()` exists but may need a better version.

### 3. Pull-Specific Music (Dynamic BGM During Gacha)
This is the big one. Right now the gacha screen plays `bgm_gacha.mp3` the whole time. But when the player actually PULLS (taps the pull button and the animation plays), the music should CHANGE to something more intense/dramatic — building tension during the pull animation, then the rarity-specific reveal sounds play on top.

The flow should be:
1. Banner carousel: `bgm_gacha.mp3` (current, chill browsing music)
2. Player taps Pull → music crossfades to `bgm_pull_sequence.mp3` (tense, building, dramatic)
3. Cards reveal with per-rarity SFX on top of the pull music
4. Results screen: music fades back to `bgm_gacha.mp3` or plays a results variant

This needs:
- A new BGM track: `bgm_pull_sequence.mp3` (~15-20s, building tension)
- Code changes to `PullAnimationScreen.tsx` to crossfade BGM
- Code changes to `PullResultsScreen.tsx` to fade back

### 4. Additional Sounds for World-Class Experience

Here are gaps that still exist — generate and wire whatever makes sense:

**Battle polish:**
- Critical hit impact sound
- Healing/buff applied sound
- Enemy death sound
- Shield/barrier activation
- Element advantage proc (when you hit with advantage)
- Boss encounter intro sound (when a boss wave starts)

**Collection/inventory polish:**
- Character unlock/first-time-obtained celebration (grander than new_badge)
- Duplicate character "soul merge" sound (when you get a dupe)
- Character max level reached fanfare
- Affinity level up sound (relationship milestone)

**Shop/economy:**
- Daily deal refresh sound
- Limited time offer alert
- Insufficient funds "denied" enhancement (current one may be fine)
- Premium currency purchase confirmation (should feel luxurious)

**Navigation/UX:**
- Screen transition whoosh (general, for any screen push)
- Modal open/close sounds
- Countdown timer tick (for limited banners)
- Loading complete chime

**Gacha-specific:**
- Pity counter milestone sound (approaching guaranteed)
- 10-pull special activation sound (different from single pull)
- Guaranteed pull sparkle buildup
- Skip animation button sound

Pick the ones that matter most and generate + wire them. Aim for another 15-20 sounds to really fill out the experience.

---

## How to Add a New Sound (Pattern)

1. **Generate**: Add to generation script or run curl directly
2. **Upload to R2**: Use wrangler command above
3. **Register**: Add entry to `SFX_ASSETS` in `ui-assets.ts`
4. **Wrapper**: Add function to `sounds.ts`
5. **Wire**: Import and call in the relevant screen/component
6. **Haptics**: Pair with appropriate haptic from `haptics.ts` (`lightTap`, `mediumTap`, `heavyTap`)
