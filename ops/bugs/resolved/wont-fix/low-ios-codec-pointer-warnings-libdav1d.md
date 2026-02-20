# Bug: Incompatible Pointer Type Warnings in libdav1d (expo-image dependency)

## Severity — **Low** — Build noise; codec works correctly despite type mismatches

## Symptom
Xcode build produces incompatible pointer type warnings from the `libdav1d` AV1 codec (bundled with `expo-image`):
- `incompatible pointer types assigning to 'coef *' (aka 'short *') from 'uint8_t *' (aka 'unsigned char *')`
- `incompatible pointer types passing 'int16_t[3][74][82]' to parameter of type 'const entry (*)[74][82]'`
- `incompatible pointer types passing 'uint8_t[3][4096]' to parameter of type 'const uint8_t (*)[256]'`
- `conditional expression between different enumeration types ('enum CompInterPredMode' and 'enum InterPredMode')`
- `unused function 'ghSpherical2tilt'` (20 instances)

## Root Cause
The `libdav1d` C library uses intentional type-punning for performance in its video decoding pipeline. These are not bugs — the codec relies on these casts for its SIMD-optimized paths. The `expo-image` pod bundles this codec for AV1/AVIF image support.

## Category — infra

## Fix
Suppress per-pod in Podfile post_install:
```ruby
if target.name == 'libdav1d'
  config.build_settings['OTHER_CFLAGS'] << '-Wno-incompatible-pointer-types'
  config.build_settings['OTHER_CFLAGS'] << '-Wno-unused-function'
  config.build_settings['OTHER_CFLAGS'] << '-Wno-enum-compare-conditional'
end
```

**Size estimate: Small** (Podfile change only)

## Relevant Files
- `apps/mobile/ios/Podfile`
- Affected pod: libdav1d (via expo-image)

## Discovered By — Claude Opus — 2026-02-13
