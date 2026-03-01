# Capability: Terminal Build System

## Purpose

Defines the terminal-based build system using Make and shell scripts, replacing the Xcode-based build workflow with SPM-based commands.

## Requirements

### Requirement: Makefile provides build targets
A `Makefile` at the project root SHALL provide the following targets:
- `build` (default): Compile in debug mode via `swift build`
- `release`: Compile in release mode via `swift build -c release`
- `run`: Build and launch the assembled `.app` bundle
- `clean`: Remove `.build/` and `build/` directories
- `assemble`: Build in release mode and assemble the `.app` bundle
- `help`: Print all available targets with descriptions

#### Scenario: Debug build via make
- **WHEN** the user runs `make` or `make build` from the project root
- **THEN** the project SHALL compile in debug mode using `swift build`

#### Scenario: Release build via make
- **WHEN** the user runs `make release`
- **THEN** the project SHALL compile in release mode using `swift build -c release`

#### Scenario: Clean removes all build artifacts
- **WHEN** the user runs `make clean`
- **THEN** the `.build/` directory and `build/` directory SHALL be removed

#### Scenario: Run launches the app
- **WHEN** the user runs `make run`
- **THEN** the project SHALL build, assemble the `.app` bundle, and launch it via `open`

### Requirement: Build scripts use swift build instead of xcodebuild
The `scripts/build.sh` script SHALL be updated to use `swift build -c release` instead of `xcodebuild archive` and `xcodebuild -exportArchive`. It SHALL invoke the assembly script to produce the final `.app` bundle.

#### Scenario: Build script produces app bundle
- **WHEN** `./scripts/build.sh` is run
- **THEN** it SHALL produce a signed `Claude Island.app` at `build/export/Claude Island.app` (same output location as before)

#### Scenario: Build script does not use xcodebuild
- **WHEN** `./scripts/build.sh` is executed
- **THEN** it SHALL NOT invoke `xcodebuild` in any form

### Requirement: Release script updated for SPM build artifacts
The `scripts/create-release.sh` script SHALL locate Sparkle tools from `.build/artifacts/` (SPM's artifact directory) instead of `~/Library/Developer/Xcode/DerivedData/`.

#### Scenario: Sparkle tools found in SPM artifacts
- **WHEN** the release script looks for `sign_update` and `generate_appcast`
- **THEN** it SHALL search `.build/artifacts/sparkle/` for these tools

#### Scenario: Release script still performs all steps
- **WHEN** `./scripts/create-release.sh` is run after a build
- **THEN** it SHALL still perform notarization, DMG creation, Sparkle signing, GitHub release creation, and website update (same as current behavior)

### Requirement: Version managed in a single file
A `VERSION` file at the project root SHALL contain the version string (e.g., `1.2`) and build number, serving as the single source of truth for version information used by the assembly script when processing Info.plist.

#### Scenario: Version file drives Info.plist values
- **WHEN** the app bundle is assembled
- **THEN** the `CFBundleShortVersionString` and `CFBundleVersion` in the generated Info.plist SHALL match the values from the `VERSION` file

#### Scenario: Updating version requires editing one file
- **WHEN** a developer wants to bump the version
- **THEN** they SHALL only need to edit the `VERSION` file (not Info.plist, not Package.swift, not build scripts)
