# Bug: iOS Build Fails — Stale Yoga Pod Headers Missing LayoutableChildren.h

## Severity — **Critical** — iOS native build completely broken, cannot compile

## Symptom
Running `xcodebuild` (or Xcode Build) on `DaGoat.xcworkspace` fails with:
```
yoga/node/Node.h:15:10: fatal error: 'yoga/node/LayoutableChildren.h' file not found
```
This error repeats across multiple Yoga compilation units (`YGPixelGrid.cpp`, `YGNodeStyle.cpp`, `YGNodeLayout.cpp`, `YGConfig.cpp`), causing 3+ compile failures and `BUILD FAILED`.

## Root Cause
The Pod header symlinks in `ios/Pods/Headers/Private/Yoga/yoga/node/` are stale — they were generated from an older version of React Native's Yoga engine and never regenerated after `node_modules` was updated.

**Source directory** (`node_modules/react-native/ReactCommon/yoga/yoga/node/`):
- `CachedMeasurement.h`, **`LayoutableChildren.h`**, `LayoutResults.cpp`, `LayoutResults.h`, `Node.cpp`, `Node.h`

**Pod headers** (`ios/Pods/Headers/Private/Yoga/yoga/node/`):
- `CachedMeasurement.h`, `LayoutResults.h`, `Node.h` — **missing `LayoutableChildren.h`**

Full diff shows **3 missing headers** across the Yoga tree:
- `yoga/enums/BoxSizing.h`
- `yoga/node/LayoutableChildren.h`
- `yoga/style/StyleSizeLength.h`

## Category — **infra** (iOS native build tooling)

## Fix
Clean Pods entirely and reinstall from scratch:
```bash
cd zombie/apps/mobile/ios
rm -rf Pods Podfile.lock
rm -rf ~/Library/Developer/Xcode/DerivedData/DaGoat-*
rm -rf build/
pod install
```
This regenerates all header symlinks from the current `node_modules/react-native` source.

**Size estimate:** Small (single command sequence, no code changes)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile` — Pod configuration
- `zombie/apps/mobile/ios/Podfile.lock` — Stale lock file (checksum mismatch)
- `zombie/apps/mobile/ios/Pods/Headers/Private/Yoga/yoga/node/` — Missing symlinks
- `zombie/node_modules/react-native/ReactCommon/yoga/yoga/` — Source of truth for Yoga headers
- Related: `ios-sdwebimage-deployment-target-too-low.md`

## Discovered By — Claude Opus agent, 2026-02-14
