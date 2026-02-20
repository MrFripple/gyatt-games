# Fix Plan: Systematic Accessibility Pass Across Mobile App

## Status: completed

## Source Bug Ticket(s)
- `ops/bugs/low-accessibility-missing-labels-throughout.md`

## Severity: Low (no functional impact, but blocks App Store accessibility compliance)

## Size: Large (19 steps across ~20 files, 5 agent ownership groups)

## Root Cause Analysis

The React Native mobile app was built by 8 specialized agents in parallel. Each agent focused on visual/functional correctness but most omitted accessibility props (`accessibilityLabel`, `accessibilityRole`, `accessibilityHint`, `accessibilityState`, `accessibilityValue`) from interactive elements. This makes the app unusable for VoiceOver/TalkBack screen reader users.

**Of the 7 issues listed in the original bug ticket (filed 2026-02-13), 4 have already been fixed:**
1. **PullButton** -- already has full a11y at `components/gacha/PullButton.tsx` lines 187-190
2. **BannerCard** -- already has full a11y at `components/gacha/BannerCard.tsx` lines 180-182
3. **CharacterCard** -- main card has a11y at `components/inventory/CharacterCard.tsx` lines 270-272, but voice button still missing
4. **MainTabs TabIcon** -- already has `accessibilityLabel={label}` at `navigation/MainTabs.tsx` line 56

**Files with existing full accessibility (no changes needed):**
- `screens/auth/LoginScreen.tsx`
- `screens/auth/RegisterScreen.tsx`
- `components/campaign/StageNode.tsx`
- `components/campaign/ChapterCard.tsx`
- `components/inventory/FilterBar.tsx`
- `screens/campaign/TeamFormationScreen.tsx`
- `screens/campaign/BattleScreen.tsx`
- `components/shop/PackCard.tsx`
- `components/gacha/RateTable.tsx`

**Remaining gaps span ~20 files across all 5 feature agent areas.**

## Blast Radius

All changes are **additive JSX props only** -- no logic, state, or API changes. Every change adds one or more accessibility attributes to existing elements. Zero risk of breaking existing functionality.

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `components/ui/Button.tsx` | All flows using Button | Add role + state | Low |
| `components/ui/CurrencyDisplay.tsx` | banner-list, shop-list, pull-execute | Add label + role | Low |
| `components/gacha/PityBar.tsx` | pity-update | Add progressbar role + value | Low |
| `screens/home/HomeScreen.tsx` | home-screen | Add label + role to QuickLink, DailyRitual | Low |
| `screens/gacha/BannerCarouselScreen.tsx` | banner-list, pull-execute | Add label to retry + nav links | Low |
| `screens/gacha/PullAnimationScreen.tsx` | pull-execute | Add label to skip tap target | Low |
| `screens/campaign/StageGridScreen.tsx` | campaign-stage-detail | Add role to back button | Low |
| `screens/campaign/StageDetailScreen.tsx` | campaign-stage-detail | Add role to back + battle buttons | Low |
| `screens/inventory/CharacterGridScreen.tsx` | inventory-browse | Add label to search + clear + CTA | Low |
| `screens/inventory/CharacterDetailScreen.tsx` | inventory-detail | Add label to back, fav, tabs, level up | Low |
| `screens/shop/ShopScreen.tsx` | shop-list | Add role to tabs + restore | Low |
| `components/campaign/AutoBattleToggle.tsx` | battle-execute | Add role + state to toggles | Low |
| `components/campaign/BattleHUD.tsx` | battle-execute | Add label to skills + HP bars | Low |
| `components/campaign/TeamSlot.tsx` | battle-team-formation | Add label to slots + remove | Low |
| `components/campaign/ElementBadge.tsx` | inventory-detail, battle-team-formation | Add label for element name | Low |
| `components/shop/PurchaseButton.tsx` | shop-purchase | Add role + state | Low |
| `components/shop/DailyDeal.tsx` | shop-list | Add role + label | Low |
| `components/shop/IdleRewardsPanel.tsx` | idle-rewards | Add role to buttons, hide decorative emoji | Low |
| `components/gacha/PullRevealCard.tsx` | pull-execute | Add label announcing pulled character | Low |
| `components/inventory/CharacterCard.tsx` | inventory-browse | Add label to voice button | Low |

## Solution Design

**Approach: Additive-only props pass.** Every step adds accessibility attributes to existing JSX elements. No elements are restructured, no state is changed, no new components are created. This is the safest possible approach -- each file can be modified independently with zero cross-file dependencies.

**Execution model:** Steps are grouped by agent ownership. All 5 groups can execute in parallel since there are zero inter-step dependencies.

### Alternatives Considered
- **Alternative A: Create a shared `AccessiblePressable` wrapper** -- rejected because it would require modifying imports across 20+ files, increasing blast radius for no functional benefit.
- **Alternative B: Use `react-native-a11y` library** -- rejected because it adds a dependency for functionality React Native already provides natively.
- **Alternative C: Fix only Critical/High severity gaps** -- rejected because the effort is the same (must audit every file anyway) and partial fixes leave compliance gaps.

## Implementation Steps (19 Steps, 5 Parallel Groups)

### Group A: Scaffold / Shared UI -- Steps 1-4

**Step 1: `components/ui/Button.tsx`** -- Add `accessibilityRole="button"` and `accessibilityState={{ disabled: !!disabled }}` to the root `AnimatedPressable`. Blanket coverage for all Button consumers app-wide.

**Step 2: `components/ui/CurrencyDisplay.tsx`** -- Add `accessibilityLabel` with currency type + formatted amount and `accessibilityRole="text"` to root `LinearGradient`.

**Step 3: `screens/home/HomeScreen.tsx`** -- Add role/label to QuickLink's AnimatedPressable, descriptive label to DailyRitualCard, `accessible={false}` on decorative emoji.

**Step 4: `screens/gacha/PullAnimationScreen.tsx`** -- Add `accessibilityRole="button"` and `accessibilityLabel="Pull animation playing. Tap to skip."` to the full-screen skip Pressable.

### Group B: Gacha -- Steps 5-8

**Step 5: `components/gacha/PityBar.tsx`** -- Add `accessibilityRole="progressbar"`, descriptive label with pity state, and `accessibilityValue={{ min: 0, max: hardPity, now: currentPity }}` to container View.

**Step 6: `screens/gacha/BannerCarouselScreen.tsx`** -- Add role/label to Retry button, History link (with disabled state), and Rates link (with disabled state).

**Step 7: `components/gacha/PullRevealCard.tsx`** -- Add label announcing pulled character name, rarity, and element to root View.

**Step 8: `components/inventory/CharacterCard.tsx`** -- Add `accessibilityRole="button"` and label with character name to the voice playback Pressable only.

### Group C: Campaign -- Steps 9-14

**Step 9: `screens/campaign/StageGridScreen.tsx`** -- Add role/label to back button.

**Step 10: `screens/campaign/StageDetailScreen.tsx`** -- Add role/label to back button and Battle button.

**Step 11: `components/campaign/AutoBattleToggle.tsx`** -- Add role/label/state to speed toggles, pause button (with dynamic label based on state), auto/manual toggle, and `accessible={false}` on decorative emoji.

**Step 12: `components/campaign/BattleHUD.tsx`** -- Add role/label/state to SkillButton (with cooldown info) and `accessibilityRole="progressbar"` with value to HpBar.

**Step 13: `components/campaign/TeamSlot.tsx`** -- Add labels to empty slots (with slot number + tap hint), filled slots (with character info), and remove buttons (with character name).

**Step 14: `components/campaign/ElementBadge.tsx`** -- Add `accessibilityLabel` with element name to wrapper View, `accessible={false}` on decorative emoji.

### Group D: Inventory -- Steps 15-16

**Step 15: `screens/inventory/CharacterGridScreen.tsx`** -- Add label/hint to search TextInput, role/label to clear button, role/label to empty state CTA.

**Step 16: `screens/inventory/CharacterDetailScreen.tsx`** -- Add role/label to back button, favorite toggle button (with dynamic state label), tab buttons (`accessibilityRole="tab"` with selected state), and Level Up button (with disabled state + hint).

### Group E: Shop -- Steps 17-19

**Step 17: `screens/shop/ShopScreen.tsx`** -- Add `accessibilityRole="tab"` with selected state to tab Pressables, role/label to Restore Purchases button.

**Step 18: `components/shop/PurchaseButton.tsx`** -- Add role and phase-dependent label (idle/confirming/processing/success/error) with disabled state.

**Step 19: `components/shop/DailyDeal.tsx` + `IdleRewardsPanel.tsx`** -- Add role and consolidated summary label to DailyDeal. Add role/label to Collect and Dismiss buttons in IdleRewardsPanel. Hide decorative emoji with `accessible={false}`.

## Verification Checklist
- [ ] `pnpm typecheck` passes
- [ ] `pnpm test` passes
- [ ] VoiceOver announces every Pressable/Button as "button"
- [ ] VoiceOver announces PityBar as a progress bar with numeric value
- [ ] VoiceOver announces CurrencyDisplay with currency type and amount
- [ ] Tab elements announce as "tab" with selected/unselected state
- [ ] Disabled elements announce their disabled state
- [ ] Decorative emoji are hidden from screen readers
- [ ] PullRevealCard announces the character name, rarity, and element
- [ ] No VoiceOver focus traps

## Rollback Plan
Every change is an additive JSX prop. `git revert <commit>` cleanly reverts all. No state migrations, no API changes, no DB changes.

## Follow-up Items
- File a follow-up ticket for `accessibilityLiveRegion` on dynamic content (currency changes, HP during battle)
- Audit `react-native-reanimated` animated components for `importantForAccessibility="no"`
- Add automated accessibility testing via `@testing-library/react-native` `getByRole`/`getByLabelText` queries
