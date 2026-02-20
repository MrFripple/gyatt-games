# Fix Plan: Mobile auth screen validation (email format + password length)

**Status: completed**

## Source Bug Ticket(s)
- `ops/bugs/low-no-email-format-validation.md`
- `ops/bugs/low-password-minimum-length-inconsistency.md`

## Severity: Low (both tickets)

## Root Cause Analysis

### Bug 1: No email format validation

**Files:**
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/LoginScreen.tsx` line 48
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/RegisterScreen.tsx` lines 49-50

Both screens only check `email.length > 0` for the email field. The backend validates email format via Zod (`z.string().email()` in `/Users/work2021/gyatt-games/worker/src/lib/validation.ts` lines 84 and 89), so invalid emails are always rejected -- but the user gets a delayed server error ("Invalid email address") instead of instant inline validation.

**LoginScreen.tsx line 48:**
```ts
const isValid = email.length > 0 && password.length >= 6
```

**RegisterScreen.tsx lines 49-50:**
```ts
const isValid =
    username.length >= 3 && email.length > 0 && password.length >= 6
```

### Bug 2: Password minimum length mismatch (6 vs 8)

**Files:**
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/LoginScreen.tsx` line 48 -- checks `password.length >= 6`
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/RegisterScreen.tsx` line 50 -- checks `password.length >= 6`
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/RegisterScreen.tsx` line 102 -- placeholder says "At least 6 characters"
- Backend `RegisterSchema` (`/Users/work2021/gyatt-games/worker/src/lib/validation.ts` line 85): `z.string().min(8, 'Password must be at least 8 characters')`
- Backend `LoginSchema` (line 90): `z.string().min(1, 'Password is required')` -- login only checks non-empty

**The mismatch:** Registration requires 8 characters on the backend but the mobile UI allows submission at 6. Users entering 6-7 character passwords pass client validation but get rejected by the server with "Password must be at least 8 characters". This is confusing UX.

**For login:** The backend only requires `min(1)` for login (since the password is verified against the hash, not length-checked). However, the mobile login screen checks `password.length >= 6`, which is actually more strict than needed. This doesn't cause rejections (passwords are always at least 8 since registration enforces it), but it's misleading. A user who somehow has an older account with a shorter password couldn't log in from mobile even though the server would accept it. Changing to `min(1)` or keeping `min(6)` are both defensible -- but for consistency with registration, we should use `min(8)` on both screens.

**Decision:** Align both screens to `password.length >= 8` for registration validation, and keep `password.length >= 1` (non-empty) for login validation. The login screen should not enforce a minimum beyond non-empty, since the server doesn't enforce it at login time. But since all passwords are at least 8 (due to registration enforcement), a `>= 1` check on login is functionally equivalent.

**Actually, simpler:** Use `password.length >= 8` on RegisterScreen (matches backend) and `password.length >= 1` on LoginScreen (matches backend). Update the placeholder text on RegisterScreen from "At least 6 characters" to "At least 8 characters".

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/screens/auth/LoginScreen.tsx` | `auth-login` | Modify `isValid` check: add email regex, change password check to >= 1 | **Low** |
| `apps/mobile/src/screens/auth/RegisterScreen.tsx` | `auth-register` | Modify `isValid` check: add email regex, change password to >= 8, update placeholder | **Low** |

Both changes are isolated to their respective screens. No cross-file dependencies. No backend changes needed -- the backend already enforces the correct rules.

## Solution Design

The fix is straightforward: update the `isValid` computed boolean in both screens to match backend validation rules, and add a basic email regex. The regex `/^[^\s@]+@[^\s@]+\.[^\s@]+$/` is intentionally simple -- it catches obvious non-emails (no `@`, no domain) without being overly strict. The backend's Zod `z.string().email()` does the authoritative validation; the client regex is just a UX convenience.

### Alternatives Considered
- **Alternative: Shared validation utility.** Create a `utils/validation.ts` with `isValidEmail()` and `PASSWORD_MIN_LENGTH`. Rejected for now because there are only 2 consumers and the logic is trivial. If more auth screens are added, refactoring to a shared utility would make sense.
- **Alternative: Import Zod schemas from engine.** The engine package doesn't export Zod schemas (they are in the worker's `validation.ts`). Creating a shared schema package is a larger architectural change. The simple regex is sufficient for client-side pre-validation.
- **Alternative: Real-time field-level error messages.** Instead of just disabling the submit button, show inline "Invalid email" or "Password too short" messages. This would be a better UX enhancement but is out of scope for a bug fix. The current pattern (disabled button) is consistent across both screens.

## Implementation Steps

### Step 1: Fix LoginScreen.tsx -- add email validation, adjust password check

**File:** `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/LoginScreen.tsx`

**Before (line 48):**
```ts
  const isValid = email.length > 0 && password.length >= 6
```

**After:**
```ts
  const isValidEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
  const isValid = isValidEmail && password.length >= 1
```

**Why:**
- Email validation catches obvious non-emails before wasting a network round-trip.
- Password check changed from `>= 6` to `>= 1` to match backend LoginSchema which only requires non-empty (`z.string().min(1)`). Since all registered passwords are at least 8 characters, this is not a security weakening -- it just prevents the client from being incorrectly stricter than the server on the login path.
- The regex is applied on every render (via the computed `isValid`), which is fine for a simple regex test -- no performance concern.

**Test:** Enter "hello" in email field -- button should remain disabled. Enter "a@b.c" -- email check passes. Enter any non-empty password -- button should enable. Verify successful login with valid credentials.

### Step 2: Fix RegisterScreen.tsx -- add email validation, fix password minimum, update placeholder

**File:** `/Users/work2021/gyatt-games/apps/mobile/src/screens/auth/RegisterScreen.tsx`

**Change 1: Update isValid (lines 49-50):**

**Before:**
```ts
  const isValid =
    username.length >= 3 && email.length > 0 && password.length >= 6
```

**After:**
```ts
  const isValidEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
  const isValid =
    username.length >= 3 && isValidEmail && password.length >= 8
```

**Why:** Matches backend RegisterSchema exactly: username min 3, email format validated, password min 8.

**Change 2: Update placeholder text (line 102):**

**Before:**
```tsx
              placeholder="At least 6 characters"
```

**After:**
```tsx
              placeholder="At least 8 characters"
```

**Why:** The placeholder text should match the actual validation requirement.

**Test:** Enter a 3+ character username, valid email, and 7-character password -- button should remain disabled. Change password to 8 characters -- button should enable. Submit and verify successful registration with the backend.

## Verification Checklist
- [ ] LoginScreen: button disabled when email is "hello" (no @ sign)
- [ ] LoginScreen: button enabled when email is "user@example.com" and password is non-empty
- [ ] LoginScreen: successful login works as before
- [ ] RegisterScreen: button disabled when password is 7 characters
- [ ] RegisterScreen: button enabled when password is 8+ characters
- [ ] RegisterScreen: button disabled when email is "notanemail"
- [ ] RegisterScreen: placeholder reads "At least 8 characters"
- [ ] RegisterScreen: successful registration with 8+ char password works
- [ ] No TypeScript errors (run `npx tsc --noEmit` from `apps/mobile/`)

## Rollback Plan

Revert `isValid` in both files to their original values:
- LoginScreen: `email.length > 0 && password.length >= 6`
- RegisterScreen: `username.length >= 3 && email.length > 0 && password.length >= 6`
- RegisterScreen placeholder: "At least 6 characters"

All changes are in `apps/mobile/src/screens/auth/` only. Zero backend or cross-package impact.

## Follow-up Items
- **Enhancement:** Add inline field-level error messages (e.g., "Enter a valid email address", "Password must be at least 8 characters") instead of just disabling the submit button. This is a UX improvement, not a bug fix.
- **Enhancement:** Consider extracting a shared validation constants file (`PASSWORD_MIN_LENGTH = 8`, `EMAIL_REGEX = ...`) to prevent future drift between screens. Only worthwhile if more auth-related screens are added.
- **Note:** The web app login page (`apps/web/src/pages/Login.tsx`) may have similar validation gaps -- but that is a separate codebase (web vs mobile) and covered by the web frontend bugs plan.

## Agent Ownership Note
These files are owned by **Agent 1 (Mobile Scaffold)** per the mobile agent ownership table. The implementing agent should be Agent 1 or a mobile developer.
