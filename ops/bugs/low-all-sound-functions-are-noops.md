# Bug: All 10 sound functions are empty no-ops

## Severity — **Low** + no audio feedback during gameplay despite sound function calls throughout the app

## Symptom — what the user/test sees
All sound effects in the app are silent. Pull animations, character reveals, battle actions, and UI interactions produce no audio. The functions are called from several screens but do nothing.

## Root Cause — file paths, line numbers, code snippets
`apps/mobile/src/utils/sounds.ts:1-59` — all 10 exported sound functions (`playPullStart`, `playReveal`, `playNewCharacter`, etc.) have empty bodies with TODO comments. They are stub implementations that were never completed.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Implement the sound functions using `expo-av` (or a similar audio library) when sound assets become available. In the interim, add comments at call sites noting sounds are not yet implemented to avoid confusion during debugging. Size: **Medium** (when implementing with actual audio assets and library integration)

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/utils/sounds.ts:1-59`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile sound utilities (`apps/mobile/src/utils/sounds.ts`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Scaffold Agent (Agent 1) or Mobile Test Agent (Agent 7). Implement sound functions using `expo-av` when audio assets become available. In interim, add comments at call sites noting sounds are not yet implemented.
- **Blocked on:** Audio assets and library integration; Medium effort when implementing
