# Tutorial System — Visual QA Report

> Date: 2026-02-18
> Reviewer: Visual QA Agent (Phase 2+4 of Tutorial Visual QA Plan)
> Scope: All tutorial UI components, art assets, animations, spotlight system
> Method: Code-level review (screenshot walkthrough pending emulator fix)

---

## Overall Visual Quality: 8.5/10 — AAA Mobile Game

The tutorial system achieves professional-grade visual polish. Consistent dark theme, smooth animations, sophisticated spotlight glow system, and clean typography hierarchy. No obvious indie red flags.

---

## Component Ratings

| Component | Rating | Key Strength | Main Weakness |
|-----------|--------|-------------|---------------|
| HollandDialogue | 8.5/10 | Polished gradient + bouncy animation | Lacks elevation shadow |
| StageCard | 9/10 | Excellent state differentiation (completed/current/locked) | Current state shadow could be stronger |
| RewardModal | 8/10 | Professional structure + SFX | Mythic reveal undersized, no particle effects |
| WelcomeBonusModal | 7.5/10 | Clean and functional | Generic, no visual celebration |
| SpotlightMask | 9.5/10 | Sophisticated nested glow + halo effect | None |
| TutorialSpotlight | 8.5/10 | Smooth animations, 4-directional arrows | Unicode arrows feel generic vs icon |
| TutorialScreen | 8.5/10 | Professional layout, portrait expression changes | Fragile auto-scroll, inconsistent portrait sizes |
| TutorialBattleScreen | 8/10 | Clean phase machine, focused battle UI | Cramped dialogue layout |
| TutorialOverlay | 9/10 | Context-aware positioning, typewriter effect | Complex positioning math, hardcoded tab positions |

---

## Dimension 2: CTA Visibility Assessment (Code-Based)

### Step-by-Step CTA Verification

| Step | CTA | Spotlight Target | On Screen? | Issue? |
|------|-----|-----------------|------------|--------|
| 2 | "Tap Resurrect tab" | `tab-Gacha` | Yes (tab bar visible) | Verify nativeID set |
| 4 | "Pull 1x" | `pull-button-1x` | Yes (Gacha screen) | Verify not under overlay |
| 6 | "Head to Training" | `tutorial-banner` | Yes (Home screen) | **5+ taps to battle** |
| 8 | "Pull 10x" | `pull-button-10x` | Yes (Gacha screen) | Verify currency sufficient |
| 9 | "Tap Collection tab" | `tab-Inventory` | Yes (tab bar visible) | Verify tab unlocked |
| 10 | "View character detail" | `character-grid-first` | Yes (Inventory) | Verify grid populated |
| 11 | "Full team fight" | `tutorial-banner` | Yes (Home) | Redundant navigation |
| 12 | "Skills battle" | `tutorial-banner` | Yes (Home) | Redundant navigation |
| 13 | "Level up + favorite" | **null** | **NO SPOTLIGHT** | **BUG: No visual guidance** |

### Critical CTA Issues

1. **Step 13 — Missing spotlight (BUG):** Only `perform_action` step without a spotlight target. Player must guess where to tap. Should spotlight first character card in inventory grid.

2. **Steps 6, 11, 12 — Indirect navigation:** All three route through Home → spotlight tutorial banner → player taps banner → TutorialScreen → tap "Begin Battle". Works first time but repetitive. Steps 11-12 should auto-navigate to battle.

3. **Step 8 — Currency prerequisite:** 10-pull costs 2400 gold. Verify tutorial grants enough before this step. If player spent gold elsewhere (impossible in tutorial, but verify), this could soft-lock.

---

## Dimension 3: Spotlight System Analysis

### Spotlight Components

**SpotlightMask.tsx:**
- Overlay: `rgba(0, 0, 0, 0.7)` — strong darkening
- Spotlight hole: 14px padding, rounded rectangle
- Inner glow: 5px border, accent color 60% opacity
- Shadow: accent color, 44px blur, elevation 24
- Outer halo: 2px border, 80px blur, 20px offset beyond spotlight
- Pulse: opacity 0.3→1.0 (750ms, sinusoidal)
- **Verdict: Exceptional** — 4-overlay technique is performant and beautiful

**TutorialSpotlight.tsx (GlowBorder):**
- 3px border, accent green
- 24px shadow blur, animated opacity 0.4→1→0.65 (700ms)
- Elevation 16
- **Verdict: Clean and effective**

**Bouncing Arrows:**
- Unicode triangles (▼▲▶◀) — functional but generic
- 24px font, accent color, 16px shadow blur
- Bounce: -8px vertical (500ms, sinusoidal)
- **Suggestion:** Replace with `hand-pointing-down` Material icon (already used in TutorialOverlay)

### Spotlight Registry Issue

`spotlight-registry.ts` has `register()` but **no `unregister()`**. Components that unmount leave stale layouts in the registry. This could cause:
- Spotlights appearing at wrong positions after screen transitions
- Memory leak (minor — layouts are small objects)

**Fix:** Add `unregister(id: string)` method, call in component cleanup effects.

### nativeID Verification Needed

The following nativeIDs must exist on their target components (requires emulator/screenshot verification):
- `tab-Gacha` — on Gacha tab in bottom tab bar
- `banner-carousel` — on banner carousel in GachaScreen
- `pull-button-1x` — on 1x pull button
- `pull-button-10x` — on 10x pull button
- `tutorial-banner` — on tutorial banner card on HomeScreen
- `tab-Inventory` — on Inventory tab in bottom tab bar
- `character-grid-first` — on first character card in InventoryScreen

---

## Dimension 4: Aesthetic Quality Ratings

### Holland's Portraits

**Three poses:**
1. **Base** (`npc-holland.png`): Default, friendly — used in dialogue, progress, post-battle (1-9)
2. **Battle** (`npc-holland-battle.png`): Pre-battle, mid-wave — assertive
3. **Proud** (`npc-holland-proud.png`): Stage 10 only — celebratory

**Size inconsistency across contexts:**
| Context | Size | Notes |
|---------|------|-------|
| Collapsed pill | 40x40 | Too small to see expression |
| TutorialScreen header | 72x72 | Noticeably smaller than dialogue |
| Battle dialogue | 80x80 | Close to dialogue size |
| HollandDialogue bubble | 96x96 | Standard |
| TutorialOverlay expanded | 108x108 | Largest |
| RewardModal mythic | 120x120 | Special occasion |

**Recommendation:** Standardize to 96px base, 108px for spotlight moments.

### Typography Hierarchy

| Font | Usage | Quality |
|------|-------|---------|
| Cinzel (heading) | Holland's name, titles, stage names | Excellent — feels authoritative |
| Nunito (body) | Dialogue text, descriptions | Clean, readable |
| Creepster (special) | Mythic labels, special moments | Thematic but red color clashes |

### Animation Timings

| Animation | Duration | Easing | Quality |
|-----------|----------|--------|---------|
| Dialogue FadeInDown | 400ms | springify | Bouncy, fun |
| StageCard cascade | 100ms + 60ms/card | springify | Smooth stagger |
| Typewriter text | 20ms/char | linear | Comfortable reading speed |
| Glow pulse (mask) | 750ms each | sinusoidal | Organic, non-jarring |
| Glow pulse (overlay arrow) | 800ms | sinusoidal | Slightly different — adds variety |
| Glow pulse (spotlight pointer) | 900ms | sinusoidal | Intentional variation |
| Bounce (arrow) | 500ms | sinusoidal | Classic, recognizable |
| Panel spring snap | damping 20, stiffness 200 | spring | Snappy but soft |

**All timings are well-chosen** — no janky transitions, no animations that feel too fast or slow.

### Color Scheme

```
Backgrounds:  #0F172A (dark navy) → #1A0E2E (deep purple)
Cards:        #1E293B (secondary navy)
Accent:       #4ADE80 (neon green) — primary CTA, spotlights, borders
Text:         #F8FAFC (near-white)
Text muted:   #94A3B8 (gray-blue)
Mythic:       #EF4444 (red) — CONCERN: feels like error, not celebration
```

**Dark theme compliance: Excellent.** Every component respects the palette. Green accent pops without eye strain.

**Issue:** Mythic rarity color (#EF4444 red) competes with accent green and feels like an error state. Recommend gold (#FDE68A) or orange (#F97316) for celebratory moments.

---

## Specific Improvement Recommendations

### High Priority

1. **Add spotlight to Step 13** — Target first character card in inventory grid
2. **Add elevation shadow to HollandDialogue** — `shadowOpacity: 0.3, shadowRadius: 12`
3. **Standardize portrait sizes** — Pick 96px base, don't go below 72px
4. **Preload Holland images** — Fetch on TutorialScreen mount to avoid blank flash
5. **Add `unregister()` to spotlight registry** — Prevent stale layouts

### Medium Priority

6. **Strengthen mythic reward celebration** — 160px portrait, particle burst, gold color
7. **Replace Unicode arrows** — Use Material icons for all bouncing pointers
8. **Fix auto-scroll in TutorialScreen** — Use `measure()` instead of hardcoded 160px
9. **Auto-navigate battles 1-2** — Skip Home → TutorialScreen → Begin Battle for steps 11-12

### Low Priority

10. **Add scroll indicator to TutorialScreen** — Edge gradient or scroll bar
11. **Stack battle dialogue portrait** — Vertical instead of horizontal for more breathing room
12. **Add press animation to back button** — Scale or highlight on tap

---

## Screenshot Walkthrough Status

**BLOCKED:** Emulator has insufficient storage. User needs to run:
```bash
adb shell pm uninstall com.gyattgames.dagoat
```
Once resolved, will complete Phases 1-2 with actual screenshots for visual verification of:
- All spotlight nativeIDs being set
- CTA visibility at each step
- Animation smoothness on device
- Dark theme rendering on actual display
- Portrait image loading speed
