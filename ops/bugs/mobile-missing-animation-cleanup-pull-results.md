# Bug: PullResultsScreen missing cancelAnimation cleanup for 3 header shared values

## Severity — **Medium** — animations continue running against dead component on fast navigation

## Symptom
If the user navigates away from PullResultsScreen quickly (presses "Done" or "Resurrect Again" while header is still animating), three Reanimated shared value animations (`headerOpacity`, `headerScale`, `subtextOpacity`) continue running against an unmounted component.

## Root Cause
`zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:88-103`

The useEffect that starts header animations has no cleanup return function:

```ts
useEffect(() => {
  headerOpacity.value = withTiming(1, { duration: 400 })
  headerScale.value = withSpring(1, { damping: 8, stiffness: 120 })
  subtextOpacity.value = withDelay(
    500,
    withTiming(1, { duration: 400, easing: Easing.out(Easing.cubic) }),
  )
}, [])
// MISSING: return () => { cancelAnimation(headerOpacity); cancelAnimation(headerScale); cancelAnimation(subtextOpacity) }
```

`cancelAnimation` is not even imported in this file. Every other animated component in the codebase properly cancels animations on cleanup — this is the single outlier.

## Category — frontend

## Fix
1. Add `cancelAnimation` to the `react-native-reanimated` import
2. Add cleanup return to the useEffect:
```ts
return () => {
  cancelAnimation(headerOpacity)
  cancelAnimation(headerScale)
  cancelAnimation(subtextOpacity)
}
```
**Size: Small** (1 file, ~4 lines)

## Relevant Files
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:88-103`

## Discovered By — clean-code-sweeper agent — 2026-02-15
