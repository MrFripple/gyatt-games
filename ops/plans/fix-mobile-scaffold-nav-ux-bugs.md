# Fix Plan: Mobile Scaffold, Navigation, and UX Bugs (Consolidated)

**Status: completed**

## Source Bug Tickets
1. `ops/bugs/high-maintabs-uses-placeholders-not-real-screens.md`
2. `ops/bugs/medium-home-screen-uses-mock-data-not-real-stores.md`
3. `ops/bugs/medium-navigation-type-safety-lost-with-as-never-casts.md`
4. `ops/bugs/low-error-boundary-never-used.md`
5. `ops/bugs/low-unused-id-prop-in-3-components.md`
6. `ops/bugs/low-no-email-format-validation.md`
7. `ops/bugs/low-password-minimum-length-inconsistency.md`
8. `ops/bugs/low-accessibility-missing-labels-throughout.md`
9. `ops/bugs/low-all-sound-functions-are-noops.md`
10. `ops/bugs/low-inventory-pagination-doesnt-accumulate-pages.md`
11. `ops/bugs/low-ios-nullability-warnings-in-pods.md`
12. `ops/bugs/low-ios-documentation-warnings-in-pods.md`
13. `ops/bugs/low-ios-deprecated-api-warnings-in-pods.md`
14. `ops/bugs/low-ios-objc-implementation-warnings-in-pods.md`
15. `ops/bugs/low-ios-swift6-sendable-warnings-in-pods.md`
16. `ops/bugs/low-ios-build-config-warnings.md`
17. `ops/bugs/low-ios-codec-pointer-warnings-libdav1d.md`

## Severity: High (ticket #1 alone blocks all feature tabs)

---

## Triage Summary

**17 tickets analyzed. 4 groups identified. Recommended execution order below.**

### Disposition Table

| # | Ticket | Severity | True Complexity | Actionable Now? | Group |
|---|--------|----------|----------------|-----------------|-------|
| 1 | MainTabs placeholders | High | Medium | Yes | A: Navigation |
| 3 | Navigation type casts | Medium | Medium | Yes | A: Navigation |
| 2 | HomeScreen mock data | Medium | Small | Yes | B: Data wiring |
| 4 | ErrorBoundary unused | Low | Small | Yes | B: Data wiring |
| 6 | No email validation | Low | Small | Yes | C: Auth validation |
| 7 | Password min 6 vs 8 | Low | Small | Yes | C: Auth validation |
| 5 | Unused id prop | Low | Small | Yes | D: Cleanup |
| 10 | Inventory pagination | Low | Medium | Yes | D: Cleanup |
| 8 | Accessibility labels | Low | Large | Partially | E: Deferred |
| 9 | Sound functions noops | Low | Medium | No (needs assets) | E: Deferred |
| 11-17 | iOS build warnings | Low | Small | Yes | F: iOS Podfile |

---

## Group A: Navigation Structure (Tickets #1, #3)

### Root Cause Analysis

**Ticket #1** and **Ticket #3** share a single root cause: the navigation architecture was never upgraded from placeholder scaffolding to real nested navigators.

**MainTabs.tsx** (lines 19-22) imports four placeholder "Coming Soon" components:
```ts
import { GachaPlaceholder } from '../screens/gacha/GachaPlaceholder'
import { CampaignPlaceholder } from '../screens/campaign/CampaignPlaceholder'
import { InventoryPlaceholder } from '../screens/inventory/InventoryPlaceholder'
import { ShopPlaceholder } from '../screens/shop/ShopPlaceholder'
```

Meanwhile, fully implemented screens exist and are ready to use:
- `BannerCarouselScreen` at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx` -- imports its own `GachaNavProp` type with sub-screens (`PullAnimation`, `PullResults`, `PullHistory`, `Rates`)
- `ChapterSelectScreen` at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/campaign/ChapterSelectScreen.tsx` -- has sub-navigation (chapter -> stage grid -> stage detail -> battle)
- `CharacterGridScreen` at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` -- navigates to `CharacterDetail` and `Upgrade` screens
- `ShopScreen` at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/screens/shop/ShopScreen.tsx` -- self-contained, no sub-navigation needed

**Ticket #3** is a downstream consequence: without nested stack navigators, screens resort to `as never` / `as any` casts to navigate to sub-screens that don't exist in the type system. The casts appear in:
- `HomeScreen.tsx` lines 126, 135, 144: `navigation.navigate('Main', { screen: 'Gacha' } as any)`
- `CharacterGridScreen.tsx` line 170: `(navigation as any).navigate('CharacterDetail', { characterId })`
- `CharacterGridScreen.tsx` line 238: `(navigation as any).navigate('Gacha')`
- `CharacterDetailScreen.tsx` line 123: `(navigation as any).navigate('Upgrade', { characterId: item.character.id })`

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/navigation/types.ts` | nav-auth-flow, nav-main-tabs | Add nested stack param lists | Medium -- all typed navigation depends on this |
| `apps/mobile/src/navigation/MainTabs.tsx` | nav-main-tabs | Replace placeholders with nested stack navigators | Medium -- core navigation structure |
| `apps/mobile/src/screens/home/HomeScreen.tsx` | user-profile, banner-list | Remove `as any` casts | Low -- only changes navigation calls |
| `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` | inventory-list | Remove `as any`/`as never` casts | Low |
| `apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx` | inventory-detail, inventory-favorite | Remove `as any` cast | Low |
| `apps/mobile/src/screens/campaign/ChapterSelectScreen.tsx` | campaign-chapter-list | Wire into nested stack | Low |

### Solution Design

Create **four nested stack navigators** (one per tab that needs sub-navigation) and define their param lists in `types.ts`. Replace the flat placeholder components in `MainTabs.tsx` with these nested stacks. Then remove all `as never`/`as any` casts.

The approach is: define types first, then build navigator components, then update screens. This keeps TypeScript happy at each step.

**Why this approach:** The alternative of keeping flat tabs and using modals/state for sub-screens would require refactoring all existing screens (BannerCarouselScreen already assumes stack navigation via `navigation.navigate('PullAnimation',...)`). Nested stacks align with what the screens already expect.

### Alternatives Considered
- **Modal-based navigation for sub-screens:** Rejected -- BannerCarouselScreen already calls `navigation.navigate('PullAnimation', ...)` expecting stack-based navigation. Changing to modals would require rewriting all existing screen logic.
- **Keep placeholders, add screens later:** Rejected -- the real screens are already fully built and wired to API hooks. There is nothing to wait for.

### Implementation Steps

#### Step A1: Add nested stack param lists to types.ts

**File:** `zombie/apps/mobile/src/navigation/types.ts`

**Change:** Add param list types for each tab's nested stack, and update `MainTabParamList` to use `NavigatorScreenParams` for tabs that have nested stacks.

**Before (lines 25-32):**
```ts
/** Bottom tab navigator -- 5 main sections */
export type MainTabParamList = {
  Home: undefined
  Gacha: undefined
  Campaign: undefined
  Inventory: undefined
  Shop: undefined
}
```

**After:**
```ts
/** Gacha tab stack */
export type GachaStackParamList = {
  BannerCarousel: undefined
  PullAnimation: { highestRarity: string }
  PullResults: undefined
  PullHistory: undefined
  Rates: undefined
}

/** Campaign tab stack */
export type CampaignStackParamList = {
  ChapterSelect: undefined
  StageGrid: { chapterId: string }
  StageDetail: { stageId: string }
  TeamFormation: { stageId: string }
  Battle: { stageId: string }
}

/** Inventory tab stack */
export type InventoryStackParamList = {
  CharacterGrid: undefined
  CharacterDetail: { characterId: string }
  Upgrade: { characterId: string }
}

/** Bottom tab navigator -- 5 main sections */
export type MainTabParamList = {
  Home: undefined
  Gacha: NavigatorScreenParams<GachaStackParamList>
  Campaign: NavigatorScreenParams<CampaignStackParamList>
  Inventory: NavigatorScreenParams<InventoryStackParamList>
  Shop: undefined
}
```

**Why:** This makes the type system aware of all possible nested navigation targets. `NavigatorScreenParams` allows parent navigators to address child screens.

**Test:** `pnpm typecheck` should pass (may reveal type errors in screens that use `as never` -- expected; those are fixed in step A3).

#### Step A2: Replace placeholders in MainTabs.tsx with nested stack navigators

**File:** `zombie/apps/mobile/src/navigation/MainTabs.tsx`

**Change:** Remove placeholder imports. Create three nested stack navigator components (GachaStack, CampaignStack, InventoryStack). Wire them as tab screens.

**Remove these imports (lines 19-22):**
```ts
import { GachaPlaceholder } from '../screens/gacha/GachaPlaceholder'
import { CampaignPlaceholder } from '../screens/campaign/CampaignPlaceholder'
import { InventoryPlaceholder } from '../screens/inventory/InventoryPlaceholder'
import { ShopPlaceholder } from '../screens/shop/ShopPlaceholder'
```

**Replace with:**
```ts
import { createNativeStackNavigator } from '@react-navigation/native-stack'
import type { GachaStackParamList, CampaignStackParamList, InventoryStackParamList } from './types'

// Real screen imports
import { BannerCarouselScreen } from '../screens/gacha/BannerCarouselScreen'
import { PullAnimationScreen } from '../screens/gacha/PullAnimationScreen'
import { PullResultsScreen } from '../screens/gacha/PullResultsScreen'
import { ChapterSelectScreen } from '../screens/campaign/ChapterSelectScreen'
import { CharacterGridScreen } from '../screens/inventory/CharacterGridScreen'
import { CharacterDetailScreen } from '../screens/inventory/CharacterDetailScreen'
import { ShopScreen } from '../screens/shop/ShopScreen'
```

**Add three nested stack navigator components before the MainTabs function:**
```ts
const GachaStack = createNativeStackNavigator<GachaStackParamList>()
function GachaNavigator() {
  return (
    <GachaStack.Navigator screenOptions={{ headerShown: false }}>
      <GachaStack.Screen name="BannerCarousel" component={BannerCarouselScreen} />
      <GachaStack.Screen name="PullAnimation" component={PullAnimationScreen} />
      <GachaStack.Screen name="PullResults" component={PullResultsScreen} />
    </GachaStack.Navigator>
  )
}

const CampaignStack = createNativeStackNavigator<CampaignStackParamList>()
function CampaignNavigator() {
  return (
    <CampaignStack.Navigator screenOptions={{ headerShown: false }}>
      <CampaignStack.Screen name="ChapterSelect" component={ChapterSelectScreen} />
    </CampaignStack.Navigator>
  )
}

const InventoryStack = createNativeStackNavigator<InventoryStackParamList>()
function InventoryNavigator() {
  return (
    <InventoryStack.Navigator screenOptions={{ headerShown: false }}>
      <InventoryStack.Screen name="CharacterGrid" component={CharacterGridScreen} />
      <InventoryStack.Screen name="CharacterDetail" component={CharacterDetailScreen} />
    </InventoryStack.Navigator>
  )
}
```

**Update tab screen registrations:**

Replace `component={GachaPlaceholder}` with `component={GachaNavigator}` (line 60).
Replace `component={CampaignPlaceholder}` with `component={CampaignNavigator}` (line 68).
Replace `component={InventoryPlaceholder}` with `component={InventoryNavigator}` (line 75).
Replace `component={ShopPlaceholder}` with `component={ShopScreen}` (line 83).

**IMPORTANT NOTE:** `ChapterSelectScreen` has an `onChapterPress` prop in its interface. When wrapping it in a stack navigator, the navigator passes `navigation` and `route` props. The screen will need a small adjustment to use `useNavigation` internally instead of relying on the `onChapterPress` prop -- OR the CampaignNavigator wrapper should pass a callback. The simplest initial approach is to register it and let the campaign agent (Agent 4) handle wiring the `onChapterPress` prop to navigate to `StageGrid`. For now, do NOT register `StageGrid`/`StageDetail`/`TeamFormation`/`Battle` screens since those screens' navigation props may not be ready. Register only `ChapterSelect` as the initial route. Add a TODO comment noting this.

**Why:** This is the core fix that makes all four tabs functional. Each tab now has its own navigation stack so sub-screen navigation works.

**Test:** The app should launch, all 5 tabs should be visible and tappable, Gacha/Campaign/Inventory/Shop should show real content instead of "Coming Soon".

#### Step A3: Remove all `as never` and `as any` navigation casts

**File:** `zombie/apps/mobile/src/screens/home/HomeScreen.tsx`

**Change at lines 126, 135, 144:** The HomeScreen is INSIDE the `Main` navigator (it's a tab screen), so it should not navigate to `('Main', { screen: 'Gacha' })`. It should navigate to the sibling tab directly.

With the global `ReactNavigation.RootParamList` extending `RootStackParamList`, and `useNavigation()` typed to the root, the calls need to be:
```ts
// Before:
navigation.navigate('Main', { screen: 'Gacha' } as any)
// After:
navigation.navigate('Main', { screen: 'Gacha' })
```

However, since HomeScreen IS inside the Main navigator, the parent is actually the Tab navigator. The correct pattern is to use the `navigation.navigate` with just the tab name:
```ts
// For a tab screen navigating to a sibling tab:
navigation.getParent()?.navigate('Gacha')
```

But since the global `RootParamList` includes `Main: NavigatorScreenParams<MainTabParamList>`, the cast-free syntax from any screen is:
```ts
navigation.navigate('Main', { screen: 'Gacha' })
```

After step A1 updates `MainTabParamList` to use `NavigatorScreenParams<GachaStackParamList>` for the Gacha tab, this becomes:
```ts
navigation.navigate('Main', { screen: 'Gacha', params: { screen: 'BannerCarousel' } })
```

Or more simply, since `BannerCarousel` is the initial route, we can omit `params`:
```ts
navigation.navigate('Main', { screen: 'Gacha' })
```

This should now typecheck without `as any` because `MainTabParamList.Gacha` is `NavigatorScreenParams<GachaStackParamList>`, and `NavigatorScreenParams` allows being addressed without specifying the inner screen (defaults to initial route).

**File:** `zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

**Change at line 170:** Replace `(navigation as any).navigate('CharacterDetail', { characterId })` with properly typed navigation.

Import the correct navigation type:
```ts
import type { NativeStackNavigationProp } from '@react-navigation/native-stack'
import type { InventoryStackParamList } from '../../navigation/types'
```
Then type the hook:
```ts
const navigation = useNavigation<NativeStackNavigationProp<InventoryStackParamList>>()
```
And the navigate call becomes:
```ts
navigation.navigate('CharacterDetail', { characterId })
```

**Change at line 238:** Replace `(navigation as any).navigate('Gacha')` with:
```ts
// Navigate to sibling tab from within a nested stack.
// Use the root navigation to address the tab navigator.
navigation.getParent()?.getParent()?.navigate('Main', { screen: 'Gacha' })
```

Or use the `CompositeNavigationProp` type. The simpler approach for the empty-state CTA:
```ts
import { useNavigation, CommonActions } from '@react-navigation/native'
// ...
navigation.dispatch(
  CommonActions.navigate({ name: 'Gacha' })
)
```

The cleanest approach here is to use `CommonActions.navigate` which traverses the navigation tree to find the matching screen name.

**File:** `zombie/apps/mobile/src/screens/inventory/CharacterDetailScreen.tsx`

**Change at line 123:** Replace `(navigation as any).navigate('Upgrade', { characterId: item.character.id })` with properly typed navigation:
```ts
const navigation = useNavigation<NativeStackNavigationProp<InventoryStackParamList>>()
// ...
navigation.navigate('Upgrade', { characterId: item.character.id })
```

**Why:** Removing type casts restores compile-time safety. If screen names or params change in the future, TypeScript will catch mismatches instead of crashing at runtime.

**Test:** `pnpm typecheck` passes. Navigate between tabs and to sub-screens manually.

---

## Group B: Data Wiring & Error Handling (Tickets #2, #4)

### Root Cause Analysis

**Ticket #2:** `HomeScreen.tsx` defines `MOCK_USER` (line 35) with hardcoded values and uses it throughout the template. The `useUserStore` and `useUser()` hook are both fully implemented (confirmed at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/stores/user.ts` and `/Users/work2021/gyatt-games/zombie/apps/mobile/src/api/useUser.ts`) but never imported or used in HomeScreen.

**Ticket #4:** `ErrorBoundary` at `/Users/work2021/gyatt-games/zombie/apps/mobile/src/components/ui/ErrorBoundary.tsx` is a complete, well-implemented class component with fallback UI and reset functionality, but it's never imported anywhere.

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/screens/home/HomeScreen.tsx` | user-profile, user-daily-login | Replace mock data with real store hooks | Low |
| `apps/mobile/src/navigation/RootNavigator.tsx` | nav-auth-flow, nav-main-tabs | Wrap with ErrorBoundary | Low |
| `apps/mobile/src/navigation/MainTabs.tsx` | nav-main-tabs | Optional: wrap each tab with ErrorBoundary | Low |

### Implementation Steps

#### Step B1: Wire HomeScreen to real user data

**File:** `zombie/apps/mobile/src/screens/home/HomeScreen.tsx`

**Add imports:**
```ts
import { useUserStore } from '../../stores/user'
import { useUser, useDailyLogin } from '../../api/useUser'
```

**Remove the MOCK_USER constant entirely (lines 34-40).**

**Replace the beginning of the HomeScreen function body with:**
```ts
export function HomeScreen() {
  const insets = useSafeAreaInsets()
  const navigation = useNavigation()
  const [dailyClaimed, setDailyClaimed] = useState(false)

  // Real data from stores (synced from server via useUser hook)
  useUser() // triggers initial fetch + store sync on mount
  const username = useUserStore((s) => s.username)
  const freeCurrency = useUserStore((s) => s.freeCurrency)
  const premiumCurrency = useUserStore((s) => s.premiumCurrency)
  const dailyLoginStreak = useUserStore((s) => s.dailyLoginStreak)

  const dailyLogin = useDailyLogin()

  const handleClaimDaily = () => {
    dailyLogin.mutate(undefined, {
      onSuccess: () => {
        setDailyClaimed(true)
      },
      onError: (err) => {
        // The server returns an error if already claimed today
        console.warn('[HomeScreen] Daily login claim failed:', err.message)
      },
    })
  }
```

**Update template references:**
- `{MOCK_USER.username}` -> `{username ?? 'Summoner'}`
- `amount={MOCK_USER.free_currency}` -> `amount={freeCurrency}`
- `amount={MOCK_USER.premium_currency}` -> `amount={premiumCurrency}`
- `{MOCK_USER.daily_login_streak}-day streak` -> `{dailyLoginStreak}-day streak`

**Update the Button to also show loading state:**
```ts
<Button
  variant={dailyClaimed ? 'secondary' : 'primary'}
  size="sm"
  disabled={dailyClaimed || dailyLogin.isPending}
  onPress={handleClaimDaily}
  loading={dailyLogin.isPending}
>
  {dailyClaimed ? 'Claimed' : 'Claim'}
</Button>
```

**Why:** Replaces hardcoded stale data with live server-synced data. The `useUser()` hook triggers a fetch on mount and syncs to the Zustand store, so `useUserStore` selectors always have fresh data.

**Test:** Log in, verify the HomeScreen shows your actual username and currency balance. Tap "Claim" and verify the daily login streak updates.

#### Step B2: Wrap navigation tree with ErrorBoundary

**File:** `zombie/apps/mobile/src/navigation/RootNavigator.tsx`

**Add import:**
```ts
import { ErrorBoundary } from '../components/ui/ErrorBoundary'
```

**Wrap the return value:**

**Before (line 36-44):**
```ts
return (
  <Stack.Navigator screenOptions={{ headerShown: false }}>
    {isAuthenticated ? (
      <Stack.Screen name="Main" component={MainTabs} />
    ) : (
      <Stack.Screen name="Auth" component={AuthStack} />
    )}
  </Stack.Navigator>
)
```

**After:**
```ts
return (
  <ErrorBoundary>
    <Stack.Navigator screenOptions={{ headerShown: false }}>
      {isAuthenticated ? (
        <Stack.Screen name="Main" component={MainTabs} />
      ) : (
        <Stack.Screen name="Auth" component={AuthStack} />
      )}
    </Stack.Navigator>
  </ErrorBoundary>
)
```

**Why:** One wrapping point at the root catches all unhandled render errors. The ErrorBoundary's "Try Again" button will reset the error state and re-render the navigator. Individual tab-level wrapping can be added later for more granular error isolation, but root-level is the critical first step.

**Test:** Force a render error in a component (temporarily throw in a useEffect) and verify the fallback UI appears instead of a white screen.

---

## Group C: Auth Validation (Tickets #6, #7)

### Root Cause Analysis

**Ticket #6:** Both `LoginScreen.tsx` (line 48) and `RegisterScreen.tsx` (line 49-50) only check `email.length > 0`. No format validation. Users can submit "hello" as an email, get a slow server-side rejection.

**Ticket #7:** Both auth screens validate `password.length >= 6`. The backend at `worker/src/lib/validation.ts:85` enforces `z.string().min(8, ...)` for registration. The old monolith `App.tsx` line 189 placeholder text says "min 8 chars". The mobile screens accept 6 -- creating a mismatch where a 6-7 char password passes client-side but fails server-side.

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/screens/auth/LoginScreen.tsx` | auth-login | Update validation logic | Low |
| `apps/mobile/src/screens/auth/RegisterScreen.tsx` | auth-register | Update validation logic | Low |

### Implementation Steps

#### Step C1: Add email format validation and fix password minimum

**File:** `zombie/apps/mobile/src/screens/auth/LoginScreen.tsx`

**Change at line 48:**

**Before:**
```ts
const isValid = email.length > 0 && password.length >= 6
```

**After:**
```ts
const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
const isValid = emailRegex.test(email) && password.length >= 8
```

**File:** `zombie/apps/mobile/src/screens/auth/RegisterScreen.tsx`

**Change at lines 49-50:**

**Before:**
```ts
const isValid =
  username.length >= 3 && email.length > 0 && password.length >= 6
```

**After:**
```ts
const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
const isValid =
  username.length >= 3 && emailRegex.test(email) && password.length >= 8
```

**Also update the placeholder text on line 103:**

**Before:**
```ts
placeholder="At least 6 characters"
```

**After:**
```ts
placeholder="At least 8 characters"
```

**Why:** Aligns frontend validation with backend requirement (8 chars). Prevents wasted network round trips for obviously invalid emails. The regex is intentionally simple -- it catches common mistakes ("hello", "abc123") without rejecting valid but unusual email addresses.

**Test:** Try submitting "hello" as email -- button should be disabled. Try a 7-char password -- button should be disabled. Try valid email + 8-char password -- button enables.

---

## Group D: Code Cleanup (Tickets #5, #10)

### Ticket #5: Unused `id` prop

### Root Cause Analysis

Three components define `id: string` in their props interface but never destructure or use the value:

1. `ChapterCard.tsx` line 18 defines `id: string`, line 31 destructures props but omits `id`
2. `PackCard.tsx` line 17 defines `id: string`, line 29 destructures props but omits `id`
3. `StageNode.tsx` line 19 defines `id: string`, line 38 destructures props but omits `id`

All three receive `id` from parent components (verified: `ChapterSelectScreen.tsx` line 128 passes `id={chapter.id}`, `ShopScreen.tsx` line 160 passes `id={pack.id}`). The `id` is being passed but silently dropped.

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/components/campaign/ChapterCard.tsx` | campaign-chapter-list | Add `testID` prop usage | Low |
| `apps/mobile/src/components/shop/PackCard.tsx` | shop-list | Add `testID` prop usage | Low |
| `apps/mobile/src/components/campaign/StageNode.tsx` | campaign-stage-detail | Add `testID` prop usage | Low |

### Implementation Steps

#### Step D1: Apply `id` as `testID` for testing accessibility

**Rationale:** Removing `id` from the interface would break the parent components that pass it. The better fix is to destructure `id` and apply it as `testID` on the root Pressable element, which enables testing.

**File:** `zombie/apps/mobile/src/components/campaign/ChapterCard.tsx`

**Change at line 31:** Add `id` to the destructured props:
```ts
export function ChapterCard({
  id,
  name,
  // ... rest
}: ChapterCardProps) {
```

**Add `testID` to the root Pressable (line 46):**
```ts
<Pressable
  testID={id}
  style={...}
```

**File:** `zombie/apps/mobile/src/components/shop/PackCard.tsx`

Same pattern -- destructure `id` at line 29, add `testID={id}` to the root Pressable at line 46.

**File:** `zombie/apps/mobile/src/components/campaign/StageNode.tsx`

Same pattern -- destructure `id` at line 38, add `testID={id}` to the root Pressable at line 53.

**Why:** Gives the `id` prop a concrete purpose (testing). Follows React Native convention for test identifiers. No risk since `testID` is a no-op in production builds.

**Test:** Verify no TypeScript errors. Existing behavior unchanged.

### Ticket #10: Inventory pagination

### Root Cause Analysis

`CharacterGridScreen.tsx` uses `useInventory({ page, ... })` which calls `useQuery` with the page number in the query key. When `page` increments from 1 to 2, React Query replaces the cached data for page 1 with the result for page 2. Previous characters disappear.

The `useInventory` hook at `apps/mobile/src/api/useInventory.ts` (lines 43-58) uses standard `useQuery`, not `useInfiniteQuery`. The query key includes the full params object, so each page is a separate cache entry. But `CharacterGridScreen` only reads `data` from the latest `useInventory()` call, which only returns the current page.

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/src/api/useInventory.ts` | inventory-list | Add `useInfiniteInventory` hook | Medium -- new hook, existing hook unchanged |
| `apps/mobile/src/screens/inventory/CharacterGridScreen.tsx` | inventory-list | Switch to infinite query hook | Medium -- pagination logic changes |

### Implementation Steps

#### Step D2: Add useInfiniteInventory hook

**File:** `zombie/apps/mobile/src/api/useInventory.ts`

**Add a new export after the existing `useInventory` function (do NOT remove `useInventory` -- it may be used elsewhere):**

```ts
import { useQuery, useInfiniteQuery, useMutation, useQueryClient } from '@tanstack/react-query'

// ... existing code ...

/**
 * Infinite-scrolling inventory query.
 * Accumulates pages as the user scrolls.
 */
export function useInfiniteInventory(params?: Omit<GetInventoryParams, 'page'>) {
  return useInfiniteQuery({
    queryKey: [...inventoryKeys.lists(), 'infinite', params ?? {}],
    queryFn: ({ pageParam = 1 }) =>
      apiClient<GetInventoryResponse>('/api/inventory', {
        params: {
          page: pageParam,
          limit: params?.limit,
          rarity: params?.rarity,
          sort: params?.sort,
          order: params?.order,
        },
      }),
    initialPageParam: 1,
    getNextPageParam: (lastPage, allPages) => {
      const totalPages = Math.ceil(lastPage.total / (params?.limit ?? 30))
      const nextPage = allPages.length + 1
      return nextPage <= totalPages ? nextPage : undefined
    },
  })
}
```

#### Step D3: Update CharacterGridScreen to use infinite query

**File:** `zombie/apps/mobile/src/screens/inventory/CharacterGridScreen.tsx`

**Replace the import:**
```ts
import { useInfiniteInventory, useToggleFavorite } from '../../api/useInventory'
```

**Remove the `page` state (line 71):** `const [page, setPage] = useState(1)` -- no longer needed.

**Replace the useInventory call (lines 80-92) with:**
```ts
const {
  data,
  isLoading,
  isRefetching,
  refetch,
  isFetchingNextPage,
  fetchNextPage,
  hasNextPage,
} = useInfiniteInventory({
  limit: PAGE_SIZE,
  rarity: rarityFilter ?? undefined,
  sort: apiSort,
  order: sortOrder,
})
```

**Update the `filteredItems` memo to flatten pages:**
Replace `if (!data?.items) return []` and `let items = [...data.items]` with:
```ts
if (!data?.pages) return []
let items = data.pages.flatMap((page) => page.items)
```

**Update handleRefresh:**
```ts
const handleRefresh = useCallback(() => {
  refetch()
}, [refetch])
```

**Update handleLoadMore:**
```ts
const handleLoadMore = useCallback(() => {
  if (hasNextPage && !isFetchingNextPage) {
    fetchNextPage()
  }
}, [hasNextPage, isFetchingNextPage, fetchNextPage])
```

**Update the total count in renderHeader:**
```ts
const total = data?.pages[0]?.total ?? 0
// ...
<Text style={styles.totalText}>{total} Characters</Text>
```

**Update the long-press handler (line 178):**
Replace `data?.items.find(...)` with flattened lookup:
```ts
const allItems = data?.pages.flatMap((p) => p.items) ?? []
const item = allItems.find((i) => i.character.id === characterId)
```

**Why:** `useInfiniteQuery` is the correct React Query pattern for infinite scroll. It accumulates all pages automatically and provides `fetchNextPage`/`hasNextPage` for clean pagination.

**Test:** Load inventory, scroll past 30 items, verify items from page 1 remain visible as page 2 loads.

---

## Group E: Deferred Items (Tickets #8, #9)

### Ticket #8: Accessibility labels -- DEFERRED

**Rationale:** This is a Large-effort systematic issue touching every component and screen file in the app. It is NOT a bug fix -- it is a feature enhancement. It should be a separate plan executed as a dedicated accessibility pass, ideally by having each feature agent (3, 4, 5, 6) add labels to their owned components, coordinated by Agent 1 for shared UI and navigation.

**Recommendation:** File as a separate plan: `plan-mobile-accessibility-pass.md`. Do NOT mix into this bug fix plan. However, Step A2 above should include `accessibilityLabel` on the `TabIcon` component since it's being touched anyway:

```ts
function TabIcon({ icon, focused, label }: { icon: string; focused: boolean; label: string }) {
  return (
    <Text
      style={[
        styles.tabIcon,
        { color: focused ? colors.accent : colors.textMuted },
      ]}
      accessibilityLabel={label}
    >
      {icon}
    </Text>
  )
}
```

And update each tab's `tabBarIcon` to pass `label`:
```ts
tabBarIcon: ({ focused }) => <TabIcon icon="🏠" focused={focused} label="Home" />,
```

This is the minimum a11y fix for the navigation, which is already being modified.

### Ticket #9: Sound functions no-ops -- DEFERRED

**Rationale:** These are intentional stubs with TODO comments. They cannot be implemented until audio assets are available and `expo-av` is integrated. This is a feature implementation, not a bug fix.

**Recommendation:** No action needed now. The no-op functions are the correct intermediate state -- they let screens call sound functions without crashing. When audio assets are ready, implement via a dedicated plan.

---

## Group F: iOS Build Warning Suppression (Tickets #11-17)

### Root Cause Analysis

All 7 tickets are build-time warnings from third-party CocoaPods dependencies (React Native, Expo modules, SDWebImage, libdav1d, etc.). They have zero runtime impact. All are upstream issues that will be resolved when upgrading to React Native 0.77+ / Expo SDK 53+.

**Ticket #15 (Swift 6 Sendable):** Explicitly cannot be fixed in our codebase -- it's in Expo Swift source. Wait for upstream.

**Tickets #11-14, #16-17:** All fixable with a single Podfile `post_install` block modification.

### Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `apps/mobile/ios/Podfile` | None (build config) | Add warning suppression flags | Low |

### Implementation Steps

#### Step F1: Add comprehensive warning suppression to Podfile post_install

**File:** `zombie/apps/mobile/ios/Podfile`

**Change:** Inside the existing `post_install do |installer|` block (line 47), AFTER the `react_native_post_install` call (line 48-53) and BEFORE the code signing block (line 57), add:

```ruby
    # ── Suppress third-party pod build warnings ──────────────────────────
    # These are upstream issues in React Native 0.76 / Expo SDK 52 pods.
    # Remove this block after upgrading to RN 0.77+ / Expo SDK 53+.
    installer.pods_project.targets.each do |target|
      target.build_configurations.each do |bc|
        # Suppress nullability, documentation, and ObjC implementation warnings
        # from React Native and Expo ObjC headers (tickets #11, #12, #14)
        bc.build_settings['OTHER_CFLAGS'] ||= ['$(inherited)']
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-nullability-completeness'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-documentation'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-objc-designated-initializers'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-incomplete-implementation'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-incompatible-pointer-types'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-deprecated-declarations'
        bc.build_settings['OTHER_CFLAGS'] << '-Wno-strict-prototypes'

        # Suppress AppIntents metadata extraction warning (ticket #16)
        bc.build_settings['SWIFT_EMIT_LOC_STRINGS'] = 'NO'
      end

      # Suppress unused function warnings specifically in libdav1d (ticket #17)
      if target.name == 'libdav1d'
        target.build_configurations.each do |bc|
          bc.build_settings['OTHER_CFLAGS'] << '-Wno-unused-function'
          bc.build_settings['OTHER_CFLAGS'] << '-Wno-enum-compare-conditional'
        end
      end
    end

    # Deduplicate linker flags to suppress "ignoring duplicate libraries" (ticket #16)
    installer.pods_project.targets.each do |target|
      target.build_configurations.each do |bc|
        if bc.build_settings['OTHER_LDFLAGS']
          bc.build_settings['OTHER_LDFLAGS'] = Array(bc.build_settings['OTHER_LDFLAGS']).uniq
        end
      end
    end
```

**IMPORTANT:** The existing `post_install` block uses `config` as a variable name for build configurations inside the code signing loop (line 60). The new code above uses `bc` to avoid shadowing. Verify that the variable names do not conflict.

**Why:** Suppresses ~1,600+ build warnings that are pure noise from third-party code. Does not suppress warnings in our own source code (the flags are applied at the pod target level). The block is clearly documented for removal when upstream fixes land.

**Ticket #15 (Swift 6 Sendable):** No action needed. These are informational warnings about future Swift 6 behavior in Expo modules. They will become errors only when Xcode enforces Swift 6 strict concurrency (not default yet). Expo will fix upstream before that becomes mandatory.

**Test:** Run `cd zombie/apps/mobile/ios && pod install` then build in Xcode. Warning count should drop from ~1,600+ to near zero for third-party pods.

---

## Execution Order

This plan should be executed in this order due to dependencies:

```
1. Step A1 (types.ts)              -- Types first, everything else depends on these
2. Step A2 (MainTabs.tsx)          -- Navigator structure
3. Step A3 (remove casts)          -- Clean up navigation calls
4. Step B1 (HomeScreen data)       -- Independent of A but logically follows
5. Step B2 (ErrorBoundary)         -- Independent
6. Steps C1 (auth validation)      -- Independent
7. Steps D1 (unused id prop)       -- Independent
8. Steps D2-D3 (inventory pagination) -- Independent
9. Step F1 (Podfile)               -- Independent of all above
```

Steps 4-9 are mutually independent and can be executed in any order or in parallel.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes with zero errors in `apps/mobile/`
- [ ] All 5 tabs render real content (no "Coming Soon" text)
- [ ] HomeScreen shows actual username and currency from the server
- [ ] HomeScreen daily claim button calls the real API
- [ ] Navigating from HomeScreen quick links to Gacha/Campaign/Inventory works
- [ ] CharacterGridScreen -> CharacterDetail navigation works without crash
- [ ] CharacterDetailScreen -> Upgrade navigation works
- [ ] BannerCarouselScreen -> PullAnimation flow works
- [ ] No `as never` or `as any` casts remain in navigation calls
- [ ] Email field rejects "hello" on both Login and Register screens
- [ ] Password field requires 8+ chars on both Login and Register screens
- [ ] RegisterScreen placeholder text says "At least 8 characters"
- [ ] ErrorBoundary catches render errors (test with forced error)
- [ ] Inventory infinite scroll accumulates pages (page 1 items persist when loading page 2)
- [ ] iOS build warning count drops significantly after Podfile changes
- [ ] `ChapterCard`, `PackCard`, `StageNode` have `testID` props applied

## Rollback Plan

Each group is independent and can be reverted separately:
- **Group A:** Revert `types.ts` and `MainTabs.tsx` changes, restore placeholder imports
- **Group B:** Remove store imports from HomeScreen, restore MOCK_USER; remove ErrorBoundary wrapper
- **Group C:** Change password min back to 6, remove email regex
- **Group D:** Remove `testID` additions; switch back to `useInventory` from `useInfiniteInventory`
- **Group F:** Remove the warning suppression block from Podfile, run `pod install`

## Follow-up Items

- [ ] **File plan: `plan-mobile-accessibility-pass.md`** -- Systematic a11y labeling across all components (Ticket #8)
- [ ] **File plan: `plan-mobile-sound-implementation.md`** -- Implement sound functions with `expo-av` when audio assets are available (Ticket #9)
- [ ] **Wire remaining campaign sub-screens** -- `StageGrid`, `StageDetail`, `TeamFormation`, `Battle` need to be registered in `CampaignNavigator` (Agent 4's responsibility)
- [ ] **Wire `Upgrade` screen** in `InventoryNavigator` once the upgrade screen is ready (Agent 5)
- [ ] **Wire `PullHistory` and `Rates` screens** in `GachaNavigator` (Agent 3)
- [ ] **Delete placeholder files** after confirming they are no longer imported: `GachaPlaceholder.tsx`, `CampaignPlaceholder.tsx`, `InventoryPlaceholder.tsx`, `ShopPlaceholder.tsx`
- [ ] **Monitor Expo SDK 53 / RN 0.77 releases** -- remove Podfile warning suppression block when upstream fixes land
- [ ] **ChapterSelectScreen prop issue** -- Currently has `onChapterPress` as a required prop. When wrapped in a stack navigator, it needs to use `useNavigation` internally instead. Agent 4 should refactor this.
