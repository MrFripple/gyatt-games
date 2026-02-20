# Bug: Rescue Team Formation — Class Labels Overlapping in Slot Bar

**Severity:** Medium
**Area:** Mobile — Rescue Mission Team Selection
**Screen:** `RescueBattleScreen.tsx` (team formation section)

## Description

On the rescue mission team selection screen, the class role labels (Tank, DPS, Healer, Support) displayed on the team formation slots at the top of the screen are overlapping each other. Instead of being positioned within their respective character slot, the four labels bunch together in the center of the slot bar, making them unreadable and visually broken.

## Screenshot

See: `/var/folders/r7/zqbr5gfn1w787kyllk1f58p80000gn/T/TemporaryItems/NSIRD_screencaptureui_yNELnC/Screenshot 2026-02-19 at 8.55.37 PM.png`

## Steps to Reproduce

1. Have an active infection (infected character)
2. Go to Infection status screen
3. Start a rescue mission
4. On the team selection screen, select 4 characters
5. Observe the team formation slots at the top — class labels overlap

## Expected Behavior

Each class label (Tank, DPS, Healer, Support) should be centered within its own team slot, clearly labeling which role each selected character fills.

## Actual Behavior

The class labels are stacked/overlapping in the center of the formation bar. They appear to share the same absolute position rather than being offset per-slot.

## Likely Cause

The class label chips are likely using absolute positioning without accounting for each slot's individual offset, or a parent container is missing `position: relative` so all labels anchor to the same point. Could also be a `flexDirection` or layout issue in the slot container.

## Files to Investigate

- `apps/mobile/src/screens/infection/RescueBattleScreen.tsx` — team formation section
- `apps/mobile/src/components/campaign/TeamSlotPortrait.tsx` — individual slot component (if reused)
- Any shared `TeamFormation` component used for the top slot bar
