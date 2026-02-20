# Bug: PullAnimationScreen has no BGM cleanup on unmount

## Severity — **Low** — temporary BGM continues playing if component unmounts unexpectedly

## Symptom
If `PullAnimationScreen` unmounts without navigating to `PullResultsScreen` (error boundary catch, navigation interruption), the temporary BGM track started by `playTemporaryBGM()` continues playing with no way to stop it. The `restoreBGM()` call that normally cleans this up lives in a different screen (`PullResultsScreen`).

## Root Cause
`zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx:45-47`

```ts
useEffect(() => {
  playTemporaryBGM(SEQUENCE_BGM.pull_sequence)
}, [])
// No cleanup
```

The cleanup responsibility is split across two screens: `PullAnimationScreen` starts the BGM, `PullResultsScreen` restores it. If anything breaks the navigation chain between them, the BGM state becomes inconsistent.

## Category — frontend

## Fix
Add a cleanup function to the useEffect:
```ts
useEffect(() => {
  playTemporaryBGM(SEQUENCE_BGM.pull_sequence)
  return () => {
    restoreBGM()
  }
}, [])
```
This is safe because `PullResultsScreen` also calls `restoreBGM()` — calling it twice is idempotent.

**Size: Small** (1 file, ~3 lines)

## Relevant Files
- `zombie/apps/mobile/src/screens/gacha/PullAnimationScreen.tsx:45-47`
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:131-133` (current restoreBGM call)

## Discovered By — clean-code-sweeper agent — 2026-02-15
