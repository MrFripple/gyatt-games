# Bug: FTUE → TutorialScreen handoff feels like a restart, not a continuation

## Severity — **Low** — Functional but creates a narrative discontinuity that weakens the tutorial experience.

## Symptom
Step 14 promises "The most important lessons — and the greatest dangers — are still ahead." Then the overlay disappears and the player sees the Home screen with a tutorial banner. Tapping it enters TutorialScreen — a completely different visual language (card-based stage list vs floating overlay panel). There's no Holland greeting on entry, no narrative bridge, and stages 9-10 (the promised "greatest dangers") are locked and hidden.

## Root Cause
Three issues:
1. **No entry dialogue** on TutorialScreen after Step 14 handoff
2. **Visual discontinuity** — overlay panel → full screen card grid (different layout paradigm)
3. **Stages 9-10 hidden** — locked stages show "???" with no title preview, hiding the narrative payoff (Rescue Mission, Holland's Champion)

## Category — frontend

## Fix
1. **Add entry dialogue** when TutorialScreen first opens after Step 14: Holland portrait + "Here's our training program. Complete each stage to earn rewards — and prepare for what's coming."
2. **Tease locked stages** — Show stage 9-10 titles ("Rescue Mission", "Holland's Champion") even when locked, to create anticipation.
3. **Match styling** — Use HollandDialogue component styling for TutorialScreen's header Holland area for visual continuity.

**Size estimate: Medium** (2-3 files)

## Relevant Files
- `zombie/apps/mobile/src/screens/tutorial/TutorialScreen.tsx` — Add entry dialogue, tease locked stages
- `zombie/apps/mobile/src/components/tutorial/StageCard.tsx` — Show title for locked stages 9-10
- `zombie/apps/mobile/src/stores/tutorial.ts` — Track "first TutorialScreen visit" state

## Discovered By
Tutorial Narrative Review Agent — 2026-02-18
