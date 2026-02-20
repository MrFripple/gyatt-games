# Bug: Accessibility labels and roles missing throughout the app
## Severity — **Low**
Most interactive elements lack `accessibilityLabel`, `accessibilityRole`, and `accessibilityHint` props.
## Symptom
Screen readers cannot meaningfully describe UI elements. Users relying on assistive technology will have a very poor experience.
## Root Cause
Systematic absence across the codebase. Key examples:

1. **PullButton** (`components/gacha/PullButton.tsx`) — no accessibility label describing the action and cost
2. **CurrencyDisplay** (`components/ui/CurrencyDisplay.tsx`) — emoji icons with no text alternative for screen readers
3. **BannerCard** — no accessible description of banner name, type, or time remaining
4. **CharacterCard** — no accessible label for character name, rarity, or level
5. **Tab bar icons** (`navigation/MainTabs.tsx` line 25-36) — emoji-based TabIcon has no `accessibilityLabel`
6. **All Pressable elements** across screens — most lack `accessibilityRole="button"` and descriptive labels
7. **PityBar** — visual-only progress bar with no `accessibilityLabel` describing current progress

The only positive: TextInputs in auth screens have `textContentType` set correctly.
## Category — **frontend**
## Fix
Add `accessibilityLabel`, `accessibilityRole`, and `accessibilityHint` to all interactive components. For CurrencyDisplay, add `accessibilityLabel={`${config.label}: ${formatAmount(amount)}`}`. For PityBar, add `accessibilityLabel={`Pity progress: ${currentPity} of ${hardPity} pulls`}`.
Size estimate: Large
## Relevant Files
- All files in `apps/mobile/src/components/` and `apps/mobile/src/screens/` — systematic issue
- `/Users/work2021/gyatt-games/apps/mobile/src/navigation/MainTabs.tsx`:25-36 — tab icons
- `/Users/work2021/gyatt-games/apps/mobile/src/components/gacha/PullButton.tsx` — high-value interaction without labels
## Discovered By
Mobile Code Review Agent — 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Systematic mobile a11y issue across multiple components and screens (`apps/mobile/src/`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to appropriate Mobile Agents per area (Agent 1 for nav, Agent 3 for gacha components, etc.). Systematic addition of `accessibilityLabel`, `accessibilityRole`, `accessibilityHint` props — Large effort.
- **Blocked on:** All mobile agents; coordinate a11y pass across all feature areas
