# Bug: Duplicate SHA-256 hex-hashing functions across 3 files

## Severity — **Low** — Code duplication, not a runtime bug

## Symptom
Three files contain functionally identical SHA-256 hash-to-hex functions.

## Root Cause
No shared utility for SHA-256 hex encoding. Each consumer implemented their own.

- `worker/src/routes/auth.ts:38-42` — `hashRefreshToken(token)`
- `worker/src/routes/shop.ts:95-99` — `hashReceipt(receipt)`
- `worker/src/lib/password.ts:21-23` — `bufToHex(buf)` (same hex encoding, different wrapping)
- `auth.ts:32-35` — `generateRefreshToken` uses same hex-encoding inline

## Category — backend

## Fix
Extract a shared `sha256Hex(input: string): Promise<string>` and `bufToHex(buf: ArrayBuffer): string` into `worker/src/lib/crypto.ts`. Both `auth.ts` and `shop.ts` import the shared function.

**Size: Small** (3 files, mechanical refactor)

## Relevant Files
- `worker/src/routes/auth.ts:32-42`
- `worker/src/routes/shop.ts:95-99`
- `worker/src/lib/password.ts:21-23`

## Discovered By — clean-code-sweeper agent — 2026-02-14
