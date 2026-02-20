# Bug: Bare JSON.parse() usage in mobile app code

## Severity — **Low** — Convention violation, crash risk on corrupted data

## Symptom
The backend enforces `safeParseJson()` everywhere per SECURITY.md. The mobile app uses bare `JSON.parse()` in 3 places which can crash on malformed data.

## Root Cause
Mobile app was built separately and didn't adopt the `safeParseJson` convention.

1. `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:201` — on `pity_json` server data
2. `apps/mobile/src/stores/auth.ts` — on SecureStore data
3. `apps/mobile/src/stores/theme.ts:95` — on SecureStore data

## Category — frontend

## Fix
Create `utils/json.ts` with `safeParseJson<T>(data: string, fallback: T): T`, replace all bare calls.

**Size: Small** (1 new utility + 3 call sites)

## Relevant Files
- `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx`
- `apps/mobile/src/stores/auth.ts`
- `apps/mobile/src/stores/theme.ts`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
