# SFX Spectrogram Evaluation Report — 2026-02-16

## Method
Visual analysis of frequency spectrograms generated via `ffmpeg showspectrumpic` for all 69 Kenney CC0 sounds. Evaluated for: duration, frequency content, spectral character, and fitness for intended purpose in a cute anime gacha game (Zombie Waifus).

## Summary
- **Evaluated:** 69 sounds (71 keys minus 1 alias, 1 null source)
- **Average Score:** 5.2/10
- **KEEP:** 13 | **MAYBE:** 38 | **REPLACE:** 18

**Bottom line:** The Kenney packs are generic free game audio designed for jam prototypes. ~26% of the sounds are outright wrong for their purpose, and another ~55% are functional but mediocre. Only ~19% actually work well. The biggest problems are: reveals that don't escalate, swooshes that are actually ratchet clicks, celebration moments that are too short/thin, and bass-heavy bell impacts used where bright sparkles belong.

---

## REPLACE (18 sounds) — Wrong for purpose, swap ASAP

| Key | Score | Source | Category | Problem | What It Needs |
|-----|-------|--------|----------|---------|---------------|
| `tab_whoosh` | 3 | scroll_003.ogg | UI | Repeating click ratchet (~13 pulses over 0.95s), NOT a swoosh | Smooth single swoosh/transition, 0.2-0.4s |
| `banner_swipe` | 3 | scroll_001.ogg | UI | Same click ratchet pattern as tab_whoosh | Smooth horizontal slide sound, 0.3-0.5s |
| `reveal_mythic` | 3 | impactBell_heavy_000 | Reveal | Bass-heavy bell, nearly identical to legendary, no escalation | THE most dramatic sound — layered sparkle + choir hit + bass, 2-3s |
| `reveal_rare` | 3 | glass_002.ogg | Reveal | 0.12s — too brief to even register as a reveal | Brighter glass chime with sustain, 0.4-0.6s |
| `filter_click` | 4 | switch_003.ogg | UI | Two separate clicks with a gap — double-click, not single | Single clean click/toggle, 0.05-0.1s |
| `heartbeat` | 4 | impactSoft_heavy_002 | Favorites | Single low thud, not a heartbeat pattern | Needs lub-dub double-beat rhythm, 0.8-1.2s |
| `boss_intro` | 4 | impactBell_heavy_002 | Battle | Bass thud that fades quickly, not intimidating | Dramatic low brass + impact, 1-2s buildup |
| `intro_sting` | 4 | bong_001.ogg | Login | 0.19s bong — first sound players hear, completely forgettable | Bold signature sting with character, 1-2s |
| `reveal` | 4 | glass_006.ogg | Reveal | 0.13s — too short for generic reveal | Bright chime with moderate sustain, 0.3-0.5s |
| `reveal_legendary` | 4 | impactBell_heavy_001 | Reveal | 1.74s but ALL bass below 4.4kHz, no sparkle/brightness | Deep resonance + bright overtones + shimmer, 1.5-2s |
| `team_auto_fill` | 4 | maximize_008.ogg | Team | Very quiet, barely visible energy in spectrogram | Quick cascading placement sounds, 0.3-0.5s |
| `team_clear` | 4 | minimize_008.ogg | Team | Same — barely audible energy | Satisfying sweep/reset sound, 0.2-0.3s |
| `max_level` | 4 | glass_006.ogg | Collection | 0.13s glass tick for reaching MAX LEVEL — insulting | Grand achievement fanfare, 1-1.5s |
| `pity_milestone` | 4 | glass_003.ogg | Gacha | 0.12s thin chime for pity milestone — no excitement | Building excitement chime, 0.4-0.6s |
| `premium_purchase` | 4 | glass_003.ogg | Currency | 0.12s — premium purchases deserve premium sound | Luxurious sparkle + ka-ching, 0.5-0.8s |
| `heal_buff` | 4 | glass_002.ogg | Battle | 0.12s — too brief for healing/buff visual | Warm restorative shimmer, 0.4-0.6s |
| `denied` | 4 | error_006.ogg | Feedback | 0.55s but all bass, dull and formless | Sharp descending "nope" with mid-range bite, 0.2-0.4s |
| `battle_defeat` | 4 | minimize_001.ogg | Battle | Descending lines but only ~0.27s and very thin harmonics | Somber descending notes, "try again" feeling, 1-1.5s |

---

## MAYBE (38 sounds) — Functional but mediocre

### Score 5 (weak — prioritize replacing these)

| Key | Score | Source | Category | Issue |
|-----|-------|--------|----------|-------|
| `reveal_common` | 5 | glass_001.ogg | Reveal | 0.27s, thin low energy — works for "common" but barely |
| `back_swoosh` | 5 | back_002.ogg | UI | 0.09s click/pop, not really a "swoosh" |
| `pack_select` | 5 | select_002.ogg | UI | 0.04s — practically inaudible |
| `error` | 5 | error_004.ogg | Feedback | Two-part descending but very short (0.10s) |
| `enemy_death` | 5 | impactSoft_medium_002 | Battle | 0.13s soft thud — too gentle for enemy death |
| `skill_activate` | 5 | impactGeneric_light_000 | Battle | 0.15s light impact — skills should feel powerful/magical |
| `wave_start` | 5 | question_001.ogg | Battle | Questioning tone — wrong emotion for "here they come!" |
| `star_earn` | 5 | glass_001.ogg | Battle | 0.12s thin glass — functional tiny chime for star |
| `level_up` | 5 | maximize_002.ogg | Progression | 0.25s ascending sweep — too short for celebration |
| `ascension` | 5 | maximize_001.ogg | Progression | Nearly identical to level_up — should be distinctly grander |
| `character_unlock` | 5 | maximize_004.ogg | Collection | 3-step ascension — not exciting enough for new character |
| `milestone_claim` | 5 | glass_005.ogg | Progression | 0.13s thin chime — underwhelming for milestone |
| `affinity_up` | 5 | glass_005.ogg | Collection | Same 0.13s thin chime — needs warmth for relationship |
| `portal_open` | 5 | maximize_009.ogg | Zombie | 0.21s ascending sweep — too short for dimensional gateway |
| `new_badge` | 5 | question_002.ogg | Zombie | Questioning tone — wrong emotion for achievement |
| `battle_victory` | 5 | confirmation_001.ogg | Battle | 0.28s two-note pattern — WAY too short for victory |
| `guaranteed_sparkle` | 5 | select_006.ogg | Gacha | 1.87s with decay — right length but lacks sparkle/shimmer |
| `reveal_epic` | 5 | glass_004.ogg | Reveal | 0.69s, fullest glass sound — decent but not "epic" exciting |

### Score 6 (acceptable — lower priority to replace)

| Key | Score | Source | Category | Notes |
|-----|-------|--------|----------|-------|
| `button_tap` | 6 | click_003.ogg | UI | 0.01s micro-click — crisp but zero personality |
| `toggle_switch` | 6 | toggle_002.ogg | UI | 0.13s decent toggle but generic |
| `stage_select` | 6 | select_007.ogg | UI | 0.05s bright hit — works but very brief |
| `countdown_tick` | 6 | tick_001.ogg | UI | 0.05s tick — functional but lacks urgency |
| `modal_open` | 6 | open_002.ogg | UI | Ascending sweep — works but generic |
| `skip_animation` | 6 | click_001.ogg | UI | Quick broadband pop — adequate |
| `currency_gain` | 6 | handleCoins2.ogg | Currency | 0.30s coins — feels LESS rewarding than currency_spend (0.76s) |
| `purchase_complete` | 6 | confirmation_004.ogg | Currency | Multi-note confirm — works but not satisfying enough |
| `daily_refresh` | 6 | maximize_003.ogg | Currency | 0.19s ascending sweep — generic |
| `favorite_on` | 6 | pluck_002.ogg | Favorites | Pluck with resonance — decent but no warmth |
| `favorite_off` | 6 | minimize_004.ogg | Favorites | Descending sweep — directionally correct |
| `pull_start` | 6 | metalLatch.ogg | Gacha | Metallic click — functional but doesn't build anticipation |
| `team_slot_in` | 6 | drop_002.ogg | Team | Snap-in — works but not satisfying |
| `team_slot_out` | 6 | drop_004.ogg | Team | Rising pitch unusual for "removal" |
| `idle_collect` | 6 | handleCoins2.ogg | Progression | Same as currency_gain — appropriate reuse |
| `reward_chest` | 6 | doorOpen_2.ogg | Progression | 1.27s creaky open — fits chest but very long |
| `soul_merge` | 6 | metalPot1.ogg | Collection | 1.31s metallic resonance — mystical quality but very long |
| `soul_drain` | 6 | drawKnife1.ogg | Zombie | Scraping metal — right edge but not spooky |
| `register_success` | 6 | confirmation_003.ogg | Login | Stepped ascending — works but generic for big moment |
| `multi_pull_activate` | 6 | maximize_007.ogg | Gacha | Rich ascending sweep — has body but still generic |

---

## KEEP (13 sounds) — Works well for purpose

| Key | Score | Source | Category | Why It Works |
|-----|-------|--------|----------|-------------|
| `button_confirm` | 7 | confirmation_002.ogg | UI | Multi-note stepped melody (0.50s) — satisfying weight for confirmation |
| `screen_transition` | 7 | maximize_005.ogg | UI | Ascending harmonic sweep (0.47s) — good "entering new area" feel |
| `modal_close` | 7 | close_002.ogg | UI | Descending sweep (0.28s) — pairs well with modal_open |
| `notification_pop` | 7 | pluck_001.ogg | UI | Crisp pop (0.10s) with wide spectrum — attention-getting |
| `sort_chime` | 7 | select_004.ogg | UI | Cascading harmonics (0.35s) — musical chime, satisfying for list reorder |
| `card_flip` | 7 | bookFlip2.ogg | Gacha | Papery broadband (0.39s) — perfect physical card-flip character |
| `coffin_open` | 7 | doorOpen_1.ogg | Gacha | Creaky door (0.85s) — zombie coffin theme, atmospheric |
| `critical_hit` | 7 | impactPunch_heavy_003 | Battle | Full-spectrum punch (0.45s) — satisfying impact weight |
| `shield_activate` | 7 | impactMetal_medium_003 | Battle | Metallic ring (0.25s) at 4.4kHz — appropriate for shield |
| `login_slam` | 7 | impactPlate_heavy_002 | Login | Heavy plate impact (0.47s) — dramatic title slam |
| `resurrect_again` | 7 | creak1.ogg | Login | Creaky rising (0.62s) — zombie comedic resurrection, on-theme |
| `currency_spend` | 7 | handleCoins.ogg | Currency | Coin rattling (0.76s) — clear coin-handling character |
| `element_advantage` | 6 | glass_004.ogg | Battle | Fuller glass (0.65s) — adequate indicator for bonus |

---

## Critical Issues by Priority

### P0 — The reveal escalation is completely broken
The rarity reveal sounds are the SOUL of a gacha game. Players judge the entire audio experience by how reveals feel. Current state:

| Rarity | Duration | Frequency Range | Character | Feel |
|--------|----------|----------------|-----------|------|
| Common | 0.27s | <4.4 kHz | Thin glass tick | "...ok" |
| Rare | 0.12s | <4.4 kHz | Briefer glass tick | "wait, was that it?" |
| Epic | 0.69s | <8.8 kHz | Fuller glass | "decent I guess" |
| Legendary | 1.74s | <4.4 kHz | Bass bell thud | "...a bell? where's the sparkle?" |
| Mythic | 1.48s | <4.4 kHz | Bass bell thud | "this sounds the same as legendary" |

**The escalation is backwards in places** — rare is SHORTER than common, and legendary/mythic are bass-heavy impacts that lack any brightness or sparkle. In Genshin Impact, a 5-star pull is an explosion of shimmer, energy, and dramatic musical hit. Our mythic reveal is a muted church bell.

### P1 — Swooshes are broken (tab_whoosh + banner_swipe)
Both mapped to `scroll_XXX.ogg` which are clicking ratchet sounds (12+ discrete clicks). Players swipe between banners and tabs hundreds of times — this will drive them crazy.

### P2 — Celebration moments are too thin
`battle_victory`, `level_up`, `ascension`, `character_unlock`, `max_level` — all under 0.35s, all thin ascending beeps. These are reward moments that should make players feel GOOD. Currently they feel like generic system notifications.

### P3 — Many glass sounds are interchangeable
`glass_001` through `glass_006` are used across 10+ keys but they all sound like the same thin chime at different lengths. No character differentiation between reveal vs milestone vs favorite vs affinity.

---

## Recommendations

### Immediate (re-map within Kenney packs)
Some improvements possible by better Kenney source selection:
- `tab_whoosh` -> try `back_002.ogg` or other non-scroll sounds
- `banner_swipe` -> try `maximize_*` or `minimize_*` sweep sounds
- `filter_click` -> try `switch_001.ogg` or `click_002.ogg` (single click)
- `heartbeat` -> no good option in Kenney packs (need custom)

### Short-term (ElevenLabs regeneration for high-impact slots)
Use ElevenLabs SFX generation for the 18 REPLACE sounds — focus on:
1. All 6 reveal sounds (MOST IMPORTANT)
2. `intro_sting`, `boss_intro`, `battle_victory`, `battle_defeat`
3. `premium_purchase`, `max_level`, `pity_milestone`
4. `tab_whoosh`, `banner_swipe`
5. `heartbeat`, `heal_buff`

### Long-term (SONNISS / Fantasy 200 pack)
For sounds that need real recording quality (coin sounds, metal impacts, environmental sounds), a commercial CC0 pack like SONNISS would provide significantly better source material than Kenney's jam-game samples.

---

## Score Distribution

```
Score 3:  |||            (3 sounds)
Score 4:  |||||||||||||||  (15 sounds)
Score 5:  ||||||||||||||||||  (18 sounds)
Score 6:  ||||||||||||||||||||  (20 sounds)
Score 7:  ||||||||||||    (12 sounds)
Score 8+: |              (1 sound)
```

Median: 5. The library is mediocre-functional overall — adequate for a prototype but not for a premium gacha game.
