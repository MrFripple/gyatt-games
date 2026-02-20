# Bug: CharacterGridScreen infinite scroll replaces data instead of accumulating pages
## Severity — **Low**
When loading more pages, the inventory query fetches a new page but replaces the previous page's data instead of accumulating all pages.
## Symptom
When scrolling past the first page of inventory, only the newest page of characters is displayed. Previous characters disappear.
## Root Cause
`/Users/work2021/gyatt-games/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`, lines 78-90:
```ts
const { data, isLoading, isRefetching, refetch, isFetching } = useInventory({
  page,
  limit: PAGE_SIZE,
  ...
})
```

The `useInventory()` hook uses React Query with the page number in the query key. When `page` increments, a new query fires and `data` reflects only the latest page. There is no accumulation of results from previous pages.

To implement infinite scroll properly, this should use `useInfiniteQuery` from React Query, or maintain a local accumulator of all fetched items.
## Category — **frontend**
## Fix
Replace `useQuery` in `useInventory` with `useInfiniteQuery` and accumulate pages, or maintain a local state accumulator in CharacterGridScreen that appends new page results.
Size estimate: Medium
## Relevant Files
- `/Users/work2021/gyatt-games/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`:78-90,153-159 — pagination logic
- `/Users/work2021/gyatt-games/apps/mobile/src/api/useInventory.ts`:39-53 — useInventory uses useQuery, not useInfiniteQuery
## Discovered By
Mobile Code Review Agent — 2026-02-13

## Escalation
- **Escalated by:** Bug Fixer Agent — 2026-02-13
- **Reason:** Mobile inventory screen pagination (`apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`) — outside bug fixer workspace boundaries
- **Recommendation:** Route to the Mobile Inventory + Character Agent (Agent 5: Inventory). Use `useInfiniteQuery` instead of `useQuery` for proper page accumulation, or maintain local page accumulator.
- **Blocked on:** Agent 5 or mobile developer attention; Medium fix
