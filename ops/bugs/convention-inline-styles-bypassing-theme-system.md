# Bug: Hardcoded color values bypass the theme system

## Severity — **Low** — Convention violation, blocks re-theming

## Symptom
40+ hardcoded `rgba()`/hex color values across 5 screen files, defeating the reskinnable theme system.

## Root Cause
Developers used inline colors instead of theme tokens during initial build.

Affected files:
- `apps/mobile/src/screens/shop/ShopScreen.tsx` — 8+ hardcoded colors
- `apps/mobile/src/screens/campaign/BattleScreen.tsx` — 10+ hardcoded colors
- `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` — 15+ hardcoded colors
- `apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` — 6+ hardcoded colors
- `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` — 4+ hardcoded colors

## Category — frontend

## Fix
Add semantic tokens to `theme/colors.ts` (e.g., `colors.status.success`, `colors.overlay.light`), replace all hardcoded values. Consider a `withOpacity(color, 0.3)` utility.

**Size: Medium** (5 files, many replacements, need new theme tokens)

## Relevant Files
- `apps/mobile/src/theme/colors.ts`
- All 5 screen files listed above

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
