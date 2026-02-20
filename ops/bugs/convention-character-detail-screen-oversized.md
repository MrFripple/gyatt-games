# Bug: CharacterDetailScreen.tsx is 1058 lines — needs decomposition

## Severity — **Medium** — Maintainability, performance (unmemoized inline components)

## Symptom
Single screen file at 1058 lines with 5 inline sub-components (none memoized), 4 `useEffect` hooks with reanimated animations, 3 eslint-disable suppressions, and 100+ StyleSheet properties.

## Root Cause
Screen was built in one pass without extracting sub-components.

- `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` (1058 lines)

## Category — frontend

## Fix
1. Extract 5 sub-components to `components/inventory/` (some skeleton files already exist)
2. Wrap extracted components in `React.memo`
3. Extract reanimated animations to a custom hook (e.g., `useCharacterAnimations`)
4. Target under 200 lines for the main screen file

**Size: Medium-Large** (1 large file -> 6-7 smaller files)

## Relevant Files
- `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx`
- `apps/mobile/src/components/inventory/` (target directory)

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
