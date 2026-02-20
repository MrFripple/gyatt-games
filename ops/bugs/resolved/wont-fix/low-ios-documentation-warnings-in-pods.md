# Bug: ~480 Documentation Warnings from CocoaPods Dependencies

## Severity — **Low** — Build noise only, no runtime impact

## Symptom
Xcode build produces ~480 warnings:
- `empty paragraph passed to '@param' command` (~278)
- `empty paragraph passed to '@return' command` (~102)
- `parameter 'progress' not found in the function declaration` (~69)
- `parameter 'disabled:' not found in the function declaration` (~22)
- `parameter 'mountingCoordinator' not found in the function declaration` (~18)
- `'@return' command used in a comment that is attached to a function returning void` (~13)

## Root Cause
Stale or incorrect Doxygen/HeaderDoc comments in React Native and Expo Objective-C sources. Parameters renamed or removed but docs not updated.

## Category — infra

## Fix
Suppress in `Podfile` post_install hook:
```ruby
config.build_settings['OTHER_CFLAGS'] << '-Wno-documentation'
```
Or wait for upstream fixes in React Native / Expo.

**Size estimate: Small** (Podfile change only)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile`
- Source: React Native ObjC sources in Pods/

## Discovered By — Claude Opus — 2026-02-13
