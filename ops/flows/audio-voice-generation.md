# Flow: audio-voice-generation

> Generate character voice lines using Eleven Labs TTS API. Design unique voices per character, generate audio for all voice line contexts (summon, battle, victory, affinity), and store results for R2 upload.

## Summary

| Field | Value |
|-------|-------|
| Flow ID | `audio-voice-generation` |
| Category | `audio` |
| Type | Offline content pipeline (not a runtime API) |
| Provider | [Eleven Labs](https://elevenlabs.io) |
| Packages | tools (generation scripts), themes (output) |

## Overview

This is an **offline content generation flow** -- not a runtime API endpoint. It produces audio assets that are uploaded to R2 and served via the `audio-manifest` / `audio-clips` runtime flows.

## Pipeline Steps

```
1. Voice Design
   POST /v1/text-to-voice/design
   Input: voice_description (personality, accent, age, tone)
   Output: 3 preview voice IDs + sample audio

2. Voice Selection & Save
   POST /v1/text-to-voice/create-voice-from-preview
   Input: chosen generated_voice_id, name, labels
   Output: permanent voice_id saved to account

3. Voice Line Generation (per line)
   POST /v1/text-to-speech/{voice_id}?output_format=mp3_44100_128
   Input: text, model_id, voice_settings
   Output: binary MP3 audio file

4. Asset Storage
   Save to: themes/{theme}/assets/ui/audio/voice/{character_slug}/{context}.mp3
   Config to: themes/{theme}/voice-configs/{character_slug}.json

5. R2 Upload (manual -- user runs wrangler)
   Upload audio files to ART_BUCKET
   Insert metadata into character_audio table
   Update character_audio_versions hash
```

## Eleven Labs API Endpoints

### Voice Design
```
POST https://api.elevenlabs.io/v1/text-to-voice/design
Headers: xi-api-key: {ELEVENLABS_API_KEY}
Body: {
  voice_description: string,   // Natural language description of desired voice
  text: string,                // Sample text (100-1000 chars) for preview
  model_id: "eleven_multilingual_ttv_v2" | "eleven_ttv_v3",
  output_format: string,       // e.g., "mp3_44100_128"
  loudness: number,            // -1 to 1, default 0.5
  seed: integer,               // 0-4294967295 for reproducibility
  guidance_scale: number,      // default 5, how closely AI follows prompt
  quality: number              // higher = better but less variety
}
Response: { previews: [{ generated_voice_id, audio_base_64, media_type, duration_secs }] }
```

### Save Voice from Preview
```
POST https://api.elevenlabs.io/v1/text-to-voice/create-voice-from-preview
Body: {
  voice_name: string,
  voice_description: string,
  generated_voice_id: string,  // from design preview
  labels: { gender, age, accent, character, game }
}
Response: full Voice object with permanent voice_id
```

### Text-to-Speech (per line)
```
POST https://api.elevenlabs.io/v1/text-to-speech/{voice_id}?output_format=mp3_44100_128
Headers: xi-api-key: {ELEVENLABS_API_KEY}, Content-Type: application/json
Body: {
  text: string,
  model_id: "eleven_multilingual_v2",
  voice_settings: {
    stability: 0.0-1.0,        // Lower = more emotional range
    similarity_boost: 0.0-1.0, // Higher = closer to designed voice
    style: 0.0+,               // Style exaggeration (increases latency)
    speed: 0.5-2.0,            // Speech rate (1.0 = normal)
    use_speaker_boost: boolean  // Enhanced similarity (increases latency)
  },
  seed: integer,               // For reproducible output
  previous_text: string,       // Context continuity
  next_text: string            // Context continuity
}
Response: binary audio (application/octet-stream)
```

### List Voices
```
GET https://api.elevenlabs.io/v2/voices?page_size=100&voice_type=default
GET https://api.elevenlabs.io/v2/voices?category=generated  (user-created voices)
Response: { voices: [Voice], has_more, total_count, next_page_token }
```

### Get Single Voice
```
GET https://api.elevenlabs.io/v1/voices/{voice_id}
Response: full Voice object with settings, labels, preview_url
```

## Voice Settings Guide

| Setting | Range | Description | Recommended for Characters |
|---------|-------|-------------|---------------------------|
| `stability` | 0.0 - 1.0 | Emotional range vs consistency. Lower = more expressive | 0.3-0.5 for expressive characters, 0.6-0.8 for stoic ones |
| `similarity_boost` | 0.0 - 1.0 | How closely it matches the designed voice | 0.7-0.9 (keep accent/tone consistent across lines) |
| `style` | 0.0+ | Amplifies the speaker's style characteristics | 0.2-0.4 for subtle flavor, 0.0 for neutral |
| `speed` | 0.5 - 2.0 | Speech rate (1.0 = normal) | 0.9-1.0 for calm characters, 1.1-1.2 for energetic |
| `use_speaker_boost` | bool | Enhanced voice matching (adds latency) | true for final production, false for quick drafts |

## Voice Object Structure

```json
{
  "voice_id": "string",
  "name": "string",
  "category": "generated | cloned | premade | professional",
  "description": "string",
  "labels": {
    "gender": "female | male",
    "age": "young | middle_aged | old",
    "accent": "french | american | british | ...",
    "character": "character-slug",
    "game": "theme-id"
  },
  "settings": {
    "stability": 0.5,
    "similarity_boost": 0.75,
    "style": 0.0,
    "speed": 1.0,
    "use_speaker_boost": true
  },
  "preview_url": "https://...",
  "high_quality_base_model_ids": ["eleven_multilingual_v2", ...],
  "verified_languages": [{ "language": "en", "accent": "...", "locale": "..." }]
}
```

## Available Models

| Model ID | Best For |
|----------|----------|
| `eleven_multilingual_v2` | TTS with accents/multilingual. Default for voice lines. |
| `eleven_multilingual_ttv_v2` | Voice *design* (text-to-voice). Used in step 1. |
| `eleven_ttv_v3` | Newer voice design model. Supports reference audio. |
| `eleven_turbo_v2_5` | Fastest TTS, English-optimized. Good for iteration. |
| `eleven_v2_5_flash` | Low-latency TTS variant. |

## Output Format Options

| Format | Quality | Size | Use Case |
|--------|---------|------|----------|
| `mp3_44100_128` | High | ~16 KB/s | **Production** -- good quality, reasonable size |
| `mp3_44100_64` | Medium | ~8 KB/s | Mobile-optimized, smaller downloads |
| `opus_48000_128` | High | ~16 KB/s | Best compression ratio (if client supports) |
| `mp3_22050_32` | Low | ~4 KB/s | Previews/drafts only |
| `pcm_44100` | Lossless | ~172 KB/s | Source/archival |

## Voice Line Contexts

| Context | When Played | Tone Guide |
|---------|-------------|------------|
| `summon` | Character pulled from gacha | Excited, introducing themselves |
| `battle_start` | Battle begins | Determined, ready for action |
| `victory` | Battle won | Triumphant, relieved, in-character |
| `affinity_5` | Affinity level 5 reached | Intimate, vulnerable, personal |

## File Structure

```
themes/zombie-waifus/
  voice-configs/
    glaze.json              # Voice ID, settings, generation config, line metadata
    rotlyn.json             # (future)
    ...
  assets/ui/audio/voice/
    glaze/
      summon.mp3            # "Bonjour! Would you like something sweet?..."
      battle_start.mp3      # "Stay close, mon ami..."
      victory.mp3           # "Parfait! Now, who needs patching up?..."
      affinity_5.mp3        # "You always taste my experiments..."
    rotlyn/                 # (future)
    ...
```

## Voice Config Schema

Each character gets a `voice-configs/{slug}.json`:

```json
{
  "character_id": "zw-c-010",
  "character_name": "Glaze",
  "elevenlabs": {
    "voice_id": "kWoqm1qTmlwi18ITF1p9",
    "voice_name": "Glaze - Sweet French Pastry Chef",
    "category": "generated",
    "description": "...",
    "labels": { "gender": "female", "age": "young", "accent": "french" },
    "settings": { "stability": 0.5, "similarity_boost": 0.75, ... },
    "preview_url": "https://..."
  },
  "generation_config": {
    "model_id": "eleven_multilingual_v2",
    "output_format": "mp3_44100_128",
    "voice_settings": { "stability": 0.4, "similarity_boost": 0.8, ... }
  },
  "voice_lines": {
    "summon": { "text": "...", "file": "audio/voice/glaze/summon.mp3", "size_bytes": 81128 },
    ...
  },
  "voice_design_prompt": "A young French woman in her mid-twenties..."
}
```

## Credentials

| Secret | Where Stored | Purpose |
|--------|-------------|---------|
| `ELEVENLABS_API_KEY` | `zombie/.dev.vars` (local, gitignored) | API authentication |
| `ELEVENLABS_API_KEY` | `wrangler secret` (production) | Production API access |

**Required API key permissions:** `text_to_speech_read`, `voices_read`, `voices_write`, `text_to_voice_read`, `text_to_voice_write`

Note: `models_read` permission may be missing on some keys. Use known model IDs directly if listing fails.

## Related Flows

- `audio-manifest` -- Runtime: serves manifest metadata to mobile app
- `audio-clips` -- Runtime: serves clips with unlock status
- `audio-bundle-status` -- Runtime: batch download status
- `media-audio-bgm` -- Client-side BGM playback
- `media-audio-sfx` -- Client-side SFX playback

## Characters Generated

| Character | Voice ID | Status | Lines |
|-----------|----------|--------|-------|
| Glaze (zw-c-010) | `kWoqm1qTmlwi18ITF1p9` | Done | 4/4 (327.9 KB total) |
| Permafrost (zw-c-019) | `2PH7BBugG2TsluY9WM0w` | Done | 4/4 (156.1 KB total) |
