# Bug: No email format validation on auth screens

## Severity — **Low** + users can submit obviously invalid emails, wasting a network round-trip before getting an error

## Symptom — what the user/test sees
A user can type a non-email string (e.g., "hello", "abc123") into the email field on Login or Register screens and submit the form. The client sends the invalid email to the backend, which rejects it. The user sees a delayed server error instead of an immediate client-side validation message.

## Root Cause — file paths, line numbers, code snippets
- `apps/mobile/src/screens/auth/LoginScreen.tsx:42` — only checks `email.length > 0`.
- `apps/mobile/src/screens/auth/RegisterScreen.tsx:48` — only checks `email.length > 0`.
- No regex or format validation is applied before submission.

## Category — frontend

## Fix — recommended changes + size estimate (Small/Medium/Large)
Add a basic email format regex check: `/^[^\s@]+@[^\s@]+\.[^\s@]+$/`. Display an inline validation error before allowing form submission. Size: **Small**

## Relevant Files — paths:lines + related tickets
- `apps/mobile/src/screens/auth/LoginScreen.tsx:42`
- `apps/mobile/src/screens/auth/RegisterScreen.tsx:48`

## Discovered By — code-review-agent + 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile auth screen validation (`apps/mobile/src/screens/auth/`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Scaffold Agent (Agent 1: Navigation/Auth). Add basic email format regex validation before form submission.
- **Blocked on:** Agent 1 or mobile developer attention; Small fix
