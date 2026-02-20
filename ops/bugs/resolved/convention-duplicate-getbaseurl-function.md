# Bug: Duplicate getBaseUrl() function in client.ts and auth store

## Severity — **Low** — Code duplication

## Symptom
Identical `getBaseUrl()` function and `DEFAULT_API_URL` constant in two files.

## Root Cause
Auth store needed the URL independently and duplicated rather than importing.

- `apps/mobile/src/api/client.ts:21-32`
- `apps/mobile/src/stores/auth.ts:17-28`

## Category — frontend

## Fix
Extract to `utils/api-url.ts`. Both files import from there. No circular dependency risk.

**Size: Small** (extract to shared utility)

## Relevant Files
- `apps/mobile/src/api/client.ts`
- `apps/mobile/src/stores/auth.ts`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
