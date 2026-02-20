# Bug: Character `_bg.png` background assets missing from R2 — all return 404

## Severity — **Medium** — Pull animations and character detail screens render without background layer; graceful fallback exists but visual experience is degraded

## Symptom
Any request to a character background image returns 404:
```
GET /assets/characters/zw-c-014_bastion_bg.png → 404 Not Found
GET /assets/characters/zw-c-001_rotlyn_bg.png  → 404 Not Found
```
Base portraits (`zw-c-014_bastion.png`) return 200 — only the `_bg.png` landscape variants are missing. Affects ALL 20 characters, not just one.

## Root Cause
The `_bg.png` (1216x832 landscape background) variants were never generated or uploaded to the `zombie-gacha-assets-dev` R2 bucket. The base portraits exist in R2, but the background variants referenced by the mobile app do not.

The mobile app dynamically constructs `_bg.png` URLs by appending `_bg` to the base `art_url`:
```ts
const bgUri = resolveArtUrl(character.art_url.replace(/\.png$/i, '_bg.png'))
```

## Category — **art-pipeline**

## Fix — Generate and upload `_bg.png` variants (Size: **Medium** — art generation + upload for 20 characters)

1. Generate landscape (1216x832) `_bg.png` variants for all 20 characters using art prompts in `zombie/themes/zombie-waifus/art-prompts/characters/`
2. Save to `zombie/themes/zombie-waifus/assets/characters/` as `zw-c-XXX_name_bg.png`
3. Upload to R2: `npx tsx tools/upload-assets.ts zombie-waifus`
4. Verify: `curl -I https://zombie-gacha-api-dev.gyattgames.workers.dev/assets/characters/zw-c-014_bastion_bg.png` → 200 OK

**Note:** This is a Person 4 (art pipeline) task — lives in `zombie/tools/` which is outside normal agent scope.

## Relevant Files
- `zombie/worker/src/index.ts:109-136` — asset serving route (fetches from R2)
- `zombie/worker/wrangler.toml:42-58` — R2 bucket binding config
- `zombie/apps/mobile/src/components/gacha/PullAnimation.tsx:136-142` — constructs `_bg.png` URL
- `zombie/apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx:264` — constructs `_bg.png` URL
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:133` — constructs `_bg.png` URL
- `zombie/themes/zombie-waifus/art-prompts/characters/` — art generation prompts
- `zombie/tools/upload-assets.ts` — R2 upload script
- `zombie/tools/README.md:88-94` — expected asset variants per character

## Discovered By — Claude Opus agent — 2026-02-14
