# Bug: Password minimum length inconsistency (6 vs 8)

## Severity — **Low** + users may set weak passwords that pass frontend validation but fail backend validation, or vice versa

## Symptom — what the user/test sees
On the mobile auth screens, a user can enter a 6-character password and pass client-side validation. However, the monolith `App.tsx` states "min 8 chars" and the backend likely enforces 8 characters. This creates a confusing UX where passwords are accepted locally but rejected by the server, or where different screens show different requirements.

## Root Cause — file paths, line numbers, code snippets
- `apps/mobile/src/screens/auth/LoginScreen.tsx:42` — validates minimum 6 characters.
- `apps/mobile/src/screens/auth/RegisterScreen.tsx:47-48` — validates minimum 6 characters.
- `apps/mobile/src/App.tsx:184` — states "min 8 chars" in UI text.
- Backend Zod validation likely enforces 8-character minimum.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Align all frontend password validation with the backend requirement (likely 8 characters). Update `LoginScreen.tsx` and `RegisterScreen.tsx` validation checks and error messages to match. Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/screens/auth/LoginScreen.tsx:42`
- `apps/mobile/src/screens/auth/RegisterScreen.tsx:47-48`
- `apps/mobile/src/App.tsx:184`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile auth screen validation (`apps/mobile/src/screens/auth/`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Scaffold Agent (Agent 1: Navigation/Auth). Align all frontend password validation (6 chars in mobile) with backend requirement (likely 8 chars).
- **Blocked on:** Agent 1 or mobile developer attention; Small fix
