# Bug: ~1,060 Nullability Warnings from CocoaPods Dependencies

## Severity — **Low** — Build noise only, no runtime impact

## Symptom
Xcode build produces ~1,060 warnings of type:
- `pointer is missing a nullability type specifier (_Nonnull, _Nullable, or _Null_unspecified)` (~780)
- `block pointer is missing a nullability type specifier` (~260)

## Root Cause
Third-party CocoaPods (primarily React Native core headers) do not fully annotate their Objective-C APIs with nullability specifiers. This is an upstream issue in:
- `React-Core` / `React-RCTNetwork` / `React-cxxreact`
- Various Expo modules

## Category — infra

## Fix
Suppress in `Podfile` post_install hook:
```ruby
post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['GCC_WARN_ABOUT_MISSING_NEWLINE'] = 'NO'
      # Suppress nullability warnings from third-party pods
      config.build_settings['OTHER_CFLAGS'] ||= ['$(inherited)']
      config.build_settings['OTHER_CFLAGS'] << '-Wno-nullability-completeness'
    end
  end
end
```
Or wait for React Native 0.77+ / Expo SDK 53 which may fix upstream.

**Size estimate: Small** (Podfile change only)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile`
- Source: React Native ObjC headers in Pods/

## Discovered By — Claude Opus — 2026-02-13
