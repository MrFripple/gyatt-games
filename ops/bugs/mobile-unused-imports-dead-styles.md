# Bug: 4 trivial dead code items — unused imports and dead stylesheet properties

## Severity — **Low** — no functional impact, minor bundle/readability noise

## Symptom
Unused imports and dead stylesheet properties across 4 files.

## Root Cause

### 1. PullResultsScreen: Unused `useRef` import
`zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:22`
```ts
import React, { useState, useMemo, useCallback, useEffect, useRef } from 'react'
// useRef is never used
```

### 2. BannerCarouselScreen: Unused `FadeInDown` import
`zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:42`
```ts
import Animated, { ..., FadeInDown } from 'react-native-reanimated'
// FadeInDown is never used in JSX or logic
```

### 3. ErrorBoundary: Unused `icon` style
`zombie/apps/mobile/src/components/ui/ErrorBoundary.tsx:82-84`
```ts
icon: { marginBottom: spacing.sm }  // never referenced
```

### 4. PullButton: Unused `loadingText` style
`zombie/apps/mobile/src/components/gacha/PullButton.tsx:352-356`
```ts
loadingText: { fontFamily: fonts.body, fontSize: fonts.sizes.xl, color: colors.text }  // never referenced
```

## Category — frontend

## Fix
Remove each unused import/style property.
**Size: Small** (4 files, 1-4 lines each)

## Relevant Files
- `zombie/apps/mobile/src/screens/gacha/PullResultsScreen.tsx:22`
- `zombie/apps/mobile/src/screens/gacha/BannerCarouselScreen.tsx:42`
- `zombie/apps/mobile/src/components/ui/ErrorBoundary.tsx:82-84`
- `zombie/apps/mobile/src/components/gacha/PullButton.tsx:352-356`

## Discovered By — clean-code-sweeper agent — 2026-02-15
