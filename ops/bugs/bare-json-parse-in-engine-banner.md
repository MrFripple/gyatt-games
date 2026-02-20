# Code Quality: Bare JSON.parse in engine getBannerPool function

## Severity -- **Low**
Tech debt. The engine's `getBannerPool()` has a try/catch around a bare `JSON.parse()`, which is better than nothing but inconsistent with the project convention of using `safeParseJson()`. Since this function is in the engine package (no I/O), it cannot import the worker's `safeParseJson()`. The function should either implement its own safe fallback inline, or the engine should have its own `safeParseJson` utility.

## Issue
`packages/engine/src/banner.ts:58` uses `JSON.parse(banner.featured_character_ids)` inside a try/catch with an empty-array fallback. While functionally equivalent to `safeParseJson()`, the convention in SECURITY.md states: "Never use bare JSON.parse() on external data. Always use safeParseJson() or wrap in try-catch with a safe fallback."

The existing code does have a try/catch, so this is not a vulnerability -- just a consistency issue. The worker's `pull.ts` explicitly avoids calling `getBannerPool()` and uses its own SQL-level filtering + `safeParseJson()` instead (documented in a NOTE comment at line 210).

```ts
// packages/engine/src/banner.ts:56-62
if (banner.featured_character_ids) {
  try {
    featuredIds = JSON.parse(banner.featured_character_ids)
  } catch {
    featuredIds = []
  }
}
```

## Category -- code-quality

## Locations
- `zombie/packages/engine/src/banner.ts:58` -- bare JSON.parse with try/catch fallback

## Recommended Fix
- **Size:** Small
- **Approach:** No change needed for correctness (the try/catch is sufficient). If the team wants consistency, either: (a) add a `safeParseJson` utility to the engine package, or (b) leave as-is since it's already safe and the JSDoc documents why the worker doesn't use this function.

## Discovered By
Clean Code Sweeper Agent -- 2026-02-14
