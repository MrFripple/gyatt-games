# Bug: Duplicate navigation param list type definitions

## Severity — **Low** — Convention violation, duplicate types

## Symptom
`GachaStackParamList` and `InventoryStackParamList` are defined in both the canonical `navigation/types.ts` and in standalone stack files. The standalone stack files (`GachaStack.tsx`, `InventoryStack.tsx`) appear to be unused — `MainTabs.tsx` defines its own inline stack navigators.

## Root Cause
Refactoring left orphaned files with duplicate type declarations.

- `apps/mobile/src/navigation/types.ts:16-26` — canonical definitions with ReactNavigation global augmentation
- `apps/mobile/src/navigation/GachaStack.tsx:9-14` — standalone redeclaration
- `apps/mobile/src/navigation/InventoryStack.tsx:8-12` — standalone redeclaration

## Category — frontend

## Fix
Either delete the standalone stack files or refactor MainTabs.tsx to import them. Canonical types should only live in `types.ts`.

**Size: Small** (delete 2 files or refactor 1)

## Relevant Files
- `apps/mobile/src/navigation/types.ts`
- `apps/mobile/src/navigation/GachaStack.tsx`
- `apps/mobile/src/navigation/InventoryStack.tsx`
- `apps/mobile/src/navigation/MainTabs.tsx`

## Discovered By — clean-code-sweeper agent (conventions) — 2026-02-14
