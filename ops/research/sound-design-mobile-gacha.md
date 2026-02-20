# Sound Design & Audio Best Practices for Mobile Gacha Games

**Research Date:** 2026-02-14
**Scope:** Sound design psychology, implementation patterns, and coding best practices for a mobile gacha game built with React Native / Expo.

---

## Table of Contents

- [Area 1: Sound Design Best Practices](#area-1-sound-design-best-practices)
  - [1.1 When Sounds Should Trigger](#11-when-sounds-should-trigger)
  - [1.2 Types of Sounds](#12-types-of-sounds)
  - [1.3 Length and Duration Guidelines](#13-length-and-duration-guidelines)
  - [1.4 Gacha-Specific Sound Psychology](#14-gacha-specific-sound-psychology)
  - [1.5 Volume Mixing and Layering](#15-volume-mixing-and-layering)
  - [1.6 Silence and Negative Space](#16-silence-and-negative-space)
- [Area 2: Coding Best Practices](#area-2-coding-best-practices)
  - [2.1 Audio Libraries for React Native](#21-audio-libraries-for-react-native)
  - [2.2 Performance Considerations](#22-performance-considerations)
  - [2.3 Audio File Formats](#23-audio-file-formats)
  - [2.4 Architecture Patterns](#24-architecture-patterns)
  - [2.5 User Preferences and Accessibility](#25-user-preferences-and-accessibility)
  - [2.6 Common Pitfalls](#26-common-pitfalls)

---

# Area 1: Sound Design Best Practices

## 1.1 When Sounds Should Trigger

Every meaningful user action or game event should have an associated audio cue. The goal is to provide immediate feedback that confirms the player's action was registered and to reinforce the emotional tone of the moment. Below is a comprehensive mapping of events to sound triggers.

### UI Interactions

| Event | Sound Type | Priority | Notes |
|-------|-----------|----------|-------|
| Button tap (primary) | Short click/tap | High | Must feel instant and responsive |
| Button tap (secondary) | Softer click | Medium | Menus, settings, back buttons |
| Navigation / screen transition | Swoosh or slide | Medium | Direction-aware (left/right swoosh) |
| Tab switch | Light tap + subtle tone | Medium | Differentiate from button taps |
| Modal open | Rising tone or pop | Medium | Signals new context layer |
| Modal close / dismiss | Descending tone or soft whoosh | Low | Brief, non-intrusive |
| Toggle on/off | Distinct binary sounds | Medium | Two clearly different tones |
| Scroll / swipe | None or very subtle | Low | Avoid fatigue on repeated actions |
| Long press | Subtle charging/hold tone | Low | Feedback that hold is registering |
| Text input | None | - | Rely on system keyboard sounds |

### Gacha Pull Moments (Critical Path)

| Phase | Sound Type | Priority | Notes |
|-------|-----------|----------|-------|
| Pull button press | Satisfying "commit" sound | Critical | Point of no return feel |
| Currency deduction | Coin/gem spend sound | High | Reinforces value exchange |
| Animation wind-up | Rising tension loop | Critical | Builds anticipation |
| Spinning/orb phase | Rhythmic escalating pattern | Critical | Slot machine mechanics |
| Rarity reveal (color shift) | Distinct stinger per tier | Critical | Most important sound in the game |
| Character splash art | Triumphant fanfare (scaled by rarity) | Critical | Emotional payoff |
| Skip animation | Quick summary chime | Medium | Respects player time |
| Multi-pull results | Individual reveal + summary | High | Each card gets brief reveal |

### Battle/Combat Events

| Event | Sound Type | Priority |
|-------|-----------|----------|
| Attack hit | Impact SFX | High |
| Critical hit | Amplified impact + stinger | High |
| Skill activation | Unique per-skill SFX | High |
| Ultimate/special ability | Cinematic SFX sequence | Critical |
| Damage taken | Hit feedback + screen shake | High |
| Heal/buff applied | Positive chime/shimmer | Medium |
| Debuff applied | Negative tone/distortion | Medium |
| Enemy defeated | Satisfying destruction SFX | Medium |
| Wave/round clear | Brief victory sting | Medium |
| Battle victory | Victory fanfare | High |
| Battle defeat | Somber/failure tone | High |

### Reward and Achievement

| Event | Sound Type | Priority |
|-------|-----------|----------|
| Loot drop | Coin/treasure sound | Medium |
| Level up | Ascending fanfare | High |
| Achievement unlocked | Distinctive achievement chime | High |
| Daily login reward | Warm welcome chime | Medium |
| Milestone reached | Grand fanfare | High |
| Currency received | Coin collection sound | Medium |
| New character obtained | Character-specific intro | High |

### Error and System States

| Event | Sound Type | Priority |
|-------|-----------|----------|
| Error / invalid action | Short negative buzz/tone | High |
| Insufficient currency | Denied/blocked sound | High |
| Connection lost | Warning tone | Medium |
| Notification received | Distinct notification chime | Medium |
| Timer complete | Alarm or completion chime | Medium |
| Stamina full | Attention-grabbing ping | Medium |

---

## 1.2 Types of Sounds

### Category Breakdown

#### 1. UI Sounds
Short, clean audio cues that accompany interface interactions. These should feel consistent and form a cohesive "sonic identity" for the app.

- **Clicks and taps**: 50-150ms. Crisp, clean tones. Think of a soft xylophone tap or digital click.
- **Swooshes**: 150-300ms. Used for transitions, sliding panels, page navigation.
- **Confirmations**: 200-400ms. Positive tonal sound for successful actions (purchase complete, settings saved).
- **Denials/errors**: 200-300ms. Clearly distinct from confirmations. Lower pitch, slightly dissonant.
- **Pops and bubbles**: 50-100ms. For small UI elements appearing (tooltips, badges, notifications).

All UI sounds should share a consistent tonal palette. Pick a key/scale and keep all UI sounds within it so the interface feels harmonious.

#### 2. Gacha-Specific Sounds
The most critical audio category. These sounds directly impact monetization by reinforcing the dopamine loop.

- **Pull charging sound**: 500ms-2s rising tone that builds anticipation as the player commits to a pull.
- **Spinning/rolling loop**: 2-5s rhythmic pattern that mirrors slot machine mechanics. Tempo should subtly accelerate.
- **Rarity stingers**: 500ms-2s distinctive sounds for each rarity tier:
  - **Common (R)**: Simple, brief chime. Neutral tone. Single note.
  - **Rare (SR)**: Slightly richer sound with a small harmonic shimmer. Two-note phrase.
  - **Super Rare (SSR)**: Full chord with sparkle effects. Three-note ascending phrase.
  - **Ultra Rare/Legendary (UR)**: Cinematic hit with reverb, orchestral swell, and dramatic impact. Multi-layered with unique character.
- **Multi-pull summary**: Quick ascending scale as results are tallied.
- **Pity/guarantee indicator**: Subtle audio cue when approaching pity threshold.

#### 3. Background Music (BGM)
Looping tracks that set the emotional tone for different game contexts.

- **Main menu/lobby theme**: Warm, inviting, moderate energy. Sets the "home" feeling.
- **Gacha/summoning screen**: Mysterious, anticipatory. Builds excitement before pulls.
- **Battle themes**: High energy, driving rhythm. May have intensity layers.
- **Story/dialogue BGM**: Atmospheric, unobtrusive. Supports narrative without competing.
- **Victory/results BGM**: Triumphant, celebratory.
- **Event/limited-time BGM**: Creates urgency and exclusivity.

#### 4. Ambient Sounds
Environmental audio that adds depth and immersion.

- **Menu ambience**: Subtle atmospheric pad or environmental sound.
- **Location-specific ambience**: Wind, water, crowd noise depending on game setting.
- **Idle screen ambience**: Very subtle, almost subliminal presence.

#### 5. Voice Lines and Character Sounds
Recorded character audio that builds emotional attachment.

- **Gacha obtain voice line**: Character introduces themselves when pulled. A key moment.
- **Battle voice lines**: Attack calls, skill names, victory quotes.
- **UI interaction voice**: Menu greetings, team selection confirmations.
- **Idle/home screen voice lines**: Casual dialogue when visiting character screens.

#### 6. Haptic Feedback Pairing
Sound and haptic feedback should be treated as a unified experience. Key pairing points:

| Sound Event | Haptic Type | Platform Notes |
|-------------|-------------|----------------|
| Button tap | Light impact | iOS: `.light`, Android: `HapticFeedbackConstants.KEYBOARD_TAP` |
| Gacha pull commit | Medium impact | iOS: `.medium`, Android: `CLICK` |
| Rarity reveal (high) | Heavy impact + notification | iOS: `.heavy` + notification, Android: custom pattern |
| Critical hit | Sharp impact | iOS: `.rigid`, Android: custom |
| Error/denied | Double tap (negative) | iOS: `.notificationError`, Android: `REJECT` |
| Achievement | Success notification | iOS: `.notificationSuccess`, Android: custom |

**Haptic design principles:**
- Less is more. Over-vibrating numbs the player and becomes annoying.
- Always pair haptic with audio so the feedback feels unified.
- Provide user control (On/Minimal/Off).
- Implement fallback: if a haptic effect is not supported on a device, fail silently.
- iOS offers more nuanced haptic control via the Taptic Engine; Android varies by device.

---

## 1.3 Length and Duration Guidelines

### Sound Effect Duration Reference

| Sound Category | Duration Range | Notes |
|----------------|---------------|-------|
| UI tap/click | 30-100ms | Must feel instant. No perceptible delay. |
| UI swoosh/transition | 150-400ms | Match animation duration. |
| UI confirmation | 200-500ms | Brief but recognizable. |
| UI error/denial | 150-300ms | Short, immediately identifiable. |
| Gacha pull button press | 100-300ms | Satisfying but quick. |
| Gacha spin/rolling | 2-8s | Matches animation length. Can loop. |
| Gacha rarity stinger (Common) | 300-600ms | Brief, doesn't overstay. |
| Gacha rarity stinger (Rare) | 500-1000ms | Slightly grander. |
| Gacha rarity stinger (SSR) | 800-1500ms | Full chord with tail. |
| Gacha rarity stinger (Legendary) | 1500-3000ms | Cinematic moment. Let it breathe. |
| Battle hit impact | 50-200ms | Tight and punchy. |
| Skill activation | 300-800ms | Can overlap with animation. |
| Ultimate ability | 1-3s | Cinematic, may duck BGM. |
| Victory fanfare | 2-5s | Triumphant, then fades to BGM. |
| Level up | 1-2s | Ascending, celebratory. |
| Achievement unlock | 800ms-1.5s | Distinctive and memorable. |
| Notification ping | 200-500ms | Must cut through without being jarring. |
| Character voice line (short) | 500ms-2s | Battle calls, reactions. |
| Character voice line (long) | 2-5s | Story dialogue, gacha obtain. |

### BGM Loop Durations

| Context | Recommended Length | Notes |
|---------|-------------------|-------|
| Main menu/lobby | 1:30-2:30 | Enough variation to avoid fatigue. |
| Gacha screen | 1:00-1:30 | Players spend variable time here. |
| Battle (standard) | 1:30-2:30 | Two to three distinct sections recommended. |
| Battle (boss) | 2:00-3:00 | More variation, intensity layers. |
| Story/dialogue | 1:00-2:00 | Atmospheric, less noticeable repetition. |
| Results/victory | 0:30-1:00 | Short loop or one-shot into menu BGM. |
| Event screen | 1:30-2:00 | Distinct from standard to signal specialness. |

**Key principle for BGM:** The more musical variety within a loop, the shorter it can be. A two-phrase loop needs to be at least 1:30 to avoid feeling repetitive, while a highly varied piece with multiple sections can get away with 1:00.

### When NOT to Play Sound

Silence is a critical design tool. Strategic silence:

- **After a major gacha reveal**: A brief 300-500ms silence after the reveal stinger lets the moment land before the next card or the summary screen.
- **Before a boss attack**: A sudden audio dropout signals danger and creates dramatic tension.
- **During loading screens**: Silence or very minimal ambience. No one wants a 2-second music loop while waiting.
- **Repeated rapid actions**: If a player is tapping rapidly (e.g., skipping through pulls), reduce or eliminate per-tap sounds to avoid audio chaos.
- **Story moments**: Let dialogue breathe. BGM should duck, and SFX should be minimal during narrative beats.
- **Idle states**: If the player hasn't interacted for 30+ seconds, consider fading BGM to a quieter state or subtle ambience.

---

## 1.4 Gacha-Specific Sound Psychology

### The Dopamine Loop Through Audio

The core psychological mechanism exploited by gacha games is **variable ratio reinforcement** -- the same principle behind slot machines. Sound design is the primary tool for amplifying this effect. Research on slot machine audio psychology applies directly to gacha pulls:

1. **Dopamine is released during anticipation, not reward.** The brain's reward prediction circuitry fires most strongly when the outcome is uncertain. The wind-up animation and its accompanying audio are more neurologically significant than the reveal itself.

2. **Celebratory sounds reinforce memory of success.** Bright, celebratory sounds (bells, chimes, fanfares) paired with visual effects create strong positive associations. Even when rare outcomes are infrequent, the intensity of the celebratory response makes the memory disproportionately vivid.

3. **Near-miss audio amplifies engagement.** Getting a 4-star when hoping for a 5-star activates the same brain regions as an actual win. The 4-star stinger should be positive enough to feel rewarding but distinct enough from the 5-star stinger to maintain aspiration.

### How Top Gacha Games Use Sound

#### Genshin Impact (HoYoverse)
- **Wish animation**: The Intertwined Fate streaks across the sky with a rising choral/orchestral pad. The color of the shooting star (blue, purple, or gold) is the first visual hint, accompanied by distinctly different audio:
  - **3-star (blue)**: Quiet, brief shimmer. The animation is short and the sound is understated.
  - **4-star (purple)**: Richer shimmer with harmonic overtones, slightly longer. A noticeable step up.
  - **5-star (gold)**: A dramatic orchestral hit with full reverb, the screen flashes, and a triumphant fanfare plays during the character splash art reveal. The audio is unmistakable and designed to be shareable (many players record and share 5-star pull moments).
- **Multi-pull pacing**: During 10-pulls, each card gets a brief reveal, but the pacing accelerates for common results and slows dramatically for rare ones, creating a rhythm of tension and release.
- **The "double animation"**: Some 5-star characters have an alternate, even more dramatic pull animation with distinct audio cues, creating an additional surprise layer.

#### Honkai: Star Rail (HoYoverse)
- **Warp animation**: The background color shifts to signal rarity before the reveal. Blue background = no 5-star. Purple/gold background = 5-star present.
- **Music changes per rarity**: The BGM literally changes tracks depending on the rarity outcome, so players can identify what they got from audio alone before the visual reveal.
- **Anticipation build**: The warp animation uses escalating sound design with each successive pull in a 10-pull, building to the most impactful reveal.

#### Fate/Grand Order (DELiGHTWORKS)
- **Summoning circle**: Audio starts with a mystical incantation loop during the summoning circle animation.
- **Rainbow effect**: A rainbow orb effect (indicating a 5-star Servant) is accompanied by a unique, highly recognizable sparkling/shattering sound that has become iconic in the FGO community.
- **Card flip**: Each card flip in the summoning results has a distinct sound, with gold-bordered cards having a heavier, more satisfying flip sound.

#### Blue Archive (Nexon)
- **Color-coded audio cues**: The flash of color during the pull animation (blue vs purple) is paired with distinctly different sound stingers, allowing players to react to the audio before the visual.
- **Emotional peak design**: The summon animation is designed as an emotional peak experience with sound cues that build tension and reveal delays that create impact.

#### Arknights (Hypergryph)
- **Music studio reputation**: Arknights' audio quality is so exceptional that the developer Hypergryph has been described as "a music studio disguised as a game company."
- **Recruitment sound design**: The recruitment bag's glow and corresponding audio indicate rarity, with 6-star operators getting a dramatic reveal sequence.
- **Operator voice on obtain**: Each new operator has a voiced introduction line that plays immediately upon acquisition, building character attachment from the first moment.

### The Slot Machine Audio Pattern Applied to Gacha

The slot machine audio pattern consists of four phases that map directly to gacha pulls:

1. **Commit Phase** (player presses pull): A satisfying "chunky" sound that feels weighty and irreversible. Mirrors the lever pull on a slot machine.

2. **Spin Phase** (animation plays): Rhythmic, escalating audio that builds tension. Key techniques:
   - **Tempo acceleration**: Start slow, gradually speed up.
   - **Pitch rising**: Base tone rises in pitch over the animation duration.
   - **Progressive layering**: New instrument/sound layers are added over time, creating the illusion of building energy.
   - **Harmonic tension**: Use unresolved chords that create a psychological need for resolution.

3. **Resolution Phase** (rarity reveal): The moment of truth. Audio design here must:
   - **Resolve the harmonic tension** built in the spin phase.
   - **Scale dramatically with rarity**. The difference between a common and legendary reveal must be viscerally obvious.
   - **Trigger instantly** with zero latency. Any delay between the visual reveal and the audio stinger breaks the magic.

4. **Celebration Phase** (result display): Reinforcement of the outcome.
   - High rarity: Extended fanfare, voice line, sparkle effects. Make the player feel special.
   - Low rarity: Brief, neutral. Don't punish the player, but don't overcelebrate.
   - Key principle: Even low-rarity results should have satisfying (not disappointing) audio. The goal is to keep pulling, not to feel bad.

### Designing Audio That Encourages Repeat Pulls

- **Make every pull feel good**: Even common results should have a satisfying "completion" sound. The pull itself is the entertainment.
- **Create aspirational audio tiers**: Players who hear someone else's 5-star fanfare (via social media, streams, or in-person) develop a desire to experience that audio themselves.
- **Use audio to signal proximity to pity**: Subtle audio changes (slightly richer tones, additional shimmer) as the player approaches the pity threshold can build anticipation for the guaranteed rare pull.
- **Keep the gacha screen BGM inviting**: The summoning screen BGM should feel like "something amazing could happen." Mysterious, magical, but not stressful.
- **Audio memory formation**: The 5-star reveal sound should be unique, short, and highly recognizable so that it becomes a conditioned stimulus. Players should be able to identify a 5-star pull from audio alone.

---

## 1.5 Volume Mixing and Layering

### Channel Architecture

A mobile gacha game should have at minimum four independent volume channels:

| Channel | Default Volume | Contains | Priority |
|---------|---------------|----------|----------|
| Master | 100% | All audio (global multiplier) | - |
| BGM (Music) | 70% | Background music, ambient loops | Low |
| SFX (Sound Effects) | 85% | UI sounds, battle effects, gacha sounds | High |
| Voice | 80% | Character voice lines, dialogue | Highest |

**Why these defaults?** Music is set lower because it runs continuously and should not fatigue the listener. SFX needs to cut through music clearly. Voice is highest priority because it carries information and emotional content.

### Mixing Best Practices

#### Loudness Standards
- **Target loudness**: -16 to -18 LUFS integrated for mobile games. Mobile devices have limited dynamic range and are often used in noisy environments.
- **Peak levels**: Never exceed -1 dBFS. Clipping causes distortion that sounds especially bad on phone speakers.
- **Loudness range**: Keep between 8-12 LU (Loudness Units). Too narrow (< 5 LU) sounds flat and compressed. Too wide (> 15 LU) means quiet sounds are inaudible and loud sounds are jarring.

#### Dynamic Mixing Techniques

1. **Ducking**: When voice lines play, BGM volume should automatically reduce by 6-12 dB to ensure clarity. Fade down over ~200ms, hold for voice duration, fade back up over ~500ms.

2. **Priority-based culling**: When the number of simultaneous sounds exceeds a threshold (recommended: 8-12 concurrent streams for mobile), lower-priority sounds are silenced first:
   - Priority 0 (never cull): Voice lines, gacha reveal stingers
   - Priority 1 (cull last): Player action SFX, critical UI sounds
   - Priority 2 (cull early): Ambient SFX, background environmental sounds
   - Priority 3 (cull first): Distant effects, decorative sounds

3. **Frequency-aware mixing**: Prioritize clarity in the mid-range (200 Hz - 5 kHz) where most critical game audio information resides. Phone speakers reproduce this range best. Ensure UI sounds, voice, and key gameplay SFX occupy this range clearly.

4. **Context-based mixing**: Different game states should have different mix profiles:
   - **Menu/Lobby**: BGM prominent, minimal SFX
   - **Gacha screen**: BGM present but ready to duck for pull sounds
   - **Battle**: SFX prominent, BGM reduced slightly
   - **Dialogue/Story**: Voice prominent, BGM ducked, minimal SFX
   - **Results/Victory**: Fanfare + voice, BGM transitions

#### Layering Rules

- **Maximum simultaneous SFX**: Aim for 3-5 concurrent sound effects. Beyond this, the mix becomes muddy, especially on mobile speakers.
- **Avoid frequency stacking**: If two sounds occupy the same frequency range, one should be attenuated or delayed slightly.
- **One-shot vs. looping separation**: Looping sounds (BGM, ambience) should be mixed lower than one-shot sounds (SFX, stingers) because they are persistent.
- **Gacha pull exclusivity**: During the gacha reveal moment, consider muting all other SFX and reducing BGM to near-silence so the reveal stinger has maximum impact.

---

## 1.6 Silence and Negative Space

### The Power of Silence

One of the most common mistakes in game audio is filling every sonic space with sound. A wall of constant noise:
- Numbs the player's senses
- Diminishes the impact of important audio cues
- Causes listening fatigue, especially on mobile where sessions can be long
- Makes the game feel cluttered and overwhelming

### When to Use Silence

1. **Before a major reveal**: A 200-500ms silence before a gacha rarity stinger creates anticipation and makes the reveal hit harder. Contrast amplifies impact.

2. **After a major reveal**: A brief silence (300-500ms) after a legendary pull stinger lets the moment breathe before transitioning to the next screen or the character voice line.

3. **During loading/transitions**: Rather than looping a short music clip, use silence or very subtle ambience. This prevents the "loading music" from becoming an annoyance.

4. **To signal importance**: A sudden dropout of BGM and ambient sound signals "pay attention" more effectively than adding more sound.

5. **During rapid-fire actions**: If the player is performing many actions quickly (multi-pull results, batch collecting rewards), reduce or eliminate per-action sounds to prevent audio chaos.

6. **Idle states**: If the player is inactive, gradually fade audio to a minimal state. This is both a design choice and a battery optimization.

### Implementation Principles

- **Question every sound**: Does this audio cue add value? Could its absence be more impactful?
- **Test with and without**: Always compare how a moment feels with sound versus silence. Sometimes removing audio is the better design.
- **Duration matters**: Too-short silence is barely noticeable. Too-long silence feels like a bug. The sweet spot is usually 200-500ms for dramatic pauses.
- **Contrast is the tool**: Silence is most powerful when preceded or followed by loud, impactful audio. A 5-star reveal stinger hits harder if the 500ms before it is dead silence.

---

# Area 2: Coding Best Practices

## 2.1 Audio Libraries for React Native

### Library Comparison

#### expo-audio (Recommended for Expo projects)

**Status**: Active, modern replacement for expo-av. Current version: 1.1.1+.

**Pros:**
- Official Expo library, excellent integration with Expo ecosystem
- Cross-platform (iOS + Android) with unified API
- `useAudioPlayer` hook provides React-idiomatic usage
- Actively maintained by Expo team
- Simple API for basic playback needs

**Cons:**
- Less control over low-level audio processing
- No built-in audio pooling or simultaneous playback management
- After `play()`, player stays paused at end -- must call `seekTo(0)` before replaying (gotcha for repeated SFX)
- Limited documentation on advanced game audio use cases
- No audio sprite support built-in

**Best for:** BGM playback, simple SFX, voice lines. Good baseline but may need supplementation for complex gacha audio.

#### react-native-audio-api (Recommended for game audio)

**Status**: Active, maintained by Software Mansion. Based on Web Audio API specification.

**Pros:**
- Full Web Audio API implementation on native platforms
- `AudioContext` with `AudioBufferSourceNode` for sample-accurate playback
- Low-latency: <10ms playback latency achievable
- Multiple simultaneous sounds via `AudioBufferSourceNode` instances
- `GainNode`, `BiquadFilterNode`, `StereoPannerNode` for real-time audio processing
- `AudioBufferQueueSourceNode` for sequential buffer playback
- Cross-platform: iOS, Android, Web, Desktop
- Buffer-based architecture enables preloading and instant playback
- No disk I/O during playback (buffers are in memory)

**Cons:**
- More complex API than expo-audio
- Requires understanding of Web Audio API concepts
- Newer library, smaller community
- Some platform inconsistencies (e.g., `createBufferSource()` returns Promise on Web, direct value on iOS)
- Requires Expo plugin configuration

**Best for:** Gacha pull sounds, battle SFX, any scenario requiring low latency, multiple simultaneous sounds, or real-time audio processing. This is the library to use for the gacha pull sound system.

#### expo-av (Deprecated)

**Status**: Deprecated. Will be removed in Expo SDK 55. Not receiving patches.

**Pros:**
- Well-documented, large community, many examples
- `Audio.Sound.createAsync()` and `loadAsync()` for preloading
- Widely used, well-understood patterns

**Cons:**
- Deprecated, no longer receiving patches
- Will be removed in SDK 55
- Should not be used for new projects

**Best for:** Nothing new. Migrate existing code to expo-audio or react-native-audio-api.

#### react-native-sound

**Status**: Active but aging. Last significant update was 2023.

**Pros:**
- Lightweight, simple API
- Good for basic playback (play, pause, stop, loop)
- Small bundle size
- Supports many audio formats

**Cons:**
- No React hooks API
- No real-time audio processing
- Limited simultaneous playback control
- Requires native module linking
- Not optimized for game audio use cases

**Best for:** Simple apps needing basic sound playback. Not recommended for a gacha game.

### Recommended Architecture: Hybrid Approach

For a gacha game, use **two libraries together**:

| Use Case | Library | Reason |
|----------|---------|--------|
| BGM (background music) | `expo-audio` | Simple looping playback, good for long audio files |
| Voice lines | `expo-audio` | Sequential playback, longer audio files |
| UI SFX | `react-native-audio-api` | Low latency, instant response |
| Gacha pull sounds | `react-native-audio-api` | Low latency, layering, real-time processing |
| Battle SFX | `react-native-audio-api` | Multiple simultaneous sounds, timing precision |
| Haptic pairing | `expo-haptics` | Coordinate with audio triggers |

---

## 2.2 Performance Considerations

### Preloading vs. Lazy Loading

**Preload (at app start or screen mount):**
- All UI SFX (small files, used frequently)
- Gacha pull sound effects (critical path, zero-latency required)
- Battle SFX for the current battle (preload during loading screen)
- Current screen's BGM

**Lazy load (on demand):**
- Character voice lines (large files, used infrequently)
- Story/dialogue BGM tracks
- Event-specific audio
- Sounds for screens the player hasn't visited yet

**Preloading strategy for react-native-audio-api:**
```typescript
// Pseudocode: Preload sound buffers at initialization
const audioContext = new AudioContext();

async function preloadSound(url: string): Promise<AudioBuffer> {
  const response = await fetch(url);
  const arrayBuffer = await response.arrayBuffer();
  return audioContext.decodeAudioData(arrayBuffer);
}

// Preload critical sounds at app start
const soundBuffers = {
  uiTap: await preloadSound(require('./sounds/ui-tap.wav')),
  gachaPull: await preloadSound(require('./sounds/gacha-pull.wav')),
  rarityCommon: await preloadSound(require('./sounds/reveal-common.wav')),
  rarityRare: await preloadSound(require('./sounds/reveal-rare.wav')),
  raritySSR: await preloadSound(require('./sounds/reveal-ssr.wav')),
  rarityLegendary: await preloadSound(require('./sounds/reveal-legendary.wav')),
};

// Play preloaded sound with zero latency
function playSound(buffer: AudioBuffer) {
  const source = audioContext.createBufferSource();
  source.buffer = buffer;
  source.connect(audioContext.destination);
  source.start(0);
}
```

### Audio Sprite Sheets

For games with many short SFX (20+), combining them into a single audio file with JSON metadata reduces:
- Network requests (1 file instead of 20+)
- File I/O operations
- Memory overhead from multiple audio objects
- Load time, especially on mobile where per-file network latency adds up

**Audio sprite structure:**
```json
{
  "src": "sfx-sprite.mp3",
  "sprites": {
    "ui-tap": { "start": 0, "end": 0.1 },
    "ui-swoosh": { "start": 0.2, "end": 0.5 },
    "ui-confirm": { "start": 0.6, "end": 1.0 },
    "gacha-commit": { "start": 1.1, "end": 1.4 },
    "reveal-common": { "start": 1.5, "end": 2.1 },
    "reveal-rare": { "start": 2.2, "end": 3.2 },
    "reveal-ssr": { "start": 3.3, "end": 4.8 },
    "reveal-legendary": { "start": 4.9, "end": 7.9 }
  }
}
```

With `react-native-audio-api`, play sprites by scheduling `AudioBufferSourceNode` with offset and duration parameters.

**Tools:** The `audiosprite` npm package can generate sprite files from individual WAV/MP3 files.

### Memory Management

- **Unload sounds when leaving screens**: When navigating away from a battle, release battle-specific audio buffers.
- **Keep UI SFX in memory globally**: These are small and used everywhere.
- **Stream BGM rather than buffering**: Long music files should stream from disk rather than loading entirely into memory.
- **Set a memory budget**: Total audio assets should be 15-20% of total app memory usage. For a typical mobile game, target 20-40 MB of audio in memory at any time.
- **Monitor with profiling**: Track audio memory usage during development. Watch for steady memory growth (leak indicator).

### Battery Impact

- Audio playback uses the audio DSP on most mobile devices, which is power-efficient.
- Avoid unnecessary audio processing (real-time filters, effects) when not needed.
- Reduce or stop audio processing when the app is backgrounded.
- Use compressed formats (AAC, OGG) rather than uncompressed (WAV) for files that stay in memory long, as decompression is a one-time CPU cost vs. ongoing memory cost.

### Background Audio Handling

- **When app is backgrounded**: Stop all SFX and gacha sounds. Either pause or continue BGM based on user preference.
- **When app returns to foreground**: Resume BGM from where it left off (or restart). Reload any unloaded sound buffers.
- **iOS audio session configuration**: Set the audio session category appropriately. For a game, use the `ambient` category (respects silent mode switch) rather than `playback` (ignores silent mode).
- **App Store compliance**: Do NOT declare `UIBackgroundModes: audio` unless you actually have a legitimate reason for background audio playback. Apps that declare this capability but don't use it properly will be rejected by Apple.

---

## 2.3 Audio File Formats

### Format Recommendations by Platform

| Format | iOS Support | Android Support | Best For | Notes |
|--------|------------|----------------|----------|-------|
| **AAC (.m4a)** | Native | Native | BGM, voice lines | Best compression-to-quality ratio. Hardware-decoded on both platforms. |
| **MP3** | Native | Native | BGM (fallback) | Universal support but inferior to AAC at same bitrate. Has loop gap issue. |
| **OGG Vorbis** | Via library | Native | BGM (Android) | 20-30% smaller than MP3 at same quality. Seamless looping. Not natively supported on iOS. |
| **WAV** | Native | Native | Short SFX | Zero decode latency. Best for UI clicks and gacha stingers. Larger file size. |
| **Opus** | Via library | Android 5.0+ | SFX (modern) | 50% more efficient than older codecs. Excellent for speech. Limited native support. |
| **CAF** | Native | No | iOS-only SFX | Apple's container format. Supports many codecs. |

### Recommended Strategy

| Sound Type | Format | Sample Rate | Channels | Bitrate | Reasoning |
|------------|--------|-------------|----------|---------|-----------|
| UI SFX | WAV | 44.1 kHz | Mono | Uncompressed | Instant decode, tiny files (< 50 KB each) |
| Gacha stingers | WAV | 44.1 kHz | Stereo | Uncompressed | Zero latency critical, files under 500 KB |
| Battle SFX | AAC | 44.1 kHz | Mono | 64-96 kbps | Good balance of quality and size |
| BGM loops | AAC | 44.1 kHz | Stereo | 128-192 kbps | High quality music, hardware decoded |
| Voice lines | AAC | 22.05 kHz | Mono | 48-64 kbps | Speech doesn't need high sample rate |
| Ambient loops | AAC | 22.05 kHz | Mono | 48-64 kbps | Background, doesn't need pristine quality |

### File Size Budget

| Category | Estimated Count | Size Per File | Total Budget |
|----------|----------------|---------------|-------------|
| UI SFX | 20-30 | 10-50 KB | ~500 KB |
| Gacha sounds | 10-15 | 50-500 KB | ~3 MB |
| Battle SFX | 30-50 | 20-100 KB | ~2 MB |
| BGM tracks | 8-12 | 1-3 MB | ~20 MB |
| Voice lines | 50-200 | 50-200 KB | ~15 MB |
| Ambient | 5-10 | 100-500 KB | ~2 MB |
| **Total** | | | **~42 MB** |

This fits comfortably within the 15-20% audio budget for a typical 200-300 MB mobile game.

### Critical Notes on Formats

- **MP3 cannot loop seamlessly**. There is a brief silence/gap at the end of MP3 files before looping restarts. For looping BGM, use AAC, OGG, or WAV.
- **WAV files are large** (~10 MB per minute of stereo 44.1 kHz audio). Only use for short sounds.
- **AAC has hardware decoding** on both iOS and Android, meaning the CPU cost of playing AAC files is near zero.
- **Use mono for positional/SFX audio**. Stereo is only needed for BGM and special cinematic moments. Mono halves the file size and memory usage.

---

## 2.4 Architecture Patterns

### Sound Manager Singleton

The core audio system should be a singleton that provides global access and manages the audio lifecycle.

```typescript
// Conceptual architecture for SoundManager

interface SoundManagerConfig {
  masterVolume: number;    // 0.0 - 1.0
  sfxVolume: number;       // 0.0 - 1.0
  bgmVolume: number;       // 0.0 - 1.0
  voiceVolume: number;     // 0.0 - 1.0
  isMuted: boolean;
}

class SoundManager {
  private static instance: SoundManager;
  private audioContext: AudioContext;
  private bufferCache: Map<string, AudioBuffer>;
  private activeSources: Map<string, AudioBufferSourceNode>;
  private masterGain: GainNode;
  private sfxGain: GainNode;
  private bgmGain: GainNode;
  private voiceGain: GainNode;

  // Audio routing:
  // source -> categoryGain -> masterGain -> destination

  static getInstance(): SoundManager { /* ... */ }

  // Preloading
  async preloadSounds(manifest: SoundManifest): Promise<void>;
  async preloadSound(id: string, url: string): Promise<void>;
  unloadSound(id: string): void;
  unloadCategory(category: string): void;

  // Playback
  playSFX(id: string, options?: PlayOptions): void;
  playBGM(id: string, options?: BGMOptions): void;
  playVoice(id: string, options?: PlayOptions): void;
  stopBGM(fadeOutMs?: number): void;
  stopAll(): void;

  // Volume control
  setMasterVolume(volume: number): void;
  setSFXVolume(volume: number): void;
  setBGMVolume(volume: number): void;
  setVoiceVolume(volume: number): void;
  mute(): void;
  unmute(): void;

  // Lifecycle
  suspend(): void;   // App backgrounded
  resume(): void;     // App foregrounded
  dispose(): void;    // Cleanup
}
```

### Event-Driven Audio Architecture

Decouple sound triggers from game logic using an event bus pattern. Game systems emit events; the audio system listens and plays appropriate sounds.

```typescript
// Event-driven approach

// Game logic emits events (no audio knowledge)
eventBus.emit('gacha:pull-started', { bannerType: 'character' });
eventBus.emit('gacha:reveal', { rarity: 'SSR', characterId: 'char_001' });
eventBus.emit('battle:hit', { damage: 500, isCritical: true });
eventBus.emit('ui:button-tap', { buttonType: 'primary' });

// Audio system subscribes to events (no game logic knowledge)
class AudioEventHandler {
  constructor(private soundManager: SoundManager) {
    eventBus.on('gacha:pull-started', this.onGachaPull);
    eventBus.on('gacha:reveal', this.onGachaReveal);
    eventBus.on('battle:hit', this.onBattleHit);
    eventBus.on('ui:button-tap', this.onUITap);
  }

  private onGachaReveal = ({ rarity, characterId }) => {
    // Play rarity-appropriate stinger
    const stingerMap = {
      'R': 'reveal-common',
      'SR': 'reveal-rare',
      'SSR': 'reveal-ssr',
      'UR': 'reveal-legendary',
    };
    this.soundManager.playSFX(stingerMap[rarity]);

    // Play character voice line after stinger
    setTimeout(() => {
      this.soundManager.playVoice(`char_${characterId}_obtain`);
    }, 1500);
  };
}
```

**Benefits:**
- Game logic has zero knowledge of audio system
- Audio behavior can be changed without touching game code
- Easy to add/remove sound triggers
- Testable: game logic can be tested without audio
- Modular: audio system can be replaced without affecting game

### Zustand Audio Store (State Management)

For React Native, manage audio preferences and state with Zustand:

```typescript
import { create } from 'zustand';
import { persist, createJSONStorage } from 'zustand/middleware';
import AsyncStorage from '@react-native-async-storage/async-storage';

interface AudioState {
  masterVolume: number;
  sfxVolume: number;
  bgmVolume: number;
  voiceVolume: number;
  isMuted: boolean;
  hapticEnabled: boolean;

  // Actions
  setMasterVolume: (v: number) => void;
  setSFXVolume: (v: number) => void;
  setBGMVolume: (v: number) => void;
  setVoiceVolume: (v: number) => void;
  toggleMute: () => void;
  toggleHaptic: () => void;
}

const useAudioStore = create<AudioState>()(
  persist(
    (set) => ({
      masterVolume: 1.0,
      sfxVolume: 0.85,
      bgmVolume: 0.7,
      voiceVolume: 0.8,
      isMuted: false,
      hapticEnabled: true,

      setMasterVolume: (v) => set({ masterVolume: v }),
      setSFXVolume: (v) => set({ sfxVolume: v }),
      setBGMVolume: (v) => set({ bgmVolume: v }),
      setVoiceVolume: (v) => set({ voiceVolume: v }),
      toggleMute: () => set((s) => ({ isMuted: !s.isMuted })),
      toggleHaptic: () => set((s) => ({ hapticEnabled: !s.hapticEnabled })),
    }),
    {
      name: 'audio-preferences',
      storage: createJSONStorage(() => AsyncStorage),
    }
  )
);
```

**The Zustand store handles user preferences only.** The actual audio engine (SoundManager) reads from this store but is not itself a React component. This separation is important because audio playback is imperative (not declarative) and should not be tied to React's render cycle.

### Queuing and Priority System

```typescript
interface SoundRequest {
  id: string;
  category: 'sfx' | 'bgm' | 'voice';
  priority: 0 | 1 | 2 | 3;  // 0 = highest
  allowOverlap: boolean;
  maxInstances: number;       // Max simultaneous plays of same sound
}

class AudioScheduler {
  private activeCount = 0;
  private maxConcurrent = 12;  // Mobile-safe limit
  private activeByPriority: Map<number, Set<string>> = new Map();

  play(request: SoundRequest): boolean {
    if (this.activeCount >= this.maxConcurrent) {
      // Try to cull a lower-priority sound
      const culled = this.cullLowestPriority(request.priority);
      if (!culled) return false;  // Cannot play, all higher priority
    }

    // Check max instances of this specific sound
    const instances = this.getInstanceCount(request.id);
    if (instances >= request.maxInstances) {
      if (!request.allowOverlap) return false;
      this.stopOldestInstance(request.id);
    }

    // Play the sound
    this.soundManager.play(request);
    this.activeCount++;
    return true;
  }
}
```

---

## 2.5 User Preferences and Accessibility

### Volume Controls

Provide separate sliders for each audio channel:

| Control | Range | Default | Persistence |
|---------|-------|---------|-------------|
| Master Volume | 0-100% | 100% | AsyncStorage |
| SFX Volume | 0-100% | 85% | AsyncStorage |
| BGM Volume | 0-100% | 70% | AsyncStorage |
| Voice Volume | 0-100% | 80% | AsyncStorage |
| Haptic Feedback | On/Off | On | AsyncStorage |

**UI Guidelines:**
- Sliders should play a preview sound when adjusted so the user can hear the effect.
- Include a "Reset to Default" option.
- The mute toggle should mute all audio instantly and visually indicate muted state throughout the app.
- Volume changes should take effect immediately (no "apply" button needed).

### Respecting Device Silent Mode

This is critical for user experience and App Store compliance.

**iOS:**
- Use the `ambient` audio session category. This respects the physical mute switch on the device.
- If the user's phone is on silent, game audio should NOT play (unless the user has explicitly opted in via an in-app setting).
- Use `react-native-volume-manager` to detect the silent switch state via `addSilentListener()`.

**Android:**
- Check the ringer mode: Normal, Vibrate, or Silent.
- In Vibrate/Silent mode, suppress all audio and use only haptic feedback (if enabled).
- Use `react-native-volume-manager` to track ringer mode changes.

**Implementation pattern:**
```typescript
import { VolumeManager } from 'react-native-volume-manager';

// Listen for silent mode changes
VolumeManager.addSilentListener((status) => {
  if (status.isMuted) {
    soundManager.mute();
  } else {
    soundManager.unmute();
  }
});
```

### Saving Audio Preferences

- Persist all volume settings to AsyncStorage (via Zustand persist middleware).
- Load preferences at app start, before any audio plays.
- Apply preferences to the SoundManager before the first sound is triggered.
- Handle first-time users with sensible defaults (see table above).

### Accessibility Considerations

- **Visual indicators**: Always provide visual feedback alongside audio. Players who are deaf or hard of hearing should never miss important information conveyed only through sound.
- **Subtitle/caption support**: Voice lines and dialogue should have text accompaniment.
- **Screen reader compatibility**: Volume sliders should be accessible with VoiceOver (iOS) and TalkBack (Android).
- **No audio-only gameplay mechanics**: Never require the player to react to sound for gameplay success. Audio should enhance, not gate, the experience.
- **Reduced motion correlation**: Players who enable "Reduce Motion" in system settings may also prefer reduced audio effects. Consider a "reduced audio" mode that simplifies the soundscape.

---

## 2.6 Common Pitfalls

### 1. Audio Latency on Android vs iOS

**The problem:** Android has significantly higher audio latency than iOS. Typical values:
- iOS: ~100-200ms (often lower with Core Audio)
- Android: ~200-350ms (worse on Samsung devices, varies widely by manufacturer)

**The solution:**
- Use `react-native-audio-api` which uses the Web Audio API pattern with buffer-based playback, avoiding the high-latency `MediaPlayer` path on Android.
- Preload all critical sounds as `AudioBuffer` objects so playback is instant.
- For Android, consider using the `AudioBufferSourceNode.start()` method with precise scheduling rather than "play now" calls.
- Test on a variety of Android devices. Budget Android phones will have the worst latency.

### 2. Simultaneous Playback Limits

**The problem:** Mobile devices have hard limits on concurrent audio streams. Android's `SoundPool` defaults to a small number of max streams (commonly 5-10). Exceeding this silently drops sounds or causes crashes.

**The solution:**
- Implement a priority-based sound scheduler (see Section 2.4).
- Set a conservative max concurrent sounds limit: **8-12 for modern devices, 5-8 for budget devices**.
- The danger zone is 20-30 simultaneous voices -- this is where audio crashes are most likely on both iOS and Android.
- Each `AudioBufferSourceNode` in `react-native-audio-api` counts as a voice. Track and limit them.

### 3. Memory Leaks from Audio Objects

**The problem:** Creating audio objects (players, buffers, source nodes) without proper cleanup leads to memory growth over time. This is especially dangerous in gacha games where players may do dozens of pulls in a session.

**The solution:**
- Use audio asset pooling: reuse audio buffer instances rather than creating new ones each time.
- Explicitly stop and disconnect `AudioBufferSourceNode` instances after playback completes.
- Implement `onended` callbacks to clean up references.
- Unload audio buffers when navigating away from screens that need them.
- Monitor memory usage in development with profiling tools.

```typescript
// Proper cleanup pattern
function playOneShot(buffer: AudioBuffer, gainNode: GainNode) {
  const source = audioContext.createBufferSource();
  source.buffer = buffer;
  source.connect(gainNode);

  source.onended = () => {
    source.disconnect();
    // Remove from active sources tracking
    activeSources.delete(source);
  };

  activeSources.add(source);
  source.start(0);
}
```

### 4. BGM Loop Gaps

**The problem:** MP3 files have a codec-imposed gap at the end, causing a noticeable silence when looping. This breaks immersion for BGM.

**The solution:**
- Use AAC (.m4a) or WAV for looping audio. Both support gapless looping.
- If using `react-native-audio-api`, set `source.loop = true` on the `AudioBufferSourceNode` for seamless buffer-based looping.
- If using `expo-audio`, set `isLooping: true` in the player options.
- Never use MP3 for looping BGM.

### 5. App Store Rejection for Audio

**The problem:** Apple rejects apps that:
- Declare `UIBackgroundModes: audio` but don't actually play background audio.
- Play audio that ignores the device silent mode switch without user consent.
- Have audio that continues playing after the app is closed without good reason.

**The solution:**
- Do NOT add `UIBackgroundModes: audio` to Info.plist unless the game genuinely needs background audio playback.
- Use the `ambient` audio session category to respect the silent mode switch.
- Stop all audio when the app is backgrounded (unless the user has explicitly enabled background music).
- If you do need background audio, provide clear user controls to enable/disable it.

### 6. Audio Initialization Timing

**The problem:** On both iOS and Android, `AudioContext` may not be ready immediately at app start. Attempting to play sounds before initialization completes results in silent playback or errors.

**The solution:**
- Initialize the audio system during the app splash/loading screen.
- Wait for `AudioContext.state === 'running'` before attempting playback.
- On iOS, audio context may require a user interaction to start (autoplay policy). Trigger `audioContext.resume()` on the first user tap.
- Show a loading indicator while audio assets are preloading.

### 7. Hot Reload and Development Issues

**The problem:** During development with React Native hot reload, audio objects can leak because the cleanup code doesn't run on hot reload.

**The solution:**
- Implement cleanup in `useEffect` return functions.
- Use the singleton pattern so only one `AudioContext` exists even after hot reloads.
- Add development-only logging that tracks audio object creation/destruction counts.

### 8. Volume Spikes and Clipping

**The problem:** Multiple sounds playing simultaneously can cause the combined amplitude to exceed the clipping threshold, resulting in distorted audio.

**The solution:**
- Use a `DynamicsCompressorNode` (available in `react-native-audio-api`) as a limiter on the master output.
- Mix individual sounds at lower volumes (e.g., -6 dB headroom) so that simultaneous playback doesn't clip.
- Implement ducking: when a high-priority sound plays, reduce the volume of everything else.

---

## Sources and References

### Sound Design and Psychology
- [GameAnalytics: 9 Sound Design Tips](https://www.gameanalytics.com/blog/9-sound-design-tips-to-improve-your-games-audio)
- [The Psychology Behind Slot Machine Sounds](https://nodepositpokeronline.com/psychological-principles-behind-slot-machine-sound-design/)
- [Sounds of Desire: Slot Machines and the Dopamine Trap](https://theatticmag.com/features/2513/sounds-of-desire:-slot-machines-and-the-dopamine-trap.html)
- [The Psychology of Gacha Addiction](https://medium.com/@Peter-Barnes/got-ya-the-psychology-of-gacha-addiction-8c55ded50ab5)
- [How Blue Archive's Gacha System Mirrors Gaming Psychology](https://bluearchive.gg/how-blue-archives-gacha-system-mirrors-real-world-gaming-psychology/)
- [Slot Machine Sound Effects and Music](https://themusicessentials.com/editorials/sound-effects-and-music-enhance-the-slot-machine-experience/)
- [The Role of Sound Design in Slot Game Engagement](https://sdlccorp.com/post/the-role-of-sound-design-and-music-in-slot-game-engagement/)
- [The Power of Silence in Game Audio](https://www.wayline.io/blog/power-of-silence-game-audio)
- [Silence and Space in Video Game Audio](https://gameaudioinsights.com/2025/04/26/silence-and-space-in-video-game-audio/)

### Audio Mixing and Technical Standards
- [Demystifying Game Audio Mixing](https://www.asoundeffect.com/game-audio-mixing-demystified/)
- [Mix and Master Game Audio for Mobile Devices](https://gametorrahod.com/mix-and-master-game-audio-for-mobile-devices/)
- [Loudness Processing Best Practice for Games (Audiokinetic)](https://www.audiokinetic.com/en/blog/loudness-processing-best-practice-chapter-3-scalable-loudness-processing-for-games/)
- [Different Loudness Ranges for Console and Mobile Games](https://designingsound.org/2013/02/20/different-loudness-ranges-for-console-and-mobile-games/)
- [Optimizing Audio Assets for Mobile Game Development](https://moldstud.com/articles/p-optimizing-audio-assets-for-enhanced-performance-in-mobile-game-development)
- [Audio File Formats in Game Development](https://www.universityofgames.net/articles/audio-file-formats-used-in-game-development/)
- [Game Audio Files: Developer Guide](https://blog.blips.fm/articles/game-audio-files-a-quick-developers-guide)

### React Native Audio Libraries
- [expo-audio Documentation](https://docs.expo.dev/versions/latest/sdk/audio/)
- [react-native-audio-api Documentation](https://docs.swmansion.com/react-native-audio-api/docs/)
- [react-native-audio-api GitHub](https://github.com/software-mansion/react-native-audio-api)
- [AudioBufferSourceNode API](https://docs.swmansion.com/react-native-audio-api/docs/sources/audio-buffer-source-node/)
- [react-native-sound GitHub](https://github.com/zmxv/react-native-sound)
- [react-native-volume-manager](https://github.com/hirbod/react-native-volume-manager)
- [expo-av (deprecated) Documentation](https://docs.expo.dev/versions/latest/sdk/av/)

### Haptic Feedback
- [2025 Guide to Haptics: Enhancing Mobile UX](https://saropa-contacts.medium.com/2025-guide-to-haptics-enhancing-mobile-ux-with-tactile-feedback-676dd5937774)
- [Haptics Design Principles (Android)](https://developer.android.com/develop/ui/views/haptics/haptics-principles)
- [Haptics Best Practices for Android and iOS](https://medium.com/nerd-for-tech/haptics-for-mobile-the-best-practices-for-android-and-ios-d2aa72409bdd)

### GDC and Industry Talks
- [GDC Vault: Mobile Audio Design, Optimization and Implementation](https://www.gdcvault.com/play/1023058/Mobile-Audio-Design-Optimization)
- [GDC 2025 Game Audio Guide](https://www.asoundeffect.com/gdc25/)
- [Mobile Audio Challenges and Solutions (Audiokinetic)](https://www.audiokinetic.com/en/blog/mobile-audio-challenges-and-solutions/)

### Game Music and BGM
- [3 Basic but Important Game Music Rules](https://ninichimusic.com/blog/3-basic-but-important-game-music-rules)
- [A Developer's Guide to Gaming Background Music](https://www.dl-sounds.com/a-game-developers-guide-to-gaming-background-music/)
- [BGM Loop Length Discussion (GameDev.net)](https://www.gamedev.net/forums/topic/600400-minimum-looping-game-track-length/)
- [Rethinking the Audio Loop in Games](https://www.gamedeveloper.com/audio/rethinking-the-audio-loop-in-games)

### App Store and Platform Guidelines
- [Apple App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple Audio Guidelines by App Type](https://developer.apple.com/library/archive/documentation/Audio/Conceptual/AudioSessionProgrammingGuide/AudioGuidelinesByAppType/AudioGuidelinesByAppType.html)
- [Android SoundPool API Reference](https://developer.android.com/reference/android/media/SoundPool)

### Audio Sprites
- [How to Create AudioSprites with Howler.js](https://medium.com/game-development-stuff/how-to-create-audiosprites-to-use-with-howler-js-beed5d006ac1)
- [audiosprite npm package](https://github.com/tonistiigi/audiosprite)
- [Audio Sprites Usage (Sound System Implementation)](https://app.studyraid.com/en/read/12499/404262/audio-sprites-usage)
