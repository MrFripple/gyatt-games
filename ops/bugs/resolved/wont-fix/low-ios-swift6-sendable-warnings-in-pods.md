# Bug: ~10 Swift 6 Sendable Conformance Warnings from Expo Modules

## Severity — **Low** — Build noise now; will become errors in Swift 6

## Symptom
Xcode build produces Swift warnings about Sendable conformance:
- `non-final class 'CopyOrMoveDirectoryToFileException' cannot conform to 'Sendable'`
- `non-final class 'DestinationAlreadyExistsException' cannot conform to 'Sendable'`
- `non-final class 'FetchRequestCanceledException' cannot conform to 'Sendable'`
- `non-final class 'FetchUnknownException' cannot conform to 'Sendable'`
- `non-final class 'InvalidKeyException' cannot conform to 'Sendable'`
- `non-final class 'InvalidTypeDirectoryException' cannot conform to 'Sendable'`
- `non-final class 'InvalidTypeFileException' cannot conform to 'Sendable'`
- `non-final class 'KeyChainException' cannot conform to 'Sendable'`
- `class 'AnimatedImage' must restate inherited '@unchecked Sendable' conformance`
- `generic parameter 'InnerType' shadows generic parameter from outer scope`

Also minor Swift issues:
- `cast from 'any AnyDynamicType' to unrelated type 'Data.Type' always fails`
- `coercion of implicitly unwrappable value of type 'Any?' to 'Any'`
- `expression implicitly coerced from 'Int?'/'String?' to 'Any'`
- `no calls to throwing functions occur within 'try' expression`

## Root Cause
Expo modules (ExpoFileSystem, ExpoSecureStore, ExpoImage) use non-final classes conforming to `Sendable`, which Swift 6 strict concurrency checking disallows. Currently warnings, will be errors when Swift 6 language mode is enforced.

## Category — infra

## Fix
Wait for Expo SDK 53+ which should update Swift code for Swift 6 compatibility.

**Size estimate: Upstream** (cannot fix in our codebase)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile`
- Affected pods: ExpoFileSystem, ExpoSecureStore, ExpoImage, ExpoModulesCore

## Discovered By — Claude Opus — 2026-02-13
