# Bug: React Query refetchInterval Fires While App Is Backgrounded

## Severity — **Critical** — Battery drain and unnecessary network usage on mobile devices

## Symptom
Users on metered connections (cellular) see unexpected data usage. Battery drain is higher than expected when the app is in the background. Server logs may show polling requests from backgrounded clients.

## Root Cause

**Files:**
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useBanners.ts` (line 31)
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useInfection.ts` (line 49)

Both hooks use `refetchInterval: 60_000` to poll the server every 60 seconds. React Query's default behavior is to continue polling even when the app is backgrounded (the JS thread is still active on both iOS and Android for a period after backgrounding).

```typescript
// useBanners.ts
return useQuery({
  queryKey: bannerKeys.active(),
  queryFn: ...,
  refetchInterval: 60_000,  // Fires in background
})

// useInfection.ts
return useQuery({
  queryKey: infectionKeys.status(),
  queryFn: ...,
  refetchInterval: 60_000,  // Fires in background
})
```

React Query provides a built-in option `refetchIntervalInBackground` (defaults to `true`) specifically for this case.

## Category — frontend

## Fix

**Size: Small** (5 minutes)

Add `refetchIntervalInBackground: false` to both hooks:

```typescript
// useBanners.ts
refetchInterval: 60_000,
refetchIntervalInBackground: false,

// useInfection.ts
refetchInterval: 60_000,
refetchIntervalInBackground: false,
```

This is a one-line addition per hook. React Query will automatically pause polling when `document.hidden` is true (web) or when the AppState is not "active" (React Native, via the focusManager).

Note: Verify that React Query's `focusManager` is configured for React Native. If not, add to `App.tsx`:

```typescript
import { AppState } from 'react-native'
import { focusManager } from '@tanstack/react-query'

focusManager.setEventListener((handleFocus) => {
  const sub = AppState.addEventListener('change', (state) => {
    handleFocus(state === 'active')
  })
  return () => sub.remove()
})
```

## Relevant Files
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useBanners.ts:31` — refetchInterval
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useInfection.ts:49` — refetchInterval
- `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/query-client.ts` — React Query config
- `/Users/work2021/gyatt-games/zombie/apps/mobile/App.tsx` — potential focusManager setup location

## Discovered By — Architect Agent, 2026-02-15
