# Capability: SPM Package Definition

## Purpose

Defines the Swift Package Manager configuration for the ClaudeIsland project, including the executable target, dependencies, platform constraints, resource bundles, and concurrency settings.

## Requirements

### Requirement: Package.swift declares executable target
The `Package.swift` file SHALL declare an `.executableTarget` named `ClaudeIsland` with its source directory set to `ClaudeIsland/` and all 60 Swift source files included.

#### Scenario: Target includes all Swift sources
- **WHEN** `swift build` is run from the project root
- **THEN** all Swift files under `ClaudeIsland/` SHALL be compiled as part of the `ClaudeIsland` executable target

### Requirement: Package.swift declares all SPM dependencies
The `Package.swift` file SHALL declare the following dependencies:
- `swift-markdown` from `https://github.com/swiftlang/swift-markdown` (0.5.0 ..< 1.0.0)
- `Sparkle` from `https://github.com/sparkle-project/Sparkle` (2.0.0 ..< 3.0.0)
- `mixpanel-swift` from `https://github.com/mixpanel/mixpanel-swift` (pinned to a specific version tag, not a branch)

#### Scenario: Dependencies resolve successfully
- **WHEN** `swift package resolve` is run from the project root
- **THEN** all three dependencies SHALL resolve without errors and be available for import

#### Scenario: Target links correct products
- **WHEN** the `ClaudeIsland` target is built
- **THEN** it SHALL link against `Markdown` from swift-markdown, `Sparkle` from Sparkle, and `Mixpanel` from mixpanel-swift

### Requirement: Package.swift specifies macOS platform
The `Package.swift` SHALL specify `.macOS(.v15)` (or equivalent minimum deployment target) as the supported platform, and Swift language version 5.

#### Scenario: Platform constraint enforced
- **WHEN** the package is resolved
- **THEN** the platform SHALL be set to macOS 15+ and the package SHALL NOT support any other platforms

### Requirement: Package.swift declares resource bundles
The `Package.swift` target SHALL declare resource processing for:
- `Resources/claude-island-state.py` (copied as-is, not compiled)
- `Info.plist` (excluded from sources but available for the assembly script)
- `Assets.xcassets` (excluded from SPM processing; compiled separately by actool)

#### Scenario: Python hook script is accessible
- **WHEN** the target is built
- **THEN** the `claude-island-state.py` file SHALL be available as a bundle resource via `Bundle.main`

#### Scenario: Asset catalog excluded from SPM compilation
- **WHEN** `swift build` is run
- **THEN** `Assets.xcassets` SHALL NOT cause a build error and SHALL be handled by the separate assembly step

### Requirement: Package.swift sets Swift concurrency settings
The `Package.swift` SHALL configure the target with Swift settings matching the current Xcode build configuration: default actor isolation set to MainActor and approachable concurrency enabled.

#### Scenario: Concurrency settings applied
- **WHEN** the target is built with `swift build`
- **THEN** the Swift compiler SHALL use `MainActor` as the default actor isolation and enable approachable concurrency via appropriate Swift settings
