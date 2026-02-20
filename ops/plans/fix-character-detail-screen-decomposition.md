# Fix Plan: CharacterDetailScreen.tsx Decomposition (1058 lines -> 7 files)

## Status: completed

## Source Bug Ticket(s)
- `ops/bugs/convention-character-detail-screen-oversized.md`

## Severity: Medium

## Root Cause Analysis

`/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` (1122 lines including StyleSheet) was built in a single pass by Agent 5 (Inventory). It contains:

1. **5 inline sub-components** that are never memoized:
   - `FloatingMote` (lines 112-214) -- animated particle with 3 `useSharedValue` + 1 `useEffect`
   - `HeroParticles` (lines 216-224) -- renders N `FloatingMote` instances
   - `SectionHeader` (lines 243-252) -- simple presentational divider
   - Inline Lore tab content (lines 678-706) -- backstory, personality, description
   - Inline Bio section (lines 609-633) -- teaser backstory + traits + quote

2. **4 `useEffect` hooks** driving reanimated animations in the main component body:
   - Ken Burns drift (lines 354-381) -- `driftX`, `driftY` shared values
   - Rarity glow pulse (lines 395-410) -- `glowPulse` shared value
   - Name glow (lines 420-435) -- `nameGlow` shared value
   - Portal sound on mount (lines 268-271) -- simple effect, fine to keep

3. **3 `eslint-disable-next-line react-hooks/exhaustive-deps`** suppressions (lines 182, 380, 409, 434) -- all relate to intentionally stable reanimated shared values. Correct suppressions, but scattered across the file.

4. **100+ StyleSheet properties** (lines 732-1121) -- 390 lines of styles, roughly 40% of the file.

5. **Dead code**: `VOICE_LINE_KEYS` (line 63-68), `getVoiceUrl` (lines 70-73), `useAuthStore` import (line 60), `useRef` import (line 17) -- all defined/imported but never used. Five voice line styles (`voiceLinesContainer`, `voiceLineCard`, `voiceLineHeader`, `voiceLineLabel`, `voiceLineText`, lines 1047-1077) are also never referenced in JSX.

**Performance impact**: Every `FloatingMote` (6 instances) re-renders whenever the parent re-renders because it is not wrapped in `React.memo`. Since the parent has state (`activeTab`, `bgError`) and a mutation (`toggleFavorite`), tab switches cause all particles to unmount/remount, restarting animations.

**Two components already extracted**: `CharacterStatsDisplay` (`/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/CharacterStats.tsx`) and `SkillList` (`/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/SkillList.tsx`) are already separate files. The remaining inline content needs the same treatment.

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | inventory-detail, inventory-favorite | Refactor -- extract components + hook, slim to ~200 lines | Medium |
| `apps/mobile/src/components/inventory/HeroParticles.tsx` | inventory-detail | **New file** -- extracted particle system | Low |
| `apps/mobile/src/components/inventory/LoreTab.tsx` | inventory-detail | **New file** -- lore tab content | Low |
| `apps/mobile/src/components/inventory/BioSection.tsx` | inventory-detail | **New file** -- bio teaser + traits + quote | Low |
| `apps/mobile/src/components/inventory/SectionHeader.tsx` | inventory-detail | **New file** -- reusable section divider | Low |
| `apps/mobile/src/components/inventory/useCharacterAnimations.ts` | inventory-detail | **New file** -- custom hook for 3 animation effects | Low |
| `apps/mobile/src/components/inventory/index.ts` | inventory-list, inventory-detail | Modify -- add new exports | Low |
| `apps/mobile/src/navigation/MainTabs.tsx` | nav-main-tabs | **No change** -- imports `CharacterDetailScreen` which stays in place | None |

**Consumer analysis**: Only `/Users/work2021/gyatt-games/zombie/apps/mobile/src/navigation/MainTabs.tsx` (line 41 and line 219) imports `CharacterDetailScreen`. The screen's export name and file location do not change, so zero consumer updates are needed.

## Solution Design

**Approach**: Extract 5 new files + 1 custom hook from the monolith, keeping the screen file as the orchestrator/layout component. Each extracted piece gets its own `StyleSheet`, `React.memo` wrapper (where appropriate), and `@flow` annotation. The screen file drops from ~1122 lines to ~200 lines.

**Why this approach**:
- Matches the existing extraction pattern (`CharacterStats.tsx`, `SkillList.tsx`) -- consistent codebase
- Each file maps to a clear visual/logical section of the screen
- Custom hook pattern (`useCharacterAnimations`) consolidates all 3 animation effects + the eslint suppressions into one auditable location
- `React.memo` on `HeroParticles`, `SectionHeader`, `BioSection`, `LoreTab` prevents unnecessary re-renders on tab switch / favorite toggle
- No functional behavior changes -- pure refactor

### Alternatives Considered
- **Alternative A: Extract styles only to a separate `styles.ts` file** -- Rejected. Styles alone are 390 lines, which helps, but the inline components and animation hooks are the bigger readability/performance problem. A styles-only extraction leaves the component still at ~730 lines.
- **Alternative B: Extract everything into a single `CharacterDetailParts.tsx` barrel** -- Rejected. Defeats the purpose of decomposition.
- **Alternative C: Use a context provider for shared data (character, config, etc.)** -- Rejected as over-engineering. Props drilling is shallow (1 level) and explicit.

## Implementation Steps

### Step 1: Create `useCharacterAnimations.ts` custom hook

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/useCharacterAnimations.ts`

**What it does:** Consolidates all 3 decorative animation effects (Ken Burns drift, rarity glow pulse, name glow) into a single hook. Accepts `focused` (boolean) and `hasGlow` (boolean). Returns `{ driftStyle, glowLineStyle, nameGlowStyle }`.

**Extract from `CharacterDetailScreen.tsx`:**
- Lines 351-389: Ken Burns drift (`driftX`, `driftY`, `useEffect`, `driftStyle`)
- Lines 392-414: Rarity glow pulse (`glowPulse`, `useEffect`, `glowLineStyle`)
- Lines 416-439: Name glow (`nameGlow`, `useEffect`, `nameGlowStyle`)

All 3 `eslint-disable` suppressions move here with a single co-located comment explaining why shared values are excluded from deps.

**Return type:** Three `useAnimatedStyle` return values that the screen applies directly to its Animated.View elements.

### Step 2: Create `HeroParticles.tsx` (extracted + memoized)

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/HeroParticles.tsx`

**Extract from `CharacterDetailScreen.tsx`:** Lines 97-224 (`PARTICLE_COUNT`, `seed`, `MoteProps`, `FloatingMote`, `HeroParticles`).

**Key changes:**
- Wrap the outer `HeroParticles` in `React.memo` -- its only props are `color` (string) and `paused` (boolean), both of which are stable across most parent re-renders
- Move `SCREEN_WIDTH`, `HERO_HEIGHT` constants into this file (they are only used here and in the screen's hero container style)
- Keep `FloatingMote` as a private (non-exported) function inside the same file

**Performance win:** This is the biggest improvement. Currently 6 `FloatingMote` components with active reanimated animations remount on every parent re-render (tab switch, bg error state change). `React.memo` prevents this.

### Step 3: Create `SectionHeader.tsx` (extracted + memoized)

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/SectionHeader.tsx`

**Extract from `CharacterDetailScreen.tsx`:** Lines 241-252 (`SectionHeader` function) and lines 984-1004 (`sectionHeader`, `sectionLine`, `sectionTitle`, `sectionLineFlex` styles).

**Key changes:** Wrap in `React.memo`. Props are `title` (string) and `accentColor` (optional string) -- both stable. Include its own `StyleSheet.create` with the 4 section styles.

### Step 4: Create `BioSection.tsx` (extracted + memoized)

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/BioSection.tsx`

**Extract from `CharacterDetailScreen.tsx`:** Lines 608-633 (JSX) and styles `bioSection`, `bioText`, `personalityRow`, `traitChip`, `traitText`, `quoteContainer`, `quoteMark`, `quoteText` (lines 897-934).

**Props interface:** `{ backstory: string, personality: string[], summonQuote: string | undefined, accentColor: string }`

**Note:** Keeps the `FadeInDown` entering animation from line 609.

### Step 5: Create `LoreTab.tsx` (extracted + memoized)

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/LoreTab.tsx`

**Extract from `CharacterDetailScreen.tsx`:** Lines 678-706 (Lore tab JSX) and styles `loreContainer`, `loreSection`, `backstoryText`, `descriptionText`, `traitRow`, `traitChip`, `traitText` (lines 1006-1044).

**Props interface:** `{ backstory: string, personality: string[], description: string | null | undefined, accentColor: string }`

**Internal dependency:** Imports `SectionHeader` from `./SectionHeader` (Step 3).

**Note on trait chip style duplication with BioSection:** 12 lines of style duplication (`traitChip`, `traitText`). Acceptable -- co-located with consumers. Extract a shared `TraitChip` component only if a third consumer appears.

### Step 6: Update barrel export

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/inventory/index.ts`

**Change:** After line 19 (`export { SkillList }...`), add:
```ts
export { HeroParticles } from './HeroParticles'
export { SectionHeader } from './SectionHeader'
export { BioSection } from './BioSection'
export { LoreTab } from './LoreTab'
export { useCharacterAnimations } from './useCharacterAnimations'
```

### Step 7: Rewrite `CharacterDetailScreen.tsx` as slim orchestrator

**File:** `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx`

**What to remove:**
- Lines 63-73: `VOICE_LINE_KEYS` and `getVoiceUrl` (dead code)
- Line 17: `useRef` from React import (unused)
- Line 60: `useAuthStore` import (unused)
- Lines 97-224: Inline `FloatingMote` + `HeroParticles` (moved to Step 2)
- Lines 241-252: Inline `SectionHeader` (moved to Step 3)
- Lines 351-389: Ken Burns drift animation logic (moved to Step 1 hook)
- Lines 392-414: Rarity glow animation logic (moved to Step 1 hook)
- Lines 416-439: Name glow animation logic (moved to Step 1 hook)
- Lines 608-633: Bio section JSX (replaced by `<BioSection />`)
- Lines 678-706: Lore tab JSX (replaced by `<LoreTab />`)
- Styles that moved: `sectionHeader/Line/Title/LineFlex`, `loreContainer/Section`, `backstoryText`, `descriptionText`, `traitRow/Chip/Text`, `bioSection/Text`, `personalityRow`, `quoteContainer/Mark/Text`
- Dead styles: `voiceLinesContainer`, `voiceLineCard`, `voiceLineHeader`, `voiceLineLabel`, `voiceLineText`

**What to add:**
- Import `HeroParticles` from `../../components/inventory/HeroParticles`
- Import `BioSection` from `../../components/inventory/BioSection`
- Import `LoreTab` from `../../components/inventory/LoreTab`
- Import `useCharacterAnimations` from `../../components/inventory/useCharacterAnimations`
- Call: `const { driftStyle, glowLineStyle, nameGlowStyle } = useCharacterAnimations({ focused, hasGlow })`
- Replace bio JSX with: `<BioSection backstory={backstory} personality={personality} summonQuote={voiceLines.summon} accentColor={config.color} />`
- Replace lore JSX with: `<LoreTab backstory={backstory} personality={personality} description={character.description} accentColor={config.color} />`

**What stays in the screen file:**
- All hooks: `useInventoryItem`, `useToggleFavorite`, `useScreenFocus`, `useState` (activeTab, bgError)
- All `useMemo` derivations (parsedData, baseStats, element, etc.)
- All callbacks (handleFavoriteToggle, handleLevelUp, handleBack)
- Portal sound `useEffect` (3 lines)
- Background image logic (bgUri, showBg)
- Character video URL derivation
- Loading guard
- Full JSX layout for hero container (references animated styles, navigation, insets -- 15+ dependencies make extraction counterproductive)
- Power + Level stats row (22 lines of inline JSX)
- Tab bar (30 lines of inline JSX)
- Tab content switcher (references `activeTab` state)
- Bottom bar with Level Up button (18 lines)
- Screen-layout styles only (~100 lines of StyleSheet)

## Verification Checklist

- [ ] `pnpm typecheck` passes (run from `zombie/`)
- [ ] No TypeScript errors in the 6 new/modified files
- [ ] `CharacterDetailScreen` visual appearance is identical to before
- [ ] Tab switching (Stats / Skills / Lore) works
- [ ] Ken Burns drift animates on the hero image
- [ ] Floating particles animate upward with element color
- [ ] Rarity glow line pulses for epic+ characters
- [ ] Name glow pulses subtly
- [ ] All animations pause when navigating away, resume on return
- [ ] Favorite toggle works (heart fills/unfills, haptic feedback)
- [ ] Back button navigates back to grid
- [ ] Loading spinner shows while fetching
- [ ] Portal open sound plays on mount
- [ ] Background art loads (graceful fallback on error)
- [ ] Character video plays when available (falls back to static image)
- [ ] `MainTabs.tsx` import still resolves (no path change)

## Rollback Plan

Pure refactor with no behavioral changes. Revert:
1. Delete the 5 new files + revert `index.ts`
2. Restore `CharacterDetailScreen.tsx` to the 1122-line version
3. No other files need reverting

## Follow-up Items

- **Trait chip component**: If trait chips appear in a third screen, extract a shared `TraitChip` from the 12 duplicated lines.
- **Hero section extraction**: If the hero section grows (voice line playback button, constellation display), consider extracting `HeroSection.tsx` at that time.
- **Voice line integration**: `VOICE_LINE_KEYS` and `getVoiceUrl` were dead code removed in Step 7. The audio integration plan (`sound-and-voice-integration-plan.md`) should re-add them intentionally when voice playback is wired up.

## Estimated Line Counts After Decomposition

| File | Lines (approx) |
|------|----------------|
| `CharacterDetailScreen.tsx` | ~200 (down from 1122) |
| `useCharacterAnimations.ts` | ~105 |
| `HeroParticles.tsx` | ~150 |
| `SectionHeader.tsx` | ~45 |
| `BioSection.tsx` | ~90 |
| `LoreTab.tsx` | ~95 |
| `index.ts` (updated) | ~50 |
| **Total** | **~735** |
