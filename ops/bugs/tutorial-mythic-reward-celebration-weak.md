# Bug: Mythic reward reveal at Stage 10 lacks visual celebration

## Severity — **Low** — Functional but the tutorial's climactic reward moment feels undersized compared to normal pull animations.

## Symptom
When the player completes Stage 10 (Holland's Champion boss fight) and receives the mythic character reward, the RewardModal shows:
- 120x120 portrait (smaller than pull animation reveals)
- "Legendary Reward" text in red (#EF4444) which feels like an error color, not celebration
- No particle burst, screen flash, or dramatic reveal animation
- Compare to pull results screen which has full cinematic animation

This is the tutorial's biggest reward moment but it's visually quieter than a standard 10-pull.

## Root Cause
`RewardModal.tsx` uses a simple GlowCard + portrait with minimal celebration:
- Portrait at 120px (could be 160px+)
- Mythic label uses `rarity.mythic` color (#EF4444 red) instead of celebratory gold
- No particle/burst effects
- No screen flash overlay

## Category — frontend

## Fix
1. Increase portrait to 160px with stronger GlowCard glow
2. Change mythic label color to gold (#FDE68A) or warm orange (#F97316)
3. Add a brief (200ms) white screen flash on reveal
4. Add particle burst or sparkle animation around portrait
5. Consider adding a dramatic camera zoom effect

**Size estimate: Medium** (1-2 files + possible particle system)

## Relevant Files
- `zombie/apps/mobile/src/components/tutorial/RewardModal.tsx` — Reward display

## Discovered By
Tutorial Visual QA Agent — 2026-02-18
