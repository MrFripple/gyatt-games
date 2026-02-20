# Bug: iOS Build Warning — SDWebImage Deployment Target 9.0 Below Xcode 26.2 Minimum

## Severity — **Medium** — Warning now, will become error as Xcode drops legacy target support

## Symptom
During iOS build:
```
warning: The iOS Simulator deployment target 'IPHONEOS_DEPLOYMENT_TARGET' is set to 9.0,
but the range of supported deployment target versions is 12.0 to 26.2.99.
(in target 'SDWebImage-SDWebImage' from project 'Pods')
```

## Root Cause
The `SDWebImage` pod specifies `IPHONEOS_DEPLOYMENT_TARGET = 9.0` in its podspec, but Xcode 26.2 requires a minimum of `12.0`. The project's own deployment target is correctly set to `15.1`, but individual pod targets can override this with their own (lower) values.

This is a common issue when third-party pods haven't updated their minimum deployment targets to match modern Xcode requirements.

## Category — **infra** (iOS build configuration)

## Fix
Add a deployment target floor in the `post_install` block of the Podfile:

```ruby
post_install do |installer|
  react_native_post_install(
    installer,
    config[:reactNativePath],
    :mac_catalyst_enabled => false,
    :ccache_enabled => ccache_enabled?(podfile_properties),
  )

  # Force minimum deployment target for all pods
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      if config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'].to_f < 15.1
        config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.1'
      end
    end
  end
end
```

**Size estimate:** Small (single Podfile edit)

## Relevant Files
- `zombie/apps/mobile/ios/Podfile:55-62` — post_install block to modify
- `zombie/apps/mobile/ios/Podfile.properties.json` — deployment target source (`15.1`)
- Related: `ios-stale-yoga-pod-headers-build-failure.md`

## Discovered By — Claude Opus agent, 2026-02-14
