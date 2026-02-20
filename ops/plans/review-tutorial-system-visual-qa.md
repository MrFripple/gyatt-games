# Plan: Tutorial System Visual QA & Narrative Review

> Created: 2026-02-18
> Status: in-progress (Phases 3-5 complete, Phases 1-2 pending emulator fix)
> Priority: P1 (high)
> Type: QA Review (not implementation)

## Summary

Comprehensive visual QA and narrative review of the entire tutorial system (Holland's Hand Holding). Walk through every step of the 15-step FTUE overlay + 10-stage TutorialScreen, screenshotting after every new dialogue/message, evaluating UI clarity, CTA visibility, visual polish, and narrative flow.

## Review Scope

The tutorial has two layers:
1. **FTUE Overlay** (15 guided steps, steps 0-14) — persistent overlay on top of game screens
2. **TutorialScreen** (10 stage cards, stages 1-10) — standalone screen with Holland's dialogue + battle stages

### Current FTUE Step Flow (what the player experiences)

| Step | Screen | Holland Says | Action | Completes Stage |
|------|--------|-------------|--------|-----------------|
| 0 | Home | Welcome + currency intro | Tap to continue | — |
| 1 | Home | Daily login mention | Tap to continue | Stage 1 |
| 2 | Home | "Go to Resurrect tab" | Navigate → Gacha | — |
| 3 | Gacha | Rarity tiers + pity system | Tap to continue | — |
| 4 | Gacha | "Do your first pull!" | Pull 1x (spotlight) | Stage 2 |
| 5 | PullResults | Element intro | Tap to continue | — |
| 6 | Home | "Time for first battle!" | Battle 0 (2 waves) | Stage 3 |
| 7 | Gacha | 10-pull + dupes + Soul Resonance | Tap to continue | — |
| 8 | Gacha | "Do a 10-pull!" | Pull 10x (spotlight) | Stage 4 |
| 9 | Gacha | "Go to Collection" | Navigate → Inventory | — |
| 10 | Inventory | Element cycle, examine character | View detail (spotlight) | Stage 5 |
| 11 | Home | "Full team fight!" | Battle 1 (4v3) | Stage 6 |
| 12 | Home | "Skills & ultimates!" | Battle 2 (tougher 4v3) | Stage 7 |
| 13 | Inventory | "Level up + set favorite" | Level up + favorite | Stage 8 |
| 14 | Home | "Continue in Holland's Training" | Tap to continue → TutorialScreen | — |

Then **TutorialScreen** stages 9-10:
- Stage 9: Rescue Mission (infection battle)
- Stage 10: Holland's Champion (boss fight + mythic reward)

### Tutorial Battles (5 total)

| Battle # | Stage | Name | Teaching Focus | Waves |
|----------|-------|------|---------------|-------|
| 0 | 3 | First Blood | Basic combat + element advantage | 2 waves |
| 1 | 6 | Full Force | Team formation (4v3) | 1 wave |
| 2 | 7 | The Gathering Storm | Skills & ultimates | 1 wave |
| 3 | 9 | Rescue Mission | Infection rescue | 1 wave |
| 4 | 10 | Holland's Champion | Boss fight (graduation) | 1 wave |

---

## Review Checklist

### Dimension 1: Screenshot Every Message

Screenshot after every distinct visual state change:
- Every Holland dialogue line (typewriter text fully displayed)
- Every spotlight activation (glow border + pointing finger visible)
- Every tab navigation transition (finger pointing at tab bar)
- Every battle pre-dialogue, mid-dialogue, post-dialogue overlay
- Every reward modal / stage completion popup
- Every pull animation → results screen
- The TutorialScreen itself (stage cards list view)
- The congratulations screen when all stages are complete
- The collapsed pill state ("Holland has something to say...")
- The skip confirmation dialog

**Deliverable:** Numbered screenshot set covering every visual state.

### Dimension 2: CTA Visibility — "Never Tell Them to Click What's Not On Screen"

For EVERY step that asks the player to do something, verify:

| Check | What to Look For |
|-------|-----------------|
| **CTA on screen?** | If Holland says "Tap the Resurrect tab" — is the Resurrect tab visible and reachable? |
| **No obscured buttons** | Does the overlay panel cover the element the player needs to interact with? |
| **Tab visibility** | Are locked tabs hidden? (Progressive unlock: Home only → +Gacha → +Inventory → +Campaign) |
| **Scroll position** | If the CTA is below the fold, does the screen auto-scroll to it? |
| **Modal/overlay conflicts** | Does any modal block the target element? |
| **Button state** | Are buttons enabled/disabled at the right times? |

**Critical cases to verify:**
- Step 2: "Tap the Resurrect tab" — is the Gacha tab visible in the tab bar?
- Step 4: "Perform a single pull" — is the 1x pull button visible under the overlay?
- Step 6: "Complete the training battle" — is the tutorial banner visible on Home screen?
- Step 8: "Perform a 10-pull" — is the 10x pull button visible? Does the player have enough currency?
- Step 9: "Tap the Collection tab" — is the Inventory tab visible?
- Step 10: "View a character detail" — is the character grid visible? Does the spotlight hit the first card?
- Step 13: "Level up + set favorite" — are the level up AND favorite buttons both accessible?

### Dimension 3: Visual Indicators — Glowing / Pointing Fingers

For every step with a spotlight target, verify:

| Element | Expected Behavior |
|---------|------------------|
| **GlowBorder** | Pulsing accent-colored border (3px) around target element, opacity cycling 0.4→1 |
| **SpotlightMask** | Dimmed background with cutout around the target element |
| **SpotlightPointer** | Bouncing hand-pointing-up icon below the spotlighted element |
| **BouncingArrow** | For navigate steps: hand-pointing-down bouncing above the target tab |
| **AndroidGlowLayer** | On Android: green glow pulse behind the pointer icons |

**Steps with spotlight targets:**
- Step 2: `tab-Gacha` — BouncingArrow pointing at Gacha tab
- Step 3: `banner-carousel` — SpotlightMask + GlowBorder on banner carousel
- Step 4: `pull-button-1x` — SpotlightMask + SpotlightPointer on 1x pull button
- Step 6: `tutorial-banner` — SpotlightMask + SpotlightPointer on tutorial banner card
- Step 8: `pull-button-10x` — SpotlightMask + SpotlightPointer on 10x pull button
- Step 9: `tab-Inventory` — BouncingArrow pointing at Inventory tab
- Step 10: `character-grid-first` — SpotlightMask + SpotlightPointer on first character card
- Step 11: `tutorial-banner` — SpotlightMask + SpotlightPointer on tutorial banner
- Step 12: `tutorial-banner` — SpotlightMask + SpotlightPointer on tutorial banner

**Check:** Are the nativeIDs actually set on these components? If a nativeID is missing, the spotlight registry returns null and no spotlight appears.

### Dimension 4: Aesthetic Quality — "World-Class Tutorial Experience?"

Rate each of the following 1-10 and provide specific improvement suggestions:

| Aspect | What to Evaluate |
|--------|-----------------|
| **Holland's portrait** | Does it look polished? Does it fit the game's visual style? Is the circular crop good? |
| **Dialogue bubble** | Is the gradient glass panel visually appealing? Is text readable? Font size? |
| **Typewriter animation** | Is the speed comfortable (20ms/char)? Too fast? Too slow? |
| **Stage cards** | Are the completed/current/locked states visually distinct enough? |
| **Progress bar** | Does it communicate progress clearly? |
| **Reward modal** | Does it feel celebratory? Does it feel earned? |
| **Battle pre/post dialogue** | Does the overlay look good over the battle scene? |
| **Spotlight glow** | Is the pulsing glow noticeable but not distracting? |
| **Bouncing arrows** | Are they clearly pointing at the right thing? |
| **Color scheme** | Does the tutorial UI match the game's dark theme? |
| **Font hierarchy** | Is Holland's name, dialogue text, and instruction text clearly differentiated? |
| **Spacing & layout** | Is there enough breathing room? Is anything cramped? |
| **Transitions** | Are FadeIn/SlideIn animations smooth? Any jank? |
| **Battle scenes** | Do the tutorial battles look as good as regular battles? |
| **Holland's different poses** | Base vs battle vs proud — are they distinct and appropriate? |

**Overall question:** If this was the first thing a new player saw, would they think "this is a AAA mobile game" or "this feels indie/unpolished"?

### Dimension 5: Narrative Flow — "Does the Story Work?"

#### Current narrative arc:
```
ACT 1 (Steps 0-8): HOPE — "You're special, let me show you"
  - Welcome → First pull → First battle → 10-pull

ACT 2 (Steps 9-12): RISING STAKES — "It's getting dangerous"
  - Character detail → Full team battle → Skills battle

ACT 3 (Steps 13-14): PREPARATION — "Power up NOW"
  - Level up + favorite → Handoff to TutorialScreen

ACT 4 (TutorialScreen Stage 9): CRISIS — "We're losing someone"
  - Infection rescue battle

ACT 5 (TutorialScreen Stage 10): TRIUMPH — "You did it"
  - Boss fight → Mythic reward → Graduation
```

#### Known concern: Battle placement after first pull

The user feels battle should come right after the first pull. Current flow:
```
Step 4: First pull (Gacha)
Step 5: Pull results + element intro (PullResults)
Step 6: First battle (Home → TutorialBattle)
```

Steps 5→6 is already pretty tight. **But** the player has to:
1. See pull results (step 5 — tap to continue)
2. Get navigated back to Home screen
3. See Holland say "Time for your first real test!" (step 6)
4. Get spotlighted to the tutorial banner on Home
5. Tap to go to TutorialScreen
6. Tap "Begin Battle" on the stage card
7. THEN actually enter the battle

**That's 5+ taps and 2 screen transitions between "here's your first character" and "now use them in battle."** The user's instinct is right — this feels disconnected. Battle should feel like the immediate next thing.

#### Questions to evaluate:
1. Does the transition from pull → battle feel natural or jarring?
2. Is there too much dialogue between action moments?
3. Does the pacing feel right? (How many "tap to continue" dialogue-only steps before the player gets to DO something?)
4. Is the element advantage lesson (wave 2 of battle 0) landing? Does it feel connected to the pull results?
5. Does the story make emotional sense? (Hope → Tension → Crisis → Triumph)
6. Is Holland's tone consistent? (Currently: friendly mentor → concerned → panicked → proud)
7. Do the narrative stakes escalate? Or does it feel flat?
8. Is there a lull in the middle (steps 7-10) where it's too much "go here, do this" without story?
9. Does the handoff from FTUE overlay (step 14) to TutorialScreen feel smooth or does it feel like "the tutorial restarted"?
10. When the player finishes, do they feel like they experienced a story or just completed a checklist?

#### Proposed flow improvement (for discussion):

```
CURRENT:                           PROPOSED:
Step 0: Welcome                    Step 0: Welcome
Step 1: Daily login                Step 1: Daily login → Stage 1
Step 2: Navigate to Gacha          Step 2: Navigate to Gacha
Step 3: Rarity/pity lesson         Step 3: Brief banner intro
Step 4: First pull → Stage 2       Step 4: First pull → Stage 2
Step 5: Pull results + elements    Step 5: Pull results (brief)
Step 6: Battle 0 → Stage 3         Step 6: IMMEDIATE battle → Stage 3
  (but 5+ taps to get there)         (navigate directly to battle, no detour through Home/TutorialScreen)
Step 7: 10-pull lesson             Step 7: Post-battle element lesson
Step 8: 10-pull → Stage 4          Step 8: 10-pull → Stage 4
...                                ...
```

The key insight: **Pull → see character → FIGHT with that character** should be one fluid motion, not pull → results → back to Home → dialogue → TutorialScreen → tap Begin Battle → pre-dialogue → fight.

---

## Execution Plan

### Phase 1: Screenshot Walkthrough (Agent 13 — Tutorial QA)

Boot the Android emulator, start a fresh tutorial (new account or reset), and screenshot every state change:

1. Boot emulator + ensure app is installed (Agent 9 if needed)
2. Start tutorial from Step 0
3. Screenshot after every:
   - Holland dialogue appears (typewriter complete)
   - Spotlight activates on a target
   - Tab navigation arrow appears
   - Screen transition occurs
   - Battle pre/mid/post dialogue
   - Reward modal
   - Stage completion
4. Save to `android-logs/screenshots/tutorial-review-YYYY-MM-DD/`

### Phase 2: Visual QA Review

For each screenshot from Phase 1, evaluate against Dimensions 2-4:
- CTA visible? Spotlight working? Aesthetic quality?
- Create findings document with specific callouts per step

### Phase 3: Narrative Flow Assessment

Using the screenshots + code reading:
- Map the emotional arc
- Identify pacing problems
- Evaluate the pull → battle transition
- Recommend specific reordering if needed

### Phase 4: Art Assessment

Evaluate all tutorial-specific art assets:
- Holland portrait (base, battle, proud poses)
- Tutorial banner on Home screen
- Stage card designs
- Reward modal design
- Battle scenes during tutorial

### Phase 5: Bug Filing + Recommendations

- File bug tickets for broken CTAs, missing spotlights, visual glitches
- Create recommendations doc for narrative/flow changes
- Create recommendations doc for art/aesthetic upgrades

## Output

| Artifact | Location |
|----------|----------|
| Screenshots | `android-logs/screenshots/tutorial-review-2026-02-18/` |
| Visual QA report | `ops/qa-reports/tutorial-visual-qa-2026-02-18.md` |
| Narrative review | `ops/qa-reports/tutorial-narrative-review-2026-02-18.md` |
| Bug tickets | `ops/bugs/tutorial-*.md` |

## Key Files

| File | Purpose |
|------|---------|
| `apps/mobile/src/stores/tutorial.ts` | FTUE step definitions (15 steps) |
| `apps/mobile/src/components/tutorial/TutorialOverlay.tsx` | Main overlay component |
| `apps/mobile/src/components/ui/TutorialSpotlight.tsx` | Spotlight glow + arrow |
| `apps/mobile/src/components/tutorial/HollandDialogue.tsx` | Dialogue bubble |
| `apps/mobile/src/components/tutorial/StageCard.tsx` | Stage cards for TutorialScreen |
| `apps/mobile/src/screens/tutorial/TutorialScreen.tsx` | 10-stage progress screen |
| `apps/mobile/src/screens/tutorial/TutorialBattleScreen.tsx` | Tutorial battle flow |
| `apps/mobile/src/data/tutorial-battle-data.ts` | 5 tutorial battles + Holland dialogue |
| `apps/mobile/src/components/tutorial/SpotlightMask.tsx` | Spotlight dimming mask |
| `apps/mobile/src/components/tutorial/RewardModal.tsx` | Reward claim modal |
| `apps/mobile/src/components/tutorial/WelcomeBonusModal.tsx` | Welcome bonus overlay |
| `apps/mobile/src/stores/spotlight-registry.ts` | Spotlight target registration |
