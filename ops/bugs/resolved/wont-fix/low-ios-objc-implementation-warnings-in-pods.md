# Bug: ~20 ObjC Implementation Warnings from CocoaPods Dependencies

## Severity — **Low** — Build noise, unlikely runtime impact

## Symptom
Xcode build produces various ObjC implementation warnings from third-party pods:

### Designated Initializer Issues
- `convenience initializer missing a 'self' call to another initializer`
- `convenience initializer should not invoke an initializer on 'super'`
- `designated initializer missing a 'super' call to a designated initializer`
- `method override for the designated initializer of the superclass '-init' not found`
- `method override for the designated initializer of the superclass '-initWithSurface:sizeMeasureMode:' not found`

### Incomplete Implementations
- `method definition for '_childrenToRemoveFromContainer:atIndices:' not found`
- `method definition for 'createClass:constructor:' not found`
- `method definition for 'deviceYear' not found`
- `method possibly missing a [super invalidate] call`

### Type Safety
- `incompatible pointer types assigning to 'NSMutableDictionary *' from 'NSDictionary *'`
- `incompatible pointer types passing 'NSURLSessionTask *' to parameter of type 'NSURLSessionUploadTask *'`
- `incompatible pointer types sending 'UIView *' to parameter of type 'RCTRootView *'`
- `incompatible pointer types returning 'NSURLSessionDownloadTask *' from result type 'NSURLSessionUploadTask *'`
- `implicit conversion from enumeration type 'RNGestureHandlerDirection' to 'UISwipeGestureRecognizerDirection'`

### Protocol Conformance
- `class 'EXConstantsService' does not conform to protocol 'EXConstantsInterface'`

### Misc
- `duplicate definition of category 'Privates' on interface 'RCTComponentData'` (7 instances)
- `conflicting return type in implementation of 'activateAfterLongPress': 'CGFloat' vs 'void'`
- `implementing deprecated class` / `implementing deprecated method`
- `a function declaration without a prototype is deprecated in all versions of C` (8 instances)

## Root Cause
Known issues in React Native 0.76, Expo SDK 52, and RNGestureHandler ObjC code. Tracked upstream.

## Category — infra

## Fix
Suppress selectively in Podfile or wait for upstream fixes.
```ruby
# In post_install, per-target:
config.build_settings['OTHER_CFLAGS'] << '-Wno-objc-designated-initializers'
config.build_settings['OTHER_CFLAGS'] << '-Wno-incomplete-implementation'
config.build_settings['OTHER_CFLAGS'] << '-Wno-incompatible-pointer-types'
```

**Size estimate: Small** (Podfile change only)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile`
- Affected pods: React-Core, React-RCTFabric, RNGestureHandler, EXConstants, ExpoFileSystem

## Discovered By — Claude Opus — 2026-02-13
