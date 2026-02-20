# Character Audio Assets for Gacha Games

> Last updated: 2026-02-14

## Key Findings

- **AAA gacha games ship 50-150+ voice lines per character** across profile, combat, exploration, and social categories, in up to 4 languages (CN/EN/JP/KR), making full voice acting a massive ongoing production cost
- **Indie/small-team games have viable alternatives**: AI voice generation (ElevenLabs from $5/mo), open-source TTS (Bark, XTTS-v2), freelance non-union VA ($100-500/character for short scripts), or text-only with expressive SFX
- **AI SFX generation has matured**: Tools like ElevenLabs Sound Effects, OptimizerAI ($10-65/mo), and open-source Meta AudioCraft can procedurally generate combat sounds, UI feedback, and ambient audio from text prompts
- **OGG Vorbis/Opus are the recommended mobile formats**: 75%+ size reduction vs WAV, no looping gaps (unlike MP3), broadly supported by game engines; keep audio under 15-20% of total app size
- **Legal landscape is shifting fast**: SAG-AFTRA's 2025 Interactive Media Agreement sets AI voice protections; the NO FAKES Act (2025) proposes federal right-of-publicity for voice likenesses; commercial AI voice use requires proper licensing
- **Asset delivery strategy matters**: On-demand audio download via CDN or Play Asset Delivery reduces initial install size; lazy-load character voice packs per character unlock
- **See also**: `/Users/work2021/gyatt-games/ops/research/ai-voice-agents-for-games.md` for detailed platform comparisons of real-time AI voice APIs (ElevenLabs, Inworld, Fish Audio, etc.)

---

## 1. Types of Character Audio Assets

Gacha games typically include several categories of audio per character. The categories below are modeled on Genshin Impact and Honkai: Star Rail, which represent the industry gold standard, but scale up or down based on production budget.

### 1.1 Profile / Menu Voice Lines

These play in character profile screens, menus, and social contexts. They build personality and attachment.

| Category | Description | Typical Count |
|---|---|---|
| **Hello** | Plays on first character acquisition | 1 |
| **Chat / Idle** | Random lines when standing idle on overworld | 3-5 |
| **Weather Reactions** | Lines triggered by rain, snow, wind, etc. | 3-6 |
| **Time of Day** | Good morning, good afternoon, good night, etc. | 3-6 |
| **About Self** | Character talks about their personality, backstory | 3-5 |
| **About Others** | Character comments on other roster characters | 7-12+ |
| **About the Vision/Path** | Character reflects on their element or archetype | 1-2 |
| **Hobbies / Interests** | Favorite food, least favorite food, hobbies, troubles | 4-6 |
| **Something to Share** | Lore-adjacent flavor dialogue | 1-2 |
| **Birthday** | Special line on player's birthday | 1 |
| **Feelings About You** (affection tiers) | Unlock as friendship/bond level increases | 3-6 |

**Typical total per character (profile):** 30-60 lines

### 1.2 Combat Voice Lines

These play during gameplay and are critical for game feel. Short, punchy, and frequently heard.

| Category | Description | Typical Count |
|---|---|---|
| **Normal Attack** | Grunts, shouts during basic attacks | 3-5 variations |
| **Elemental Skill / Active Skill** | Named ability call-outs | 2-3 per skill |
| **Elemental Burst / Ultimate** | High-energy signature move lines | 2-3 |
| **Sprint / Dash** | Effort sounds during movement abilities | 1-2 |
| **Jump** | Short exertion sounds | 1-2 |
| **Hit / Damage Taken** | Pain reactions on taking damage | 3-5 |
| **Heavy Hit** | Larger damage reactions | 1-2 |
| **Fallen / Defeated** | Death/KO lines | 2-3 |
| **Low HP Warning** | Character signals they are in danger | 1-2 |
| **Ally Low HP** | Reacts to teammate in trouble (co-op) | 1 |
| **Victory / Battle End** | Celebration or relief lines | 2-3 |
| **Swap In / Tag In** | Lines when switching to this character | 2-3 |

**Typical total per character (combat):** 25-40 lines

### 1.3 Exploration / Interaction Voice Lines

| Category | Description | Typical Count |
|---|---|---|
| **Opening Chest / Treasure** | React to finding loot | 2-3 |
| **Puzzle Solved** | Acknowledge completing a puzzle | 1-2 |
| **Climbing** | Effort sounds during traversal | 1-3 |
| **Gliding / Flying** | Reactions to aerial traversal | 1-2 |
| **Environmental Interaction** | Touching objects, gathering materials | 1-2 |

**Typical total per character (exploration):** 6-12 lines

### 1.4 Gacha / Summon Voice Lines

| Category | Description | Typical Count |
|---|---|---|
| **Summon Introduction** | Plays when character is first pulled | 1-2 |
| **Duplicate / Constellation** | Line for pulling a dupe (upgrade system) | 1 |
| **Wish / Banner Featured** | Special line used in gacha animation | 1 |

**Typical total (gacha-specific):** 2-4 lines

### 1.5 Story / Quest Voice Lines

Fully voiced story quests are a separate category that can add hundreds or thousands of lines per character across the game's lifetime. These are typically:
- Recorded in batches per content update
- Only available in some language tracks (e.g., JP-only at launch, EN added later)
- The largest single driver of voice production costs

**Genshin Impact reference point:** Nahida (Archon character) has ~1,400 total voiced lines. Albedo has 900+ lines of dialogue. Typical non-Archon characters: 200-500 total lines across all categories and quests.

### 1.6 Non-Voice Character Audio (SFX)

| Category | Examples |
|---|---|
| **Footsteps** | Surface-dependent (grass, stone, metal, water) |
| **Weapon SFX** | Swing, impact, projectile launch/hit |
| **Skill SFX** | Element-specific effects (fire whoosh, ice crack, lightning crackle) |
| **UI Sounds** | Character selection click, level-up chime, constellation unlock |
| **Ambient / Idle SFX** | Character-specific ambient sounds (clinking armor, rustling pages) |
| **Summon / Pull SFX** | Banner animation sound design (builds anticipation) |

---

## 2. Sourcing Audio for Indie / Small-Team Gacha Games

### 2.1 Approach Tiers

| Tier | Voice Strategy | SFX Strategy | Est. Cost (Launch, 10-20 chars) | Quality |
|---|---|---|---|---|
| **S-Tier (AAA)** | Professional union VA, 4 languages | Custom foley + orchestral | $500K-2M+ | Genshin-level |
| **A-Tier (Mid-budget)** | Professional non-union VA, 1-2 languages | Mix of custom + licensed packs | $20K-100K | Arknights-level |
| **B-Tier (Indie+)** | AI-generated voices + selective freelance VA for key chars | AI-generated SFX + procedural + asset packs | $1K-10K | Competitive indie |
| **C-Tier (Solo dev)** | Text-only with typed-text SFX or mumble speech | Free asset packs + sfxr/jsfxr procedural | $0-500 | Functional |
| **Hybrid** | Key characters get VA, others get AI voices or text-only | Mix of AI + packs | $2K-20K | Strategic |

### 2.2 Freelance Voice Actors

**Where to find them:**
- **Casting Call Club** -- Active community, many newer actors willing to work with indie budgets, some seasoned pros
- **Fiverr / Upwork** -- Wide price range, fast turnaround; prices as low as $20 per 1,000 words on the low end
- **Voices.com / Voice123** -- More professional, higher rates
- **Direct outreach** -- Best for ongoing relationships; avoids platform fees (often 20%)

**Cost expectations:**
- **Non-union freelance**: $100-500 per character for a short script (30-50 lines)
- **Semi-professional**: $200-350/hour, minimum 2-4 hours
- **SAG-AFTRA union rate**: ~$1,000 per 4-hour session (covers ~300 lines or 3,000 words)
- **Full SAG-AFTRA 2025 rates**: Compounded 15.17% increase upon ratification + 3% annual increases through 2027

**Key considerations:**
- Budget VA quality varies enormously; always request audition samples
- Home studio quality matters -- require decent mic and acoustic treatment
- Non-union actors provide more flexible terms and pricing
- Consider casting one VA for multiple minor characters (common industry practice, used in Arknights)

### 2.3 AI Voice Generation

**For detailed platform comparison, see:** `/Users/work2021/gyatt-games/ops/research/ai-voice-agents-for-games.md`

**Summary of top options for character voice lines (2025-2026):**

| Platform | Type | Cost | Best For | Key Limitation |
|---|---|---|---|---|
| **ElevenLabs** | Commercial API | $5-99/mo | Highest realism, emotion depth | Credits consumed per character of text |
| **PlayHT** | Commercial API | $31/mo+ | Multilingual (142 languages), custom pronunciations | Higher price floor |
| **Fish Audio** | Commercial API | $5.50/mo+ | Emotion control (48+ tags), cost efficiency | CC-BY-NC on open weights |
| **Bark** (Suno) | Open source | Free (self-hosted) | Expressive, emotional, includes laughter/breathing | No custom voice cloning natively; GPU required |
| **XTTS-v2** (Coqui) | Open source | Free (self-hosted) | Voice cloning from 6s of audio, 17 languages | Coqui AI shut down Dec 2025; community forks only |
| **Replica Studios** | Commercial | Enterprise pricing | SAG-AFTRA licensed AI voices | Ceased operations in 2026 |

**Practical notes for gacha character voices:**
- AI voices work well for short, expressive lines (battle cries, idle chatter)
- Longer story dialogue may still sound flat or repetitive with current AI
- Mix approaches: AI for bulk lines, human VA for signature/emotional moments
- Pre-generate and review all lines (do not use real-time generation for shipped character VO)
- Always generate multiple takes and select the best one

### 2.4 The "Mumble Speech" / Gibberish Voice Approach

Some games use stylized non-language vocalizations instead of real dialogue:
- **Animal Crossing** style: synthesized gibberish that conveys tone
- **Undertale** style: per-character text beep patterns
- **Celeste** style: short emotive sounds (sighs, gasps, laughs) paired with text

This approach is budget-friendly, avoids localization costs entirely, and can be charming when executed well. It works for stylized or pixel-art gacha games but may feel out of place in anime-style productions where players expect Japanese VA.

---

## 3. SFX Generation Tools & Approaches

### 3.1 AI-Powered SFX Generators

| Tool | Cost | Output Quality | Key Features |
|---|---|---|---|
| **ElevenLabs Sound Effects** | Included in paid plans | High | Text-to-SFX, royalty-free, integrated with voice platform |
| **OptimizerAI** | $10-65/mo | High | 44.1kHz stereo, up to 60s, monster voice generation, style filters (8-bit, horror, sci-fi) |
| **MakeSFX** | Free tier + paid | Good | Fast generation, game-focused presets |
| **LoudMe** | Free tier + paid | Good | Hyper-realistic sound effects |
| **Meta AudioCraft (AudioGen)** | Free (open source) | High | Text-to-SFX, open weights, trained on public sound effects |

### 3.2 Procedural / Retro SFX Generators

| Tool | Cost | Best For |
|---|---|---|
| **sfxr / jsfxr** | Free | 8-bit/chiptune SFX (coin pickup, laser, explosion, jump) |
| **bfxr** | Free | Extended sfxr with more waveforms and filters |
| **Houdini** (procedural audio) | Paid (indie license available) | Complex procedural soundscapes, engine integration |

### 3.3 Royalty-Free SFX Libraries

| Source | Cost | Size | Notes |
|---|---|---|---|
| **SONNISS GameAudioGDC** | Free | Thousands of files annually | Released yearly at GDC, royalty-free, no attribution |
| **Freesound.org** | Free | 500K+ sounds | CC licenses vary (check per file) |
| **itch.io sound effects** | Free-$50 | Varies | Game-focused packs, many free options |
| **Mixkit** | Free | Curated library | Royalty-free under Mixkit License |
| **Pixabay Sound Effects** | Free | Large | Royalty-free for commercial use |
| **Zapsplat** | Free (with attribution) / $36/yr | 19K+ sounds | WAV + MP3, attribution-free on paid tier |
| **Envato Elements** | $16.50/mo | Massive | Commercial license included, broad library |

### 3.4 Audio Middleware for Implementation

| Middleware | Free Tier | Best For | Mobile Support |
|---|---|---|---|
| **FMOD** | Free under $500K budget | Indie to mid-size; intuitive workflow | iOS, Android |
| **Wwise** | Free under $200K budget | Larger projects; granular audio control | iOS, Android |
| **Unity Audio** | Included with Unity | Simple projects; no extra tooling | Native |

FMOD and Wwise handle platform-specific codec selection, memory management, and CPU scheduling automatically, which is critical for mobile performance.

---

## 4. Audio File Formats & Mobile Delivery Best Practices

### 4.1 Format Recommendations

| Format | Use Case | Compression vs WAV | Notes |
|---|---|---|---|
| **OGG Vorbis** | Music, long voice lines, loops | ~75-80% smaller | No looping gap (unlike MP3); well-supported by game engines |
| **Opus** | Short voice lines, SFX, low-bitrate needs | ~80-90% smaller | Best quality at low bitrates (<100 kbps); 50% more efficient than older codecs |
| **AAC** | Music streaming, iOS-native needs | ~75% smaller | Better than MP3 at same bitrate; native on iOS/Android |
| **WAV** | Source files, development only | Baseline (uncompressed) | Do not ship uncompressed WAV in production builds |
| **MP3** | Legacy only -- avoid | ~75% smaller | Looping gap issue; inferior quality per bit to OGG/Opus |

**Key rules:**
- Never ship WAV in production -- always compress
- Avoid MP3 for looping audio (music, ambient) due to decoder gap
- Target 15-20% maximum of total app size for audio
- Use Opus for voice lines at 48-64 kbps for excellent quality at minimal size
- Use OGG Vorbis for music at 96-128 kbps

### 4.2 Compression Guidelines

- Compression rates up to 60% are achievable without perceptible quality loss
- Voice lines: 48-64 kbps mono Opus -- excellent intelligibility, tiny file size
- SFX: 64-96 kbps OGG Vorbis -- preserves transient detail
- Music/BGM: 96-128 kbps OGG Vorbis -- good quality for mobile speakers/headphones
- Sample rate: 44.1 kHz for music, 22.05 kHz acceptable for short voice clips and SFX

### 4.3 Delivery Architecture for Gacha Games

Gacha games continuously add new characters, each with their own voice packs. Smart delivery is essential:

**Initial Install (keep small):**
- Core UI sounds, system SFX, tutorial audio only
- Target <100 MB audio in initial download

**On-Demand Download:**
- Character voice packs downloaded when character is acquired or viewed
- Use asset bundles grouped by character (all voice lines for one character = one bundle)
- Lazy-load story quest audio per chapter/episode

**Implementation options:**
- **Google Play Asset Delivery (PAD)**: On-demand mode for Android; 4.7% retention improvement and 21% crash reduction vs third-party CDN (Google case study)
- **CDN-based delivery**: CloudFront, Cloudflare R2, or similar; cache audio assets at edge for low-latency download
- **Background pre-fetch**: Download voice packs for characters on the current banner during idle time

**Size budgeting per character:**
- 50 voice lines at 48 kbps Opus, ~3 seconds average = ~900 KB per language
- 4 languages = ~3.6 MB per character (voice only)
- 20 characters at launch = ~72 MB total voice data (manageable as on-demand download)
- SFX per character (weapon, skills, footsteps): ~500 KB-1 MB additional

### 4.4 Streaming vs Pre-loaded

- **Pre-load combat audio**: Combat SFX and voice lines MUST be pre-loaded to avoid latency hitches during gameplay
- **Stream story dialogue**: Long story/quest voice lines can be streamed or downloaded on-demand since there is no real-time latency requirement
- **Adaptive streaming**: 65% of mobile users prefer apps that adaptively stream audio; consider quality tiers based on connection speed
- **Battery impact**: Games with compact audio load ~50% faster and reduce battery consumption by ~15%

---

## 5. Cost Structure Comparison

### 5.1 Cost Per Character (Voice Lines Only)

Assumptions: 50 core voice lines per character (profile + combat + exploration + gacha summon), single language.

| Approach | Cost Per Character | Cost for 20 Characters | Ongoing Cost (per new char) |
|---|---|---|---|
| **Union VA (SAG-AFTRA)** | $1,000-2,000 | $20K-40K | Same per character |
| **Non-union freelance (pro)** | $200-500 | $4K-10K | Same per character |
| **Non-union freelance (budget)** | $50-150 | $1K-3K | Same per character |
| **ElevenLabs (AI)** | $5-20 (credits) | $100-400 | Marginal (credit cost) |
| **Bark/XTTS (self-hosted AI)** | $0 (GPU compute only) | $0 + GPU cost | GPU compute |
| **Text-only (no voice)** | $0 | $0 | $0 |

### 5.2 SFX Budget

| Approach | Upfront Cost | Per-Character Cost | Notes |
|---|---|---|---|
| **Free asset packs (SONNISS, Freesound)** | $0 | $0 | May need editing/mixing |
| **AI SFX generation (OptimizerAI)** | $10-65/mo | ~$1-5 per character | Unique, custom SFX from text prompts |
| **Paid asset packs (Envato, Unity Store)** | $50-500 | $0 (reuse library) | Broad coverage, professional quality |
| **Custom foley recording** | $1,000-5,000+ | $200-500 | Highest quality, most unique |
| **sfxr/jsfxr (procedural)** | $0 | $0 | Best for retro/stylized games only |

### 5.3 Middleware & Tools

| Tool | Indie Cost | Notes |
|---|---|---|
| **FMOD** | Free (<$500K revenue) | Industry standard, excellent mobile support |
| **Wwise** | Free (<$200K revenue) | More powerful, steeper learning curve |
| **Audacity** | Free | Audio editing, format conversion |
| **ffmpeg** | Free | Batch format conversion, compression |

---

## 6. Legal Considerations

### 6.1 AI-Generated Voice Lines

**Copyright:**
- Under current U.S. law, AI-generated audio lacks a "human author" and is therefore **not copyrightable** by itself
- Works created by humans WITH AI assistance may qualify for copyright if human creative input is sufficient
- This means competitors could theoretically replicate your AI voice lines without infringement

**Commercial licensing requirements:**
- Must satisfy two conditions: (1) rights to use the voice model, (2) rights to the text/script being voiced
- Paid tiers on ElevenLabs, PlayHT, etc. include commercial use licenses
- Open-source models (Bark) are generally permissive but check licenses per model
- Fish Audio open weights are **CC-BY-NC** -- cannot use commercially without a separate agreement

**Voice likeness / Right of Publicity:**
- If an AI voice resembles a real person, that person's Right of Publicity applies
- The person can sue even if you did not intend to mimic them
- Use platform-provided synthetic voices or create clearly original voice profiles
- Never clone a real person's voice without explicit written consent and a commercial license

### 6.2 The SAG-AFTRA 2025 Interactive Media Agreement

- Ratified by 95.04% of SAG-AFTRA members
- **AI protections**: Consent and disclosure required for digital voice replica use; performers can suspend consent during strikes
- **Compensation**: $1,000 per 4-hour session / 300 lines; compounded 15.17% increase + 3% annual bumps through 2027
- **Scope**: Applies to union voice actors working on games; non-union and AI-only projects are outside SAG-AFTRA jurisdiction but still subject to state/federal law
- **Implication for indie devs**: If you hire ANY SAG-AFTRA actor, the entire project may fall under union jurisdiction; consult legal counsel

### 6.3 The NO FAKES Act (2025)

- Bipartisan federal bill establishing a right of publicity specifically for AI-generated voice/visual likenesses
- **Damages**: $5,000 statutory per violation (individuals), $25,000 per violation (entities)
- **Duration**: Rights do not expire upon death of the individual
- **Exceptions**: News, documentary, historical, public interest uses
- **Supported by**: SAG-AFTRA, Disney, Google, Amazon, OpenAI, RIAA, Warner Music
- **Status**: Reintroduced in Senate (2025); not yet enacted as of February 2026
- **Preemption**: Would preempt state right-of-publicity laws for digital replicas specifically

### 6.4 Practical Legal Recommendations for Indie Games

1. **Use platform-provided stock/synthetic voices** -- no real-person likeness risk
2. **Keep records** of which AI tool, model version, and settings generated each voice line
3. **Read the TOS** of your AI voice provider -- ElevenLabs reportedly claims perpetual rights over voice data
4. **If using freelance VA**: Get a written work-for-hire agreement covering commercial use, perpetual license, and derivative works
5. **If using AI voice cloning**: Get explicit written consent from the voice source + a commercial use license
6. **Do not use AI to replicate a famous voice actor's performance** -- right-of-publicity liability regardless of whether you use their name
7. **State laws vary**: California, New York, and several other states already have voice likeness protections; 12+ states introduced voice cloning legislation in 2025

---

## 7. Notable Games & Examples

### 7.1 AAA Gacha Audio Standards

**Genshin Impact (HoYoverse)**
- 4 fully-voiced languages: CN, EN, JP, KR
- Top characters: 900-1,400+ total lines (Nahida, Albedo, Zhongli)
- Typical character: 200-500 lines across all categories
- Full combat VO, exploration VO, profile VO, story quest VO
- Industry benchmark for gacha voice production

**Honkai: Star Rail (HoYoverse)**
- Same 4-language approach as Genshin
- ~20+ profile voice lines per character visible in Data Bank
- Combat and exploration VO triggered in-game only
- Story missions fully voiced

**Fate/Grand Order (Lasengle/TYPE-MOON)**
- JP fully voiced; limited EN VO
- Characters get new voice lines with story updates, seasonal events, bond level increases
- Voice lines are a major character attachment driver

**Arknights (Hypergryph)**
- Originally JP-only VO; incrementally adding CN, KR, EN
- Uses same VA for multiple minor characters (cost management)
- EN dub production impacted by 2024-2025 SAG-AFTRA strike
- Demonstrates that partial/incremental VO is viable even for major titles

### 7.2 Indie / Budget Approaches

**Limbus Company (Project Moon)**
- Indie-scale team, gacha mechanics
- Selective voice acting -- not fully voiced
- Strong art direction compensates for limited VO budget

**Many successful indie gacha games use text-only dialogue** with quality BGM and SFX to establish atmosphere, proving that full voice acting is not a hard requirement for player engagement -- though it is increasingly expected in the competitive anime-style gacha market.

---

## 8. Trends & Predictions

### Growing Trends
- **AI voice as standard for indie**: Sub-$10/month tools will make it negligent NOT to include some form of character voice, even for solo devs
- **Hybrid VA + AI pipelines**: Key characters get human VA; supporting cast and early-game characters use AI, upgraded to human VA if popular
- **On-demand voice pack delivery**: Characters ship text-only; voice packs download in background after pull, reducing install size
- **AI dubbing for localization**: Tools like ElevenLabs Dubbing enable cost-effective multi-language voice from a single recorded performance
- **Emotion-tagged AI voices**: Fish Audio's 48+ emotion tags enable granular control that was previously only possible with human direction
- **Procedural SFX replacing stock libraries**: AI tools generate unique, game-specific sounds rather than recycling the same library everyone uses

### Declining Trends
- **Text-only in premium-priced gacha**: Player expectations are rising; text-only dialogue is increasingly seen as a budget signal
- **MP3 as a game audio format**: Being replaced by OGG Vorbis and Opus across all engines
- **Single-language VO**: Global gacha market demands at minimum JP + EN; AI dubbing makes multi-language more accessible
- **Coqui/XTTS as a platform**: Company shut down December 2025; community forks exist but long-term maintenance uncertain
- **Replica Studios**: Ceased operations 2026 despite SAG-AFTRA partnership

### Predictions for 2026-2027
- Federal voice likeness protection (NO FAKES Act or similar) likely to pass, creating clearer rules for AI voice use in games
- Real-time AI voice generation may enable dynamic NPC dialogue in gacha games (not just pre-recorded lines)
- AI-generated character "voice skins" (alternate voice styles for a character) could become a monetization vector
- Audio quality expectations for gacha games will continue converging with console/PC standards

---

## Sources

- [Voice Acting Club - Indie Rate Guide](https://voiceactingclub.com/rates/)
- [Gamedeveloper.com - Indie Dev Guide to Hiring Voice Actors](https://www.gamedeveloper.com/audio/q-a-an-indie-dev-s-guide-to-hiring-casting-and-directing-voice-actors)
- [ElevenLabs - AI Voice for Games](https://elevenlabs.io/use-cases/gaming)
- [ElevenLabs - Pricing](https://elevenlabs.io/pricing)
- [ElevenLabs - Sound Effects Generator](https://elevenlabs.io/sound-effects)
- [ElevenLabs - Best AAA Video Game SFX Tools 2025](https://elevenlabs.io/blog/best-aaa-video-game-sound-effects-tools-2024-enhance-your-game-design)
- [PlayHT - AI Voice Generator](https://play.ht/)
- [Bark (Suno) - GitHub](https://github.com/suno-ai/bark)
- [Resemble AI - Best Open Source TTS Models 2025](https://www.resemble.ai/best-open-source-text-to-speech-models/)
- [Flexprice - ElevenLabs Pricing Breakdown 2026](https://flexprice.io/blog/elevenlabs-pricing-breakdown)
- [OptimizerAI - AI Sound Effect Generator](https://www.optimizerai.xyz/)
- [Meta AudioCraft](https://ai.meta.com/resources/models-and-libraries/audiocraft/)
- [sfxr.me - jsfxr Online SFX Generator](https://sfxr.me/)
- [SONNISS - GameAudioGDC Royalty Free SFX](https://sonniss.com/gameaudiogdc/)
- [Moldstud - Optimizing Audio Assets for Mobile Games](https://moldstud.com/articles/p-optimizing-audio-assets-for-enhanced-performance-in-mobile-game-development)
- [Audiokinetic - Codec Selection Guide](https://www.audiokinetic.com/en/blog/a-guide-for-choosing-the-right-codec/)
- [HitPaw - Opus vs AAC 2026](https://www.hitpaw.com/other-audio-formats-tips/opus-vs-aac.html)
- [Google Play Asset Delivery](https://developer.android.com/guide/playcore/asset-delivery)
- [Genshin Impact Wiki - Voice-Over](https://genshin-impact.fandom.com/wiki/Voice-Over)
- [GameRant - Genshin Characters by Voice Line Count](https://gamerant.com/genshin-impact-characters-with-most-voice-lines-chart/)
- [Honkai Star Rail Wiki - Character Voice-Overs](https://honkai-star-rail.fandom.com/wiki/Category:Character_Voice-Overs)
- [SAG-AFTRA - 2025 Interactive Media Video Game Agreement](https://www.sagaftra.org/contracts-industry-resources/interactive/2025-interactive-media-video-game-agreement)
- [Variety - Video Game Actors Contract Ratified](https://variety.com/2025/gaming/news/video-game-actors-strike-contract-ratified-sag-aftra-1236451291/)
- [SAG-AFTRA - Replica Studios AI Voice Agreement](https://www.sagaftra.org/sag-aftra-and-replica-studios-introduce-groundbreaking-ai-voice-agreement-ces)
- [Congress.gov - NO FAKES Act 2025](https://www.congress.gov/bill/119th-congress/senate-bill/1367/all-info)
- [Berkeley Tech Law Journal - Legal Challenges of Voice Cloning](https://btlj.org/2025/06/from-training-data-to-ai-covers-the-legal-challenges-of-voice-cloning/)
- [Kukarella - AI Voice Commercial Use Guide](https://www.kukarella.com/resources/text-to-speech/ai-voice-commercial-use-a-simple-guide-to-copyright-and-licensing)
- [Wikipedia - 2024-2025 SAG-AFTRA Video Game Strike](https://en.wikipedia.org/wiki/2024%E2%80%932025_SAG-AFTRA_video_game_strike)
- [Generalist Programmer - FMOD Unity Tutorial 2025](https://generalistprogrammer.com/tutorials/fmod-unity-complete-game-audio-integration-tutorial)
- [Generalist Programmer - Wwise Tutorial 2025](https://generalistprogrammer.com/tutorials/wwise-complete-game-audio-middleware-tutorial)
- [The Game Audio Co - Wwise or FMOD Guide](https://www.thegameaudioco.com/wwise-or-fmod-a-guide-to-choosing-the-right-audio-tool-for-every-game-developer)
