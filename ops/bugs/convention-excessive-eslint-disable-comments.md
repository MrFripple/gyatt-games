# Bug: Excessive eslint-disable comments for react-hooks/exhaustive-deps

## Severity — **Low** — Convention violation, potential stale closure bugs

## Symptom
12+ `eslint-disable-next-line react-hooks/exhaustive-deps` suppressions across 6 screen files. Some may mask real dependency bugs (stale closures).

## Root Cause
Developers suppressed the linter instead of fixing hook dependencies.

Affected files:
- `screens/gacha/BannerCarouselScreen.tsx` — 2 suppressions
- `screens/gacha/PullAnimationScreen.tsx` — 3 suppressions
- `screens/campaign/BattleScreen.tsx` — 2 suppressions
- `screens/inventory/CharacterDetailScreen.tsx` — 3 suppressions
- `screens/shop/ShopScreen.tsx` — 1 suppression
- `screens/home/HomeScreen.tsx` — 1 suppression

## Category — frontend

## Fix
Audit each individually. Intentional ones need explanatory comments (why the dep is excluded). Unintentional ones need proper `useCallback`/`useMemo` wrapping.

**Size: Medium** (12+ sites to audit, each needs individual analysis)

## Relevant Files
- All 6 screen files listed above under `apps/mobile/src/`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
