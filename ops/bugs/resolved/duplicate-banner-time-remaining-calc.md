# Bug: Duplicate time_remaining calculation in banner.ts

## Severity — **Low** — Code duplication within same file

## Symptom
The banner time-remaining calculation appears twice in the same file.

## Root Cause
Copy-paste between the list handler and detail handler.

- `worker/src/routes/banner.ts:67-69` (in GET `/` handler)
- `worker/src/routes/banner.ts:126-128` (in GET `/:id` handler)

Both are:
```ts
const timeRemaining = banner.ends_at
  ? Math.max(0, Math.floor((new Date(banner.ends_at).getTime() - Date.now()) / 1000))
  : null
```

## Category — backend

## Fix
Extract to a `bannerTimeRemaining(endsAt: string | null): number | null` helper in `banner.ts`.

**Size: Small** (1 file, extract function)

## Relevant Files
- `worker/src/routes/banner.ts:67-69`
- `worker/src/routes/banner.ts:126-128`

## Discovered By — clean-code-sweeper agent — 2026-02-14
