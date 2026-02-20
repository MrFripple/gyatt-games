# Bug: BattleHUD battleMode typed as string instead of BattleMode union

## Severity — **Low** + weakened type safety allows invalid mode values to pass TypeScript checks

## Symptom — what the user/test sees
No runtime error, but TypeScript cannot catch invalid `battleMode` values at compile time. Comparisons against mode strings (e.g., `=== 'manual'`) are not type-narrowed, and typos in mode strings would not be caught.

## Root Cause — file paths, line numbers, code snippets
`apps/mobile/src/components/campaign/BattleHUD.tsx:248` — `battleMode` is typed as `string` instead of the `BattleMode` union type (`'full_auto' | 'semi_auto' | 'manual'`) that is defined in the battle store.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Import the `BattleMode` type from `apps/mobile/src/stores/battle.ts` and use it instead of `string` in the BattleHUD props interface. Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/components/campaign/BattleHUD.tsx:248`
- `apps/mobile/src/stores/battle.ts`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile battle component type safety (`apps/mobile/src/components/campaign/BattleHUD.tsx`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Campaign + Battle Agent (Agent 4: Battle System). Import `BattleMode` type from battle.ts and use in BattleHUD props.
- **Blocked on:** Agent 4 or mobile developer attention; Small fix
