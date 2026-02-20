# Bug: Build Configuration Warnings (Linker, Script Phases, Metadata)

## Severity — **Low** — Build noise, no runtime impact

## Symptom
Xcode build produces 4 build configuration warnings:

### 1. Duplicate Library Linker Warning
```
ld: ignoring duplicate libraries: '-lc++'
```

### 2. Script Phase Missing Outputs (3 instances)
```
Run script build phase '[CP-User] [Hermes] Replace Hermes for the right configuration, if needed'
will be run during every build because it does not specify any outputs.
(in target 'hermes-engine' from project 'Pods')

Run script build phase '[CP-User] [RN]Check rncore' will be run during every build
because it does not specify any outputs.
(in target 'React-Fabric' from project 'Pods')

Run script build phase '[CP-User] [RN]Check rncore' will be run during every build
because it does not specify any outputs.
(in target 'React-FabricComponents' from project 'Pods')
```

### 3. Metadata Extraction Warning
```
Metadata extraction skipped. No AppIntents.framework dependency found.
```

## Root Cause
1. **Duplicate `-lc++`**: Multiple pods link against libc++; linker deduplicates automatically
2. **Script phase outputs**: React Native's CocoaPods scripts don't declare outputs, causing them to run on every build (slower incremental builds)
3. **AppIntents**: Xcode 15+ metadata extraction looks for AppIntents framework which we don't use

## Category — infra

## Fix
1. **Duplicate library**: Suppress in Podfile post_install:
   ```ruby
   config.build_settings['OTHER_LDFLAGS'] = config.build_settings['OTHER_LDFLAGS'].uniq
   ```
2. **Script phases**: Known RN issue, fixed in newer versions. Can add dummy outputs in post_install.
3. **AppIntents**: Add `SWIFT_EMIT_LOC_STRINGS = NO` to build settings.

**Size estimate: Small** (Podfile changes only)

## Relevant Files
- `apps/mobile/ios/Podfile`

## Discovered By — Claude Opus — 2026-02-13
