# Bug: ErrorBoundary exists but is never used

## Severity — **Low** + any unhandled JS error crashes the entire app with no recovery UX

## Symptom — what the user/test sees
When an unhandled JavaScript error occurs in any component, the entire app crashes with a white screen or React Native error overlay. There is no graceful fallback UI despite an `ErrorBoundary` component being implemented.

## Root Cause — file paths, line numbers, code snippets
`apps/mobile/src/components/ui/ErrorBoundary.tsx` — the component is fully implemented with error catching and fallback UI, but it is never imported or wrapped around any screen, navigator, or component tree in the app.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Wrap each tab screen or the root navigator with `<ErrorBoundary>` to catch render errors gracefully. Consider wrapping at multiple levels (root + individual screens) for granular error isolation. Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/components/ui/ErrorBoundary.tsx`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile error handling (`apps/mobile/src/components/ui/ErrorBoundary.tsx`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Scaffold Agent (Agent 1: Scaffold). Wrap root navigator and/or tab screens with ErrorBoundary for graceful error isolation.
- **Blocked on:** Agent 1 or mobile developer attention; Small fix
