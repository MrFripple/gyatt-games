# Bug: User stats collection completion mixes all themes

## Severity — **Low**
Collection completion percentage is misleadingly low when multiple themes exist because the denominator counts characters across all themes.

## Symptom
A user who has collected all characters in Theme 1 might see 50% completion because Theme 2 has an equal number of characters they haven't collected.

## Root Cause
`worker/src/routes/user.ts:183-186` — counts ALL characters across all themes in the completion denominator:
```typescript
// Total characters counts all themes
const totalCharacters = await queryOne(db, 'SELECT COUNT(*) as count FROM characters')
// User's collected characters may be from one theme only
```

## Category — backend

## Fix
Add theme_id filtering to the total character count query.
- **Size:** Small (1 file)
- **Suggested approach:** Accept an optional `theme_id` query parameter and filter both the user's collection count and total characters count by theme. Or return per-theme completion stats.

## Relevant Files
- `worker/src/routes/user.ts:183-186` — unscoped character count

## Discovered By
QA Agent — 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Requires API contract change (adding optional `theme_id` query param or changing response shape to per-theme stats). This is a Small code fix but the scope change affects the API boundary
- **Recommendation:** Planner Agent should decide on the API shape: either add optional `theme_id` parameter to scope completion to a single theme, or return per-theme completion stats in the response. Then Implementer can update the endpoint and query accordingly
- **Blocked on:** Decision on API shape and whether single-theme or per-theme stats are more useful for the mobile app UX
