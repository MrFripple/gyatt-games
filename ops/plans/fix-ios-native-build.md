# Plan: Fix iOS Native Build (Xcode Compilation)

## Status: COMPLETE — all steps executed, BUILD SUCCEEDED

## Problem Summary
The iOS native build (`xcodebuild` / Xcode "Build") fails completely. The app only works via `expo start` (JS-only dev server). When opening `DaGoat.xcworkspace` in Xcode and building, or running `expo run:ios`, the build fails with fatal C++ compilation errors in the Yoga layout engine.

### Confirmed Errors (from `xcodebuild` output)
1. **CRITICAL**: `fatal error: 'yoga/node/LayoutableChildren.h' file not found` — 3 Yoga headers missing from Pod symlinks
2. **WARNING**: `IPHONEOS_DEPLOYMENT_TARGET is set to 9.0` for SDWebImage (Xcode 26.2 requires >= 12.0)
3. **WARNING**: Build phase script warnings (no outputs specified)

### Root Cause
Pods were installed from an older React Native version. The `node_modules` were updated (RN 0.81.5) but `pod install` was never re-run, leaving stale header symlinks that reference files that have been renamed/added in the newer Yoga source.

### Environment
- Xcode 26.2 (iOS 26.2 SDK)
- React Native 0.81.5 + Expo SDK 54
- CocoaPods 1.16.2
- Ruby 2.6.10 (system, EOL)
- macOS x86_64 (Intel)
- Node v22.22.0

---

## Fix Steps

### Step 1: Clean Stale iOS Build Artifacts
**What:** Remove all stale Pods, DerivedData, and build directories
**Why:** The Pods header symlinks are out of sync with node_modules. A clean reinstall is the only way to regenerate them correctly.

```bash
cd zombie/apps/mobile

# Remove stale Pods and lock file
rm -rf ios/Pods ios/Podfile.lock

# Remove DerivedData for this project
rm -rf ~/Library/Developer/Xcode/DerivedData/DaGoat-*

# Remove local build directory
rm -rf ios/build
```

**Files touched:** None (deletions only)
**Risk:** Low — these are all regenerated artifacts

---

### Step 2: Fix SDWebImage Deployment Target Warning
**What:** Add a deployment target floor to the Podfile's `post_install` block
**Why:** SDWebImage's podspec sets `IPHONEOS_DEPLOYMENT_TARGET = 9.0`, but Xcode 26.2 requires >= 12.0. This warning will eventually become an error.

**File:** `zombie/apps/mobile/ios/Podfile`

**Change:** Add deployment target floor inside `post_install`:
```ruby
post_install do |installer|
  react_native_post_install(
    installer,
    config[:reactNativePath],
    :mac_catalyst_enabled => false,
    :ccache_enabled => ccache_enabled?(podfile_properties),
  )

  # Ensure all pods meet minimum deployment target (Xcode 26.2 requires >= 12.0)
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |bc|
      if bc.build_settings['IPHONEOS_DEPLOYMENT_TARGET'].to_f < 15.1
        bc.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.1'
      end
    end
  end
end
```

**Risk:** Low — this is a widely-used pattern in React Native projects

---

### Step 3: Reinstall Pods
**What:** Run `pod install` to regenerate all Pod headers, frameworks, and build scripts
**Why:** This is the step that actually fixes the missing Yoga headers

```bash
cd zombie/apps/mobile/ios
pod install
```

**Expected output:** Should complete without errors, generating fresh `Podfile.lock` and `Pods/` directory with correct header symlinks.

**Risk:** Low — standard CocoaPods operation

---

### Step 4: Verify Build
**What:** Run the full xcodebuild to confirm the fix
```bash
cd zombie/apps/mobile
xcodebuild -workspace ios/DaGoat.xcworkspace \
  -scheme DaGoat \
  -sdk iphonesimulator \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build 2>&1 | tail -20
```

**Expected:** `BUILD SUCCEEDED`

**If it fails:** Capture the new errors — they may reveal additional issues masked by the Yoga failure (e.g., Skia, Reanimated, or RevenueCat native compilation issues with Xcode 26.2).

---

### Step 5: Test App Launch
**What:** Start Metro and launch on simulator
```bash
# Terminal 1
cd zombie/apps/mobile && npx expo start --clear

# Terminal 2 (or via Xcode Run button)
cd zombie/apps/mobile && npx expo run:ios
```

**Expected:** App launches on iPhone 17 Pro simulator, auto-logs in, shows the home screen.

---

## Future Work (not in this plan)

### Android Build Issues
Android build hasn't been tested yet in this investigation. Potential issues:
- Gradle version compatibility with React Native 0.81.5
- Kotlin version requirements
- New Architecture (Fabric/TurboModules) Android setup
- Android SDK/NDK version requirements

**Recommendation:** After iOS is fixed, run `expo run:android` and capture errors for a separate plan.

### Ruby Upgrade (Medium priority)
Ruby 2.6.10 is EOL. Should upgrade to Ruby 3.3+ via rbenv before the next Expo SDK upgrade. Tracked in `ops/bugs/ios-ruby-2-6-eol-cocoapods-risk.md`.

---

## Bug Tickets Filed
1. `ops/bugs/ios-stale-yoga-pod-headers-build-failure.md` — **Critical** — the primary build failure
2. `ops/bugs/ios-sdwebimage-deployment-target-too-low.md` — **Medium** — deployment target warning
3. `ops/bugs/ios-ruby-2-6-eol-cocoapods-risk.md` — **Medium** — Ruby EOL risk

---

## Commands Summary (for user to run)
```bash
# Step 1: Clean
cd zombie/apps/mobile
rm -rf ios/Pods ios/Podfile.lock ios/build
rm -rf ~/Library/Developer/Xcode/DerivedData/DaGoat-*

# Step 2: I'll edit the Podfile (deployment target fix)

# Step 3: Reinstall pods
cd zombie/apps/mobile/ios && pod install

# Step 4: Build
cd zombie/apps/mobile
xcodebuild -workspace ios/DaGoat.xcworkspace \
  -scheme DaGoat -sdk iphonesimulator -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build 2>&1 | tail -20

# Step 5: Launch
npx expo start --clear  # Terminal 1
npx expo run:ios         # Terminal 2
```
