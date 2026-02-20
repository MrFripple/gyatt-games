# Plan: Wire Mobile Entry Point to Modular Architecture

## Source Bug Ticket
`ops/bugs/critical-mobile-entry-uses-monolith-src-dead-code.md`

## Severity: Medium (downgraded from Critical — planned migration, not accidental)

## Root Cause
`apps/mobile/App.tsx` is the 634-line monolithic prototype. The modular `src/` (90+ files) is unreachable. Entry point `RootNavigator` in `src/navigation/` is never mounted.

## Pre-Conditions
- All mobile agents (3-6) should have completed core implementations
- `queryClient` export from `@/api/query-client` must exist
- `@/` path alias must resolve correctly in TypeScript and Metro

## Implementation Steps

### Step 1: Archive monolith
```bash
mv apps/mobile/App.tsx apps/mobile/App.prototype.tsx
```

### Step 2: Create new App.tsx
```tsx
import React from 'react'
import { StatusBar } from 'expo-status-bar'
import { SafeAreaProvider } from 'react-native-safe-area-context'
import { NavigationContainer } from '@react-navigation/native'
import { QueryClientProvider } from '@tanstack/react-query'
import { queryClient } from '@/api/query-client'
import { RootNavigator } from '@/navigation/RootNavigator'

export default function App() {
  return (
    <SafeAreaProvider>
      <QueryClientProvider client={queryClient}>
        <NavigationContainer theme={{ dark: true, colors: {
          primary: '#4ADE80', background: '#0F172A', card: '#1E293B',
          text: '#F8FAFC', border: '#334155', notification: '#EF4444',
        }}}>
          <StatusBar style="light" />
          <RootNavigator />
        </NavigationContainer>
      </QueryClientProvider>
    </SafeAreaProvider>
  )
}
```

### Step 3: Verify path alias
Ensure `@/` maps to `./src/` in both `tsconfig.json` and `babel.config.js`.

### Step 4: index.ts unchanged
Already imports from `./App` — no change needed.

## Verification
- [ ] `pnpm typecheck` passes
- [ ] `expo start` launches without errors
- [ ] Auth screen renders (not the old monolith)
- [ ] After login, 5-tab navigator works

## Rollback
Rename `App.prototype.tsx` back to `App.tsx`.
