# Clean Code Sweep Report — Mobile Frontend Cleanup Correctness

**Date:** 2026-02-15
**Scope:** `zombie/apps/mobile/src/` — all 106 TypeScript/TSX source files
**Primary focus:** useEffect cleanup correctness during navigation
**Secondary focus:** dead code, unused imports, convention violations

---

## Summary

| Metric | Count |
|--------|-------|
| Files scanned | 106 |
| Cleanup issues found | 2 (non-trivial) |
| Unused imports | 2 (trivial) |
| Dead stylesheet properties | 2 (trivial) |
| **Overall cleanup health** | **Good** |

---

## Tickets Filed

| # | Ticket | Severity | Title |
|---|--------|----------|-------|
| 1 | `mobile-missing-animation-cleanup-pull-results.md` | Medium | PullResultsScreen missing cancelAnimation cleanup for 3 header shared values |
| 2 | `mobile-missing-bgm-cleanup-pull-animation.md` | Low | PullAnimationScreen has no BGM cleanup on unmount |
| 3 | `mobile-unused-imports-dead-styles.md` | Low | 4 trivial dead code items across 4 files |

---

## Verified Clean Components

All of the following were verified to have correct cleanup patterns:

| File | Cleanup Pattern |
|------|-----------------|
| BannerCarouselScreen | `cancelAnimation(titleGlow)` in useEffect return |
| BattleScreen | `clearInterval(timerRef)` + focus tracking |
| PullAnimation | All 22 shared values cancelled + timeout cleared |
| PullRevealCard | Timer cleanup (flipTimer, newBadgeTimer), mouse listeners removed on web |
| CountdownTimer | `clearInterval(intervalRef)` |
| AmbientParticles | `cancelAnimation` for all 3 shared values per particle |
| CinematicIntro | Both timeouts cleared, all 7 shared values cancelled |
| LightningFlash | `cancelAnimation(flash)` |
| GlowCard | `cancelAnimation(glowOpacity)` |
| BannerCard | `cancelAnimation(badgeGlow)` + `cancelAnimation(shimmerX)` |
| PullButton | `cancelAnimation(glowPulse)` + `cancelAnimation(shimmerX)` |
| PityBar | `cancelAnimation(fillWidth)` + `cancelAnimation(glowOpacity)` |
| InfectionCard | `cancelAnimation(glowOpacity)` |
| HeroParticles | `cancelAnimation` for all 3 shared values per mote |
| DailyDeal | `clearInterval` |
| useCharacterAnimations | `cancelAnimation` for all 3 effects on focus loss |
| VideoBackground (Web) | GPU decoder release on unmount |
| VideoBackground (Native) | `mountedRef` guard preventing setState after unmount |
| AnimatedPortrait | `mountedRef` pattern + player status listener cleanup |
| useScreenFocus | Proper useFocusEffect cleanup |
| HomeScreen (QuickLink, DailyRitualCard) | `cancelAnimation` on focus change |
| LoginScreen (SignInButton) | `cancelAnimation(shimmerX)` |
| ShopScreen | `clearTimeout` |
| InfectionStatusScreen | `useFocusEffect` with proper cleanup return |
| App.tsx | `AppState.addEventListener` removed |

---

## Positive Patterns Observed

- **Consistent animation cleanup** — nearly every component using Reanimated shared values follows the `return () => cancelAnimation(...)` idiom
- **Systematic screen focus handling** — `useScreenFocus` hook and `useFocusEffect` are used consistently to pause animations/BGM when screens go off-screen
- **mountedRef guard pattern** — used correctly in VideoBackground and AnimatedPortrait to prevent setState after unmount
- **Pure Zustand stores** — no side effects or subscriptions requiring cleanup
- **React Query hooks** — used correctly with no manual cleanup needed
- **Timer/interval cleanup** — handled properly in BattleScreen, CountdownTimer, DailyDeal, ShopScreen

## Patterns to Watch

- **BGM cross-screen coupling** — `playTemporaryBGM`/`restoreBGM` pairs split across PullAnimationScreen and PullResultsScreen create fragile dependencies. If a third screen enters the flow or an error boundary catches between them, BGM state could become inconsistent.
- **CountdownTimer onExpire** — accepts callback in useEffect deps. If parent doesn't memoize it, interval recreates every render. Works today but fragile for future callers.
