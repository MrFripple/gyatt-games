# Security & Auth Bug Triage -- 2026-02-13

## Summary
5 security/auth-related bugs triaged. 3 are web frontend bugs (already partially covered by an existing plan), 2 are mobile frontend bugs. 0 require backend changes. All are frontend-only fixes.

## Tickets Analyzed

| # | Ticket | Severity | Platform | Fix Size | Status |
|---|--------|----------|----------|----------|--------|
| 1 | `medium-token-refresh-race-condition.md` | Medium | Web | Small | **Already covered** by `fix-web-frontend-bugs.md` Step 4 |
| 2 | `medium-refresh-token-in-localstorage.md` | Medium | Web | Medium | **Already covered** by `fix-web-frontend-bugs.md` Step 5 (interim mitigation) |
| 3 | `medium-no-idempotency-key-on-pulls.md` | Medium | Web | Small | **New plan created:** `fix-web-pull-idempotency-key.md` |
| 4 | `low-no-email-format-validation.md` | Low | Mobile | Small | **New plan created:** `fix-mobile-auth-validation.md` |
| 5 | `low-password-minimum-length-inconsistency.md` | Low | Mobile | Small | **New plan created:** `fix-mobile-auth-validation.md` (combined with #4) |

## Correlation Groups

### Group 1: Web API Client Security (Tickets #1, #2, #3)
- `medium-token-refresh-race-condition.md` -- concurrent 401s trigger multiple refresh calls, only first succeeds with token rotation
- `medium-refresh-token-in-localstorage.md` -- refresh token XSS-exfiltrable from localStorage
- `medium-no-idempotency-key-on-pulls.md` -- double-click/retry causes double currency deduction

**Shared context:** All three bugs are in `/Users/work2021/gyatt-games/zombie/apps/web/src/api.ts`, the web app's central API client. This file participates in 15+ flows. Tickets #1 and #2 are already fully covered by the comprehensive `fix-web-frontend-bugs.md` plan (Steps 4 and 5 respectively). Ticket #3 is a separate concern (idempotency, not auth) and has its own plan.

**Implementation order:** `fix-web-frontend-bugs.md` should be implemented first (it covers 9 bugs including #1 and #2). Then `fix-web-pull-idempotency-key.md` can be applied on top. They are compatible in either order, but the existing plan's Step 6 (type replacement) benefits the idempotency fix.

### Group 2: Mobile Auth Validation (Tickets #4, #5)
- `low-no-email-format-validation.md` -- no email format check on login/register screens
- `low-password-minimum-length-inconsistency.md` -- client says min 6, server requires min 8

**Shared root cause:** Both are in the same two files (`LoginScreen.tsx`, `RegisterScreen.tsx`) and affect the same `isValid` computed boolean. Combined into a single plan `fix-mobile-auth-validation.md`.

**No correlation with Group 1:** The web and mobile apps have completely independent API clients and auth flows. The mobile client (`apps/mobile/src/api/client.ts`) already handles JSON parse safety, and the mobile pull hook (`apps/mobile/src/api/usePull.ts`) already sends idempotency keys. The mobile bugs are purely validation display issues.

## Priority Order

| # | Plan | Severity | Effort | Dependencies | Recommendation |
|---|------|----------|--------|--------------|----------------|
| 1 | `fix-web-frontend-bugs.md` (existing) | Medium | ~2 hours | None | **Implement first** -- covers 9 bugs including #1 and #2 from this triage, plus JSON safety, error handling, type safety, and shared constants |
| 2 | `fix-web-pull-idempotency-key.md` (new) | Medium | ~15 min | None (compatible with #1 in any order) | Implement after #1 for cleanest code, but independent |
| 3 | `fix-mobile-auth-validation.md` (new) | Low | ~10 min | None | Independent of web changes; can be done by Agent 1 (Mobile Scaffold) |

## Key Architectural Findings

### The web API client is the primary weakness
`/Users/work2021/gyatt-games/zombie/apps/web/src/api.ts` is a single file imported by all 9 web source files. It lacks:
- JSON parse safety (crash on non-JSON responses)
- Token refresh deduplication (race condition)
- Secure token storage (localStorage instead of memory/httpOnly)
- Idempotency key generation (currency double-spend risk)
- Type safety (uses `any` everywhere)

All of these are already addressed across the two plans (`fix-web-frontend-bugs.md` + `fix-web-pull-idempotency-key.md`).

### The mobile client is architecturally stronger
The mobile API client (`client.ts`) already has:
- JSON parse safety (try-catch on `response.json()` at line 168)
- Typed responses (uses `ApiResponse<T>` from engine)
- Idempotency keys (generated in `usePull.ts` line 63)

The only mobile gaps are trivial validation UX issues (email regex, password length).

### Token storage: interim vs long-term
The existing plan's Step 5 implements an interim mitigation (in-memory refresh token). The full solution (httpOnly secure cookies) requires backend changes to the auth endpoints and is noted as a follow-up item. This is the correct prioritization -- the interim fix provides meaningful security improvement with zero backend coordination, while the full fix can be planned as a separate cross-stack initiative.

### No backend changes needed for any of these 5 tickets
All 5 bugs are frontend-only. The backend already:
- Supports idempotency keys (pull.ts)
- Rotates refresh tokens atomically (auth.ts)
- Validates email format via Zod (validation.ts)
- Enforces password min 8 on registration (validation.ts)

The fixes are about making the clients use these backend capabilities correctly.

## Escalation Analysis

All 5 tickets were escalated by the Bug Fixer Agent because they are in `apps/web/` or `apps/mobile/` -- outside the Bug Fixer's workspace boundaries (`worker/**`, `packages/engine/**`, `tools/**`). The escalations were correct -- these are not complex bugs, they are boundary violations. The fixes are Small-sized and straightforward.

This is a recurring pattern noted in agent memory: web and mobile bugs are consistently escalated not because of complexity but because of workspace boundaries.
