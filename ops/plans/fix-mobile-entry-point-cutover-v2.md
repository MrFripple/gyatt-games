# Fix Plan: Wire Mobile Entry Point to Modular src/ Architecture (v2)

**Status: completed**

## Source Bug Ticket(s)
- `ops/bugs/critical-mobile-entry-uses-monolith-src-dead-code.md`

## Severity: Medium (downgraded from Critical)

**Severity rationale:** The ticket calls this Critical, but this is not a defect -- it is a planned migration. The monolithic `App.tsx` was always the Phase 0 prototype. The modular `src/` directory was built by Agents 1-6 as the replacement. The bug is that the cutover step was never executed. This is a "last mile" integration task, not a regression.

## Supersedes
This plan supersedes `ops/plans/fix-mobile-entry-point-cutover.md` (v1). That plan missed a critical gap: the `@/` path alias used throughout `src/` is configured in `tsconfig.json` but NOT in `babel.config.js` or `metro.config.js`. Without `babel-plugin-module-resolver`, Metro cannot resolve `@/stores/auth`, `@/api/client`, etc., and the app will crash at runtime with "Unable to resolve module" errors.

---

## Root Cause Analysis

**File:** `/Users/work2021/gyatt-games/apps/mobile/index.ts`
```ts
import { registerRootComponent } from 'expo'
import App from './App'   // <-- imports the 634-line monolith
registerRootComponent(App)
```

The monolith (`App.tsx`) is a self-contained prototype with inline auth, inline tab navigation, inline API calls, and inline styles. The modular `src/` directory contains 90+ files with proper navigation (`RootNavigator` -> `AuthStack` / `MainTabs`), Zustand stores, React Query hooks, and feature screens.

**Critical gap in v1 plan:** Every file in `src/` uses the `@/` path alias:
- `import { useAuthStore } from '@/stores/auth'` (in `RootNavigator.tsx`)
- `import { getSecure, setSecure, clearAllSecure } from '@/utils/storage'` (in `stores/auth.ts`)
- `import { apiClient } from './client'` (OK, relative -- but most files use `@/`)

TypeScript resolves `@/` via `tsconfig.json` paths (`"@/*": ["./src/*"]`). But Metro bundler does NOT read tsconfig paths. It needs `babel-plugin-module-resolver` to resolve these at bundle time. The current `babel.config.js` has only `babel-preset-expo` and `react-native-reanimated/plugin` -- no module resolver.

---

## Blast Radius

| File | Flows Affected | Change Type | Risk |
|------|---------------|-------------|------|
| `zombie/apps/mobile/App.tsx` | All mobile flows | Replace monolith with provider wrapper | High -- app root |
| `zombie/apps/mobile/babel.config.js` | All mobile flows | Add module-resolver plugin for `@/` alias | Medium -- affects all imports |
| `zombie/apps/mobile/index.ts` | All mobile flows | No change needed | None |

**Files that must already exist (pre-conditions):**
- `src/navigation/RootNavigator.tsx` -- EXISTS, verified
- `src/navigation/AuthStack.tsx` -- EXISTS, verified
- `src/navigation/MainTabs.tsx` -- EXISTS, verified
- `src/api/query-client.ts` -- EXISTS, verified (exports `queryClient`)
- `src/stores/auth.ts` -- EXISTS, verified (exports `useAuthStore`)
- `src/theme/colors.ts` -- EXISTS, verified
- All screen files referenced by navigators -- verified via glob (90+ files)

**What breaks if we mess this up:** The entire mobile app. This is the root component. If the new App.tsx fails to render, no screen is visible. But the rollback is trivial (rename the archived prototype back).

---

## Solution Design

Three changes in this order:
1. Add `babel-plugin-module-resolver` to resolve `@/` -> `./src/` at bundle time
2. Archive the monolith (`App.tsx` -> `App.prototype.tsx`)
3. Create new `App.tsx` that wraps `RootNavigator` with required providers

**Why this order matters:** Step 1 must happen before Step 3 because the new App.tsx will import from `@/navigation/RootNavigator` (or use a relative path -- but all existing `src/` files use `@/`, so the resolver must be active regardless).

### Alternatives Considered
- **Alternative A: Replace all `@/` imports with relative paths.** Rejected. 90+ files use `@/`. Massive diff, high risk of introducing path errors, and it removes a useful convention.
- **Alternative B: Use `expo-router` which auto-resolves `@/`.** Rejected. expo-router requires a fundamentally different navigation architecture (file-based routing). The app already has explicit stack/tab navigators.
- **Alternative C: Configure metro.config.js for alias resolution.** Partially viable, but Metro's alias support is limited. `babel-plugin-module-resolver` is the standard, widely-used approach for Expo projects.

---

## Implementation Steps

### Step 1: Install babel-plugin-module-resolver and configure

**Install:**
```bash
cd /Users/work2021/gyatt-games/apps/mobile
pnpm add -D babel-plugin-module-resolver
```

**File:** `/Users/work2021/gyatt-games/apps/mobile/babel.config.js`

**Before:**
```js
module.exports = function (api) {
  api.cache(true)
  return {
    presets: ['babel-preset-expo'],
    plugins: ['react-native-reanimated/plugin'],
  }
}
```

**After:**
```js
module.exports = function (api) {
  api.cache(true)
  return {
    presets: ['babel-preset-expo'],
    plugins: [
      [
        'module-resolver',
        {
          root: ['./'],
          alias: {
            '@': './src',
          },
        },
      ],
      // react-native-reanimated/plugin MUST be listed last
      'react-native-reanimated/plugin',
    ],
  }
}
```

**Why:** The `react-native-reanimated/plugin` documentation requires it to be the LAST plugin in the list. The module-resolver plugin must come before it.

**Test:** After this change, run `npx expo start --clear` to clear the Metro cache (path resolution is cached). Verify no "Unable to resolve module @/" errors in the terminal.

---

### Step 2: Archive the monolith

**Command:**
```bash
mv /Users/work2021/gyatt-games/apps/mobile/App.tsx \
   /Users/work2021/gyatt-games/apps/mobile/App.prototype.tsx
```

**Why:** Preserves the prototype for reference. The file is 634 lines of working code that can serve as documentation for the original API integration patterns. It can be deleted after the modular app is confirmed working.

---

### Step 3: Create new App.tsx with provider stack

**File:** `/Users/work2021/gyatt-games/apps/mobile/App.tsx`

```tsx
/**
 * App root — wraps the modular RootNavigator with required providers.
 *
 * Provider stack (outermost to innermost):
 * 1. SafeAreaProvider — safe area insets for notch/island devices
 * 2. QueryClientProvider — React Query cache for API hooks
 * 3. NavigationContainer — React Navigation with dark theme
 * 4. StatusBar — light text on dark background
 * 5. RootNavigator — auth-conditional navigation (AuthStack | MainTabs)
 *
 * @flow nav-auth-flow
 * @flow nav-main-tabs
 */

import React from 'react'
import { StatusBar } from 'expo-status-bar'
import { SafeAreaProvider } from 'react-native-safe-area-context'
import { NavigationContainer, DefaultTheme } from '@react-navigation/native'
import { QueryClientProvider } from '@tanstack/react-query'
import { queryClient } from '@/api/query-client'
import { RootNavigator } from '@/navigation/RootNavigator'

const DarkTheme = {
  ...DefaultTheme,
  dark: true,
  colors: {
    ...DefaultTheme.colors,
    primary: '#4ADE80',
    background: '#0F172A',
    card: '#1E293B',
    text: '#F8FAFC',
    border: '#334155',
    notification: '#EF4444',
  },
}

export default function App() {
  return (
    <SafeAreaProvider>
      <QueryClientProvider client={queryClient}>
        <NavigationContainer theme={DarkTheme}>
          <StatusBar style="light" />
          <RootNavigator />
        </NavigationContainer>
      </QueryClientProvider>
    </SafeAreaProvider>
  )
}
```

**Why this provider order:**
- `SafeAreaProvider` must be outermost because navigation components need safe area insets
- `QueryClientProvider` wraps navigation because screens inside navigators call `useQuery`/`useMutation`
- `NavigationContainer` must wrap `RootNavigator` because it provides the navigation context
- `StatusBar` is a side-effect component; position within the tree doesn't matter, but placing it near the root keeps it visible

**What the old monolith had that this preserves:**
- Dark background (`#0F172A`)
- Light status bar
- Safe area handling (the old monolith used `SafeAreaView`; the new setup uses `SafeAreaProvider` which is the correct approach for React Navigation)

**What the old monolith had that this intentionally removes:**
- Dev auto-login (`DEV_AUTO_LOGIN` flag) -- handled by `stores/auth.ts` `loadFromStorage()` which restores persisted tokens
- Module-level `token` variable -- replaced by Zustand store
- Inline API client -- replaced by `api/client.ts`
- All inline screens -- replaced by proper screen components

---

### Step 4: Verify index.ts (no changes needed)

**File:** `/Users/work2021/gyatt-games/apps/mobile/index.ts`
```ts
import { registerRootComponent } from 'expo'
import App from './App'
registerRootComponent(App)
```

This already imports from `./App` which will resolve to the new `App.tsx`. No change needed.

---

## Verification Checklist

- [ ] `pnpm typecheck` passes (from `zombie/` root)
- [ ] `npx expo start --clear` launches without "Unable to resolve module" errors
- [ ] App renders auth screen (LoginScreen) on first launch, NOT the old monolith
- [ ] After login, bottom tab navigator appears with 5 tabs (Home, Resurrect, Campaign, Collection, Shop)
- [ ] Navigating between all 5 tabs works without crash
- [ ] `@/` imports resolve correctly at runtime (verified by any screen rendering)
- [ ] `react-native-reanimated` still works (reanimated plugin is still last in babel config)
- [ ] No reference to old `App.prototype.tsx` in any import

## Rollback Plan

1. Rename `App.prototype.tsx` back to `App.tsx`
2. Revert `babel.config.js` to remove module-resolver plugin
3. Uninstall `babel-plugin-module-resolver`: `pnpm remove babel-plugin-module-resolver`

Total rollback time: ~30 seconds. The monolith is completely self-contained and has zero dependencies on `src/`.

## Follow-up Items

- **Delete prototype after verification:** Once the modular app is confirmed stable, delete `App.prototype.tsx`. It has served its purpose.
- **Dev auto-login:** The old monolith had `DEV_AUTO_LOGIN` with hardcoded credentials. The modular auth store (`stores/auth.ts`) restores tokens from SecureStore, so previously logged-in users stay logged in. First-time dev setup requires manual login. Consider adding a dev utility if this is a pain point.
- **MainTabs still uses Placeholder components:** The `MainTabs.tsx` navigator still imports `GachaPlaceholder`, `CampaignPlaceholder`, `InventoryPlaceholder`, and `ShopPlaceholder` instead of the real screen stacks. This is a separate issue -- each tab needs to be wired to its actual stack navigator (e.g., Gacha tab -> Gacha stack navigator with BannerCarouselScreen, PullAnimationScreen, PullResultsScreen). File separate tickets for each tab.
- **expo-constants for API URL:** The auth store's `getBaseUrl()` uses `expo-constants` to find `apiBaseUrl` from app config. The old monolith hardcoded `http://localhost:8787`. Verify that `app.json` or `app.config.ts` includes `extra: { apiBaseUrl: 'http://localhost:8787' }` for dev, or that the fallback in `getBaseUrl()` works.
