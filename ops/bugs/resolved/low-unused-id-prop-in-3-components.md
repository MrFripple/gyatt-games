# Bug: Unused `id` prop in ChapterCard, PackCard, StageNode components

## Severity — **Low** + unnecessary prop definition clutters component interfaces

## Symptom — what the user/test sees
Three components define an `id` prop in their TypeScript interface but never destructure or use it. Parent components may pass `id` expecting it to be applied (e.g., as a `testID` for testing), but it is silently ignored.

## Root Cause — file paths, line numbers, code snippets
- `apps/mobile/src/components/campaign/ChapterCard.tsx:29` — `id` defined in props interface but never used.
- `apps/mobile/src/components/shop/PackCard.tsx:27` — `id` defined in props interface but never used.
- `apps/mobile/src/components/campaign/StageNode.tsx:37` — `id` defined in props interface but never used.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Either remove `id` from the props interfaces if it serves no purpose, or destructure and apply it as `testID` on the root element for testing accessibility. Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/components/campaign/ChapterCard.tsx:29`
- `apps/mobile/src/components/shop/PackCard.tsx:27`
- `apps/mobile/src/components/campaign/StageNode.tsx:37`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile campaign/shop components (`apps/mobile/src/components/`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to Mobile Campaign + Battle Agent (Agent 4) for campaign components or Mobile Shop Agent (Agent 6) for shop components. Remove unused `id` prop or apply as `testID` for testing.
- **Blocked on:** Agent 4 or Agent 6 per component ownership; Small fix
