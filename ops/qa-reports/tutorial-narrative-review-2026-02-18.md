# Tutorial System — Narrative Flow Review

> Date: 2026-02-18
> Reviewer: Narrative Flow Agent (Phase 3 of Tutorial Visual QA Plan)
> Scope: All 15 FTUE steps (0-14) + TutorialScreen stages 1-10 + 5 tutorial battles

---

## Executive Summary

The tutorial system ("Holland's Hand Holding") has a **well-structured three-act arc** that escalates from friendly onboarding to genuine crisis, but suffers from a **pacing trough in the middle** (steps 7-11) where Holland degrades from a mentor character into a GPS voice giving navigation instructions. The opening is warm, the ending is strong (Battle 3's infection panic is genuinely dramatic), but the middle feels like a checklist.

**Overall narrative score: 6.5/10** — framework is solid, execution needs tightening.

---

## 1. Emotional Arc Map

### Complete Holland Dialogue Sequence

| Step | Screen | Holland's Words (abbreviated) | Emotional Beat |
|------|--------|-------------------------------|----------------|
| 0 | Home | "Welcome, fresh Necromancer! I've been watching for someone like you..." | WARMTH — flattery, mentorship |
| 1 | Home | "Come back every day. The Dead Zone rewards loyalty..." | PRACTICAL — retention hook |
| 2 | Home | "Time for your first Resurrection! Tap the Resurrect tab below." | EXCITEMENT — first action |
| 3 | Gacha | "See these banners? Standard always available, Limited for short time..." | LECTURE — mechanics dump |
| 4 | Gacha | "Now tap Pull to summon your first character! Let's see who fate sends you." | DRAMA — "fate" framing |
| 5 | PullResults | "Look who joined your horde! Notice the element icon..." | CELEBRATION (brief) |
| 6 | Home | "Time for your first real test!" | ESCALATION — first combat |
| **B0 pre** | Battle | "Let's see your new recruit in action! Weak targets for training." | PEDAGOGY — combat lesson |
| **B0 mid** | Battle | "Good work! But the next enemy is different... Frost element." | TWIST — element advantage |
| **B0 post** | Battle | "See that bonus damage? That's element advantage!" | TRIUMPH — lesson learned |
| 7 | Gacha | "Great fight! 10-pulls are more efficient, dupes aren't wasted..." | LECTURE — mechanics |
| 8 | Gacha | "Now do a 10-pull! Duplicates are secretly the best pulls." | MILD EXCITEMENT |
| 9 | Gacha | "Head over to the Collection tab to examine them up close." | GPS VOICE |
| 10 | Inventory | "Tap on any character. You'll see their element, class, stats..." | GPS VOICE |
| 11 | Home | "Your horde is ready for combat. Time to fight with a full team of 4!" | MILD ESCALATION |
| **B1 pre** | Battle | "Time to unleash your full horde! Pick 4 fighters." | ESCALATION — team combat |
| **B1 post** | Battle | "Now that's a proper squad! Experiment with compositions." | AFFIRMATION |
| 12 | Home | "These enemies are tougher. Skills, cooldowns, ultimates..." | WARNING — difficulty rising |
| **B2 pre** | Battle | "Something is stirring in the outer zones..." | **NARRATIVE TURN** |
| **B2 pre** | Battle | "We're going to need this." | **SHARED THREAT** ("we") |
| **B2 post** | Battle | "The Hollowing is spreading faster than expected. Prepare yourself." | **CRISIS FORESHADOW** |
| 13 | Inventory | "Level up your strongest. I'm not going to lie... you're going to need it." | URGENCY — breaking character |
| 14 | Home | "Our story isn't over. The greatest dangers are still ahead." | CINEMATIC PROMISE |
| **B3 pre** | Battle | "No. No no no — the Feral Tide just hit. One of yours is INFECTED." | **PANIC — narrative climax** |
| **B3 pre** | Battle | "Not on my watch. Let's GO." | **HEROISM** |
| **B3 post** | Battle | "We got the shards. I... I wasn't sure we'd make it." | RELIEF + VULNERABILITY |
| **B4 pre** | Battle | "This is your graduation exam. My personal champion." | CEREMONY |
| **B4 post** | Battle | "You actually beat my champion. I'm genuinely impressed." | **TRIUMPH — earned payoff** |

### Arc Visualization

```
Emotional
Intensity
    │
 10 │                                                              ╭─╮ B3 PANIC
    │                                                             ╱   ╲
  8 │                                                    B2 ─────╯     ╲──── B4 TRIUMPH
    │                              B0 twist
  6 │         ╭──╮ first pull     ╱─╮
    │        ╱    ╲   ╱──╮       ╱   ╲
  4 │  ╭────╯      ╲╱    ╲─────╯     ╲
    │ ╱                    ╲           ╲
  2 │╱                      ╲───────────╲ ◄── PACING TROUGH (steps 7-11)
    │
  0 └──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──
       0  1  2  3  4  5  6  B0 7  8  9 10 11 B1 12 B2 13 14 B3 B4
                                FTUE Step / Battle
```

### Arc Assessment

| Act | Steps | Target Emotion | Achieved? | Notes |
|-----|-------|---------------|-----------|-------|
| HOPE | 0-1 | Warm welcome | Yes | Holland is charming, flattering |
| DISCOVERY | 2-5 | Excitement of first pull | Mostly | Step 3 is a mechanics dump that kills momentum |
| FIRST COMBAT | 6+B0 | Thrill of first fight | Yes | Element advantage twist is well-placed |
| TEAM BUILDING | 7-11 | Growing power fantasy | **No** | Feels like a GPS/checklist, not empowerment |
| RISING STAKES | 12+B2 | Growing dread | **Yes — strong** | "Something is stirring" is the best line in the tutorial |
| PREPARATION | 13-14 | Urgency | Yes | "You're going to need it" lands well |
| CRISIS | B3 | Panic, heroism | **Yes — excellent** | "No. No no no" is genuine emotion |
| TRIUMPH | B4 | Earned victory | Yes | "I'm genuinely impressed" is satisfying closure |

---

## 2. Pacing Analysis

### Action vs. Dialogue Steps

| Step | Type | Player Does... |
|------|------|----------------|
| 0 | Dialogue | Tap to continue |
| 1 | Dialogue | Tap to continue |
| 2 | Navigate | Tap Gacha tab |
| 3 | Dialogue | Tap to continue |
| 4 | **ACTION** | Pull 1x |
| 5 | Dialogue | Tap to continue |
| 6 | **ACTION** | Battle 0 |
| 7 | Dialogue | Tap to continue |
| 8 | **ACTION** | Pull 10x |
| 9 | Navigate | Tap Inventory tab |
| 10 | **ACTION** | View character detail |
| 11 | **ACTION** | Battle 1 |
| 12 | **ACTION** | Battle 2 |
| 13 | **ACTION** | Level up + favorite |
| 14 | Dialogue | Tap to continue → TutorialScreen |

**Pattern:** Dialogue → Dialogue → Nav → Dialogue → ACTION → Dialogue → ACTION → Dialogue → ACTION → Nav → ACTION → ACTION → ACTION → ACTION → Dialogue

**Observations:**
- **Steps 0-3:** 3 dialogue/nav steps before first action (acceptable for onboarding)
- **Steps 5-7:** 2 dialogue steps between first battle and next action (acceptable)
- **Steps 9-13:** Dense action block but **no narrative thread** connecting them
- The middle section (7-11) has actions, but they feel directionless because Holland isn't telling a story

### The Pacing Trough (Steps 7-11)

These 5 steps form the weakest section:

| Step | Holland Says | Feels Like... |
|------|-------------|---------------|
| 7 | "Pro tip — 10-pulls are efficient, dupes fuse..." | **Tutorial textbook** |
| 8 | "Now do a 10-pull!" | **Instruction** |
| 9 | "Head to the Collection tab" | **GPS navigation** |
| 10 | "Tap any character. You'll see element, class, stats..." | **Feature walkthrough** |
| 11 | "Time to fight with a full team of 4!" | **Directive** |

Holland stops being a *character* and becomes a *UI guide*. There's no story reason to visit Inventory. No narrative stakes to the 10-pull. No personality in the navigation instructions.

**Fix: Add one narrative bridge line between steps 8 and 9:**
> "Excellent recruits! You're building a real army now. But we need to understand them better — knowledge is power in the Dead Zone. Let me show you how to develop them into true powerhouses."

This single line reframes the Inventory visit as character development, not bureaucracy.

---

## 3. Pull → Battle Transition (Key Concern)

### Current Flow: 7 Taps + 2 Screen Transitions

```
Step 4: Tap "Pull 1x" button                    → PullAnimationScreen (5-6s cinematic)
        Tap to see results                       → PullResultsScreen
Step 5: Tap through Holland's element dialogue    → (still PullResults)
        Auto-advance to Step 6                   → Navigate back to Home
Step 6: Tap through "Time for your first test!"  → (Home screen, tutorial banner spotlit)
        Tap tutorial banner                      → TutorialScreen
        Tap "Begin Battle" on Stage 3 card       → TutorialBattleScreen
        Tap through 3 pre-battle dialogue lines  → Battle starts
```

**Total: ~7 taps + 2 screen transitions (PullResults → Home → TutorialBattle)**

### Why This Is a Problem

The player just got their first character. The emotional high is "I have a fighter!" The natural next thought is "Let me USE them!" But instead:

1. They read about elements (good, brief)
2. They get sent back to Home (disconnect)
3. They read about the "first test" (re-hype needed)
4. They navigate to TutorialScreen (new screen, confusion)
5. They tap "Begin Battle" (another tap)
6. They read 3 pre-battle lines (more waiting)

The emotional momentum from the pull is gone by the time they fight.

### Proposed Fix

**Option A (minimal code change):** After Step 5 completes, auto-navigate directly to TutorialBattle instead of routing through Home → TutorialScreen. Skip Step 6 dialogue (merge it into B0 pre-dialogue).

**Option B (narrative improvement):** Change Step 5 dialogue to:
> "Look who joined your horde! Let's put them to work immediately — I've got a training battle ready."

Then auto-navigate to TutorialBattle. Saves 3-4 taps and keeps momentum.

**Code impact:** Modify `tutorial.ts` Step 5/6 to navigate directly to `TutorialBattle` instead of returning to Home.

---

## 4. FTUE → TutorialScreen Handoff

### The Disconnect

Step 14 (FTUE overlay on Home):
> "I've shown you the ropes... But our story isn't over. The most important lessons — and the greatest dangers — are still ahead."

Then: overlay disappears, player sees Home screen, must tap tutorial banner, enters TutorialScreen (completely different visual language — card-based stage list).

### Problems

1. **Visual discontinuity:** Overlay (minimal, floating panel) → Full screen (card grid). Feels like entering a different app section.
2. **Narrative cliff:** "Greatest dangers ahead" → you see a progress bar and locked stage cards. Where's the danger?
3. **Stages 9-10 are locked:** The narrative payoff (Infection battle, Boss fight) isn't visible until the player grinds through stages 1-8 on TutorialScreen.
4. **No Holland greeting on TutorialScreen entry:** After the cinematic promise of Step 14, TutorialScreen has no welcoming dialogue from Holland.

### Proposed Fixes

1. **Add entry dialogue:** When TutorialScreen first opens after Step 14, show Holland in the header saying "Here's our training program. Complete each stage to earn rewards — and prepare for what's coming."
2. **Tease locked stages:** Show stages 9-10 titles ("Rescue Mission", "Holland's Champion") even when locked, so the player sees the narrative arc ahead.
3. **Visual bridge:** Match the dialogue panel styling from FTUE overlay to TutorialScreen's Holland portrait area.

---

## 5. Holland's Character Arc

### Tone Analysis

| Phase | Holland Is... | Quality |
|-------|--------------|---------|
| Steps 0-4 | Warm mentor, slightly flattering | Good |
| Steps 5-6 | Encouraging teacher | Good |
| Steps 7-10 | **GPS voice, feature guide** | **Weak — no personality** |
| Steps 11-12 | Returning to mentor, slight concern | Recovering |
| B2 | Ally with shared threat ("we") | **Strong** |
| Step 13 | Breaking character, urgent | **Very strong** |
| B3 | Panicked, heroic ("Not on my watch") | **Excellent** |
| B4 | Proud, emotional ("genuinely impressed") | **Satisfying** |

### Holland's Character Problem

Holland has a personality at the start (warm, slightly mysterious) and end (protective, heroic, emotional). In the middle, he becomes invisible — just a text-delivery system for game instructions.

**Fix:** Give Holland one personality moment in the middle section. After the 10-pull (step 8):
> "Ha! Look at that haul. You know, when I first started, I couldn't pull a Common to save my life. You've got real talent, Necromancer."

This adds: humor, backstory, personality continuity, and a break from instructional tone.

---

## 6. Spotlight / CTA Issues Found

### Missing Spotlight: Step 13

Step 13 requires the player to "Level up + set favorite" but has `spotlightTarget: null`. The player must figure out where to tap without any visual guidance. This is the only `perform_action` step without a spotlight.

**Should spotlight:** The first character card in the inventory grid (directing player to open detail where level-up and favorite buttons live).

### Navigation Redundancy: Steps 6, 11, 12

All three steps navigate to Home → spotlight `tutorial-banner` → player taps into TutorialScreen → player taps "Begin Battle." This pattern works the first time but is repetitive by the third time.

**Should:** Auto-navigate to TutorialBattle for steps 11 and 12 (player already knows the flow).

### Spotlight Registry Concern

The `spotlight-registry.ts` has `register()` but no `unregister()`. If a component unmounts (screen transition), its spotlight layout remains in the registry with stale coordinates. This could cause spotlights to appear at wrong positions after screen transitions.

---

## 7. Top Recommendations (Priority Order)

### P0 — Critical Pacing Fix

**Add narrative bridge between steps 8 and 9.** One dialogue line that reframes the Inventory visit as empowerment, not bureaucracy. Fixes the pacing trough.

### P1 — Pull → Battle Shortcut

**Auto-navigate from Step 5 → TutorialBattle.** Skip the Home → TutorialScreen → Begin Battle detour. Merge Step 6 dialogue into B0 pre-dialogue. Saves 3-4 taps and preserves emotional momentum from first pull.

### P1 — Missing Spotlight (Step 13)

**Add spotlight on first character card in Inventory grid** for Step 13. Without this, players don't know where to tap for "level up + favorite."

### P2 — Battle Navigation Shortcut (Steps 11-12)

**Auto-navigate to TutorialBattle** for battles 1 and 2 instead of routing through Home → tutorial banner → TutorialScreen → Begin Battle. Player already knows the flow.

### P2 — Holland Personality in Middle

**Add one humor/backstory line** in the steps 7-10 range. Keeps Holland feeling like a character, not a UI guide.

### P3 — TutorialScreen Entry Dialogue

**Show Holland greeting** when TutorialScreen first opens after Step 14. Bridge the visual/narrative gap between FTUE overlay and stage-based screen.

### P3 — Tease Locked Stages

**Show stage 9-10 titles** even when locked. Creates anticipation for the narrative payoff.

### P3 — Spotlight Registry Cleanup

**Add `unregister()` to spotlight registry** to prevent stale layouts after screen transitions.

---

## 8. Final Verdict

**Would a new player feel story or checklist?**

- First 6 steps: **Story** (warm mentor, first pull, first fight)
- Steps 7-11: **Checklist** (go here, tap this, do that)
- Steps 12+: **Story again** (rising threat, crisis, triumph)

The tutorial has the bones of a great narrative experience. Battle 3 (infection rescue) is genuinely dramatic — "No. No no no" is the kind of line that makes players remember a tutorial. But the middle section deflates the experience. The fix is surgical: one bridge dialogue line + one auto-navigation shortcut = the tutorial goes from "fine" to "memorable."
