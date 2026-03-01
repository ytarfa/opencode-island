# Delta Spec: SPM Package Definition

References: `openspec/specs/spm-package-definition/spec.md`

## MODIFIED Requirements

### Requirement: Package.swift declares all SPM dependencies

The `Package.swift` file SHALL declare the following dependencies:
- `swift-markdown` from `https://github.com/swiftlang/swift-markdown` (0.5.0 ..< 1.0.0)
- `Sparkle` from `https://github.com/sparkle-project/Sparkle` (2.0.0 ..< 3.0.0)
- `mixpanel-swift` from `https://github.com/mixpanel/mixpanel-swift` (pinned to a specific version tag, not a branch)

No new package dependencies are added. The sqlite3 C library is provided by the macOS
system SDK and does not require an SPM package dependency.

#### Scenario: Dependencies resolve successfully

- **WHEN** `swift package resolve` is run from the project root
- **THEN** all three dependencies SHALL resolve without errors and be available for import

#### Scenario: Target links correct products

- **WHEN** the `ClaudeIsland` target is built
- **THEN** it SHALL link against `Markdown` from swift-markdown, `Sparkle` from Sparkle,
  and `Mixpanel` from mixpanel-swift

## ADDED Requirements

### Requirement: Package.swift declares sqlite3 linker setting

The `ClaudeIsland` executable target SHALL include a `linkerSettings` entry that links
the system sqlite3 library using `.linkedLibrary("sqlite3")`.

#### Scenario: sqlite3 available for import

- **WHEN** `swift build` is run
- **THEN** the `SQLite3` module SHALL be importable via `import SQLite3` in any Swift
  source file within the target

#### Scenario: Linker resolves sqlite3

- **WHEN** the target is linked
- **THEN** the linker SHALL resolve sqlite3 symbols from the macOS system SDK without
  errors
