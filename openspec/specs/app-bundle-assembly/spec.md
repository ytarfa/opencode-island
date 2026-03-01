# Capability: App Bundle Assembly

## Purpose

Defines the assembly process that takes the compiled SPM binary and produces a complete, signed macOS `.app` bundle with all required resources, frameworks, and metadata.

## Requirements

### Requirement: Assembly script creates valid macOS app bundle
A `scripts/assemble-app.sh` script SHALL take the compiled binary from `swift build` output and assemble a complete macOS `.app` bundle with the following structure:
```
Claude Island.app/
  Contents/
    MacOS/ClaudeIsland
    Info.plist
    Resources/
      AppIcon.icns
      Assets.car
      claude-island-state.py
    Frameworks/
      Sparkle.framework/
```

#### Scenario: Bundle structure is complete
- **WHEN** `scripts/assemble-app.sh` is run after `swift build -c release`
- **THEN** the output `.app` bundle SHALL contain all required files in the correct directory structure

#### Scenario: App bundle launches successfully
- **WHEN** the assembled `.app` bundle is opened via `open "build/Claude Island.app"`
- **THEN** the application SHALL launch and function identically to the Xcode-built version

### Requirement: Info.plist processed with actual values
The assembly script SHALL process the `Info.plist` template, replacing Xcode build-setting variables with concrete values:
- `$(PRODUCT_BUNDLE_IDENTIFIER)` replaced with `com.celestial.ClaudeIsland`
- `$(CURRENT_PROJECT_VERSION)` replaced with the build number from the `VERSION` file
- `$(MARKETING_VERSION)` replaced with the version string from the `VERSION` file

#### Scenario: Processed Info.plist has no variables
- **WHEN** the `.app` bundle's `Contents/Info.plist` is inspected
- **THEN** it SHALL NOT contain any `$(...)` variable references and SHALL have the correct bundle identifier, version, and build number

#### Scenario: Sparkle configuration preserved
- **WHEN** the `.app` bundle's `Contents/Info.plist` is inspected
- **THEN** it SHALL contain the `SUFeedURL`, `SUPublicEDKey`, and `SUEnableAutomaticChecks` keys with their original values

### Requirement: Asset catalog compiled via actool
The assembly script SHALL compile `ClaudeIsland/Assets.xcassets` using `xcrun actool` to produce `Assets.car` and `AppIcon.icns` in the app bundle's `Resources/` directory.

#### Scenario: Icons compiled correctly
- **WHEN** the asset catalog is compiled
- **THEN** `AppIcon.icns` SHALL be generated in `Contents/Resources/` containing all icon sizes from the source asset catalog

#### Scenario: Accent color compiled
- **WHEN** the asset catalog is compiled
- **THEN** `Assets.car` SHALL be generated in `Contents/Resources/` containing the compiled AccentColor

### Requirement: Sparkle framework embedded in bundle
The assembly script SHALL locate the Sparkle.framework from SPM's build artifacts (`.build/artifacts/`) and copy it into the app bundle's `Contents/Frameworks/` directory with correct `@rpath` configuration.

#### Scenario: Sparkle framework present in bundle
- **WHEN** the `.app` bundle is inspected
- **THEN** `Contents/Frameworks/Sparkle.framework` SHALL exist and be a valid signed framework

#### Scenario: Sparkle loads at runtime
- **WHEN** the app is launched
- **THEN** the Sparkle updater SHALL initialize and be able to check for updates

### Requirement: Python resource bundled
The assembly script SHALL copy `ClaudeIsland/Resources/claude-island-state.py` into the app bundle's `Contents/Resources/` directory.

#### Scenario: Python script in bundle
- **WHEN** the `.app` bundle is inspected
- **THEN** `Contents/Resources/claude-island-state.py` SHALL exist and be identical to the source file

### Requirement: Code signing with hardened runtime
The assembly script SHALL sign the assembled `.app` bundle using `codesign` with:
- Developer ID Application identity (automatic detection or configurable via environment variable)
- Hardened runtime enabled (`--options runtime`)
- Entitlements from `ClaudeIsland/Resources/ClaudeIsland.entitlements`
- Deep signing (`--deep`) to cover embedded frameworks
- Force signing (`--force`) to replace any existing signatures

#### Scenario: App is validly signed
- **WHEN** `codesign --verify --deep --strict "build/Claude Island.app"` is run
- **THEN** the verification SHALL pass without errors

#### Scenario: Hardened runtime enabled
- **WHEN** `codesign -d --verbose "build/Claude Island.app"` is run
- **THEN** the output SHALL show the runtime flag is set

#### Scenario: Entitlements applied
- **WHEN** `codesign -d --entitlements - "build/Claude Island.app"` is run
- **THEN** the output SHALL show `com.apple.security.app-sandbox` set to `false` and `com.apple.security.files.user-selected.read-only` set to `true`

### Requirement: xcodeproj removed from version control
The `ClaudeIsland.xcodeproj` directory SHALL be removed from version control and added to `.gitignore`. Developers who prefer Xcode can open `Package.swift` directly.

#### Scenario: xcodeproj not tracked
- **WHEN** `git ls-files ClaudeIsland.xcodeproj` is run
- **THEN** no files SHALL be listed

#### Scenario: gitignore includes xcodeproj
- **WHEN** `.gitignore` is inspected
- **THEN** it SHALL contain an entry for `*.xcodeproj` or `ClaudeIsland.xcodeproj/`
