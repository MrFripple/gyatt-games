# Bug: ~50 Deprecated iOS API Warnings from CocoaPods Dependencies

## Severity — **Low** — No runtime impact today; may break in future iOS versions

## Symptom
Xcode build produces ~50 deprecation warnings from third-party pods using APIs deprecated in iOS 11–15:

### iOS 15+ Deprecations (UTType migration)
- `kUTTagClassFilenameExtension` → `UTTagClassFilenameExtension`
- `kUTTagClassMIMEType` → `UTTagClassMIMEType`
- `kUTTypeImage/JPEG/PNG` → `UTType.image/jpeg/png`
- `UTTypeCopyPreferredTagWithClass` → `UTType` class
- `UTTypeCreatePreferredIdentifierForTag` → `UTType` class
- `UTTypeConformsTo` → `UTType.conformsToType:`
- `windows` → `UIWindowScene.windows`
- `SecTrustGetCertificateAtIndex` (iOS 15)

### iOS 13 Deprecations
- `keyWindow` → use window scene
- `statusBarFrame` / `statusBarOrientation` → window scene properties
- `UIApplicationDidChangeStatusBarFrameNotification` → `viewWillTransitionToSize:`
- `application:performFetchWithCompletionHandler:` → `BGAppRefreshTask`
- `CC_MD5` → SHA256
- `NSURLNetworkServiceTypeVoIP` → PushKit

### iOS 12 Deprecations
- `kSecAttrAccessibleAlways` → `kSecAttrAccessibleAfterFirstUnlock`

### iOS 11 Deprecations
- `CGColorSpaceCopyICCProfile` / `CGColorSpaceCreateWithICCProfile`
- `fetchAssetsWithALAssetURLs:options:`

### iOS 10 Deprecations
- `syscall` → `kdebug_signpost()`

### Expo/RN Internal Deprecations
- `bridgelessEnabled` → `newArchEnabled` (~5 instances)
- `turboModuleEnabled` → `newArchEnabled` (~4 instances)
- `fabricEnabled` → `newArchEnabled` (~6 instances)
- `RCTLocalAssetImageLoader` → `RCTBundleAssetImageLoader`
- `reload` → `RCTReloadCommand`
- `sendDeviceEventWithName:body:` → subclass `RCTEventEmitter`
- `send:` → `sendString:error:` or `sendData:error:`
- `extraModulesForBridge:` → TurboModule-compatible modules
- `new` (Expo auto-registration)
- `setDebugLogsEnabled:` → `setLogLevel`
- `adjustsImageWhenDisabled` (iOS 15, UIButtonConfiguration)
- `webImageContext` (SDWebImage, iOS 8)

## Root Cause
Third-party dependencies (React Native 0.76, Expo SDK 52, SDWebImage, expo-secure-store, etc.) still use deprecated Apple APIs. These are upstream issues.

## Category — infra

## Fix
1. **Short-term**: Suppress with `-Wno-deprecated-declarations` in Podfile post_install (per-pod to keep our own deprecation warnings visible)
2. **Medium-term**: Upgrade to React Native 0.77+ / Expo SDK 53 when available — many of these are tracked upstream
3. **Long-term**: Apple may remove these APIs entirely in future iOS versions, forcing upstream patches

**Size estimate: Small** (Podfile suppression) / **Upstream** (actual fix)

## Relevant Files
- `apps/mobile/ios/Podfile`
- Affected pods: React-Core, React-RCTNetwork, ExpoSecureStore, ExpoModulesCore, SDWebImage, RNGestureHandler

## Discovered By — Claude Opus — 2026-02-13
