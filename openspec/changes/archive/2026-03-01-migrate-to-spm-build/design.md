## Context

Claude Island is a macOS menu bar application (SwiftUI + AppKit) currently built entirely through Xcode. The project definition lives in `ClaudeIsland.xcodeproj/project.pbxproj`, which is an opaque binary-like file that cannot be meaningfully edited outside Xcode. Three SPM dependencies (swift-markdown, Sparkle, mixpanel-swift) are declared inside the `.xcodeproj` via Xcode's integrated SPM support. Build and release scripts (`scripts/build.sh`, `scripts/create-release.sh`) use `xcodebuild` commands. The app requires code signing, hardened runtime, notarization, and correct `.app` bundle assembly including Info.plist, entitlements, asset catalog icons, and a bundled Python script resource.

The project has 60 Swift source files, no storyboards/XIBs, no test targets, and no Objective-C -- all factors that simplify migration.

## Goals / Non-Goals

**Goals:**
- Replace `.xcodeproj` with `Package.swift` as the single source of truth for project structure, dependencies, and build configuration
- Enable building from the terminal with `swift build` (and a thin wrapper for app bundle assembly)
- Enable editing with any text editor -- no Xcode IDE required
- Provide a `Makefile` with ergonomic targets for build, run, clean, and release workflows
- Maintain all current functionality: code signing, hardened runtime, notarization, Sparkle auto-updates, DMG creation, GitHub releases
- Keep the `.xcodeproj` initially (as a generated/optional file) so developers who prefer Xcode can still open it via `swift package generate-xcodeproj` or by opening `Package.swift` directly in Xcode

**Non-Goals:**
- Rewriting any Swift source code (this is purely a build infrastructure change)
- Removing Sparkle or changing the auto-update mechanism
- Supporting platforms other than macOS
- Setting up a CI/CD pipeline (out of scope, but this migration makes it easier)
- Eliminating the need for Xcode Command Line Tools (the Swift compiler, SDKs, `codesign`, `actool`, and `xcrun` still come from Apple's toolchain)

## Decisions

### 1. Use `Package.swift` with an executable target (not a library)

**Decision**: Define a `.executableTarget` in Package.swift with the app's Swift sources.

**Rationale**: SPM supports executable targets that produce binaries. While SPM doesn't natively produce `.app` bundles, the binary output can be wrapped into a bundle by a shell script. This is simpler than maintaining a separate build system (like CMake) and keeps the project in pure Swift tooling.

**Alternatives considered**:
- **CMake with Swift support**: More powerful but adds a non-Swift dependency and learning curve
- **Tuist**: Generates Xcode projects from Swift manifests, but still depends on Xcode for building -- doesn't achieve the goal
- **Bazel**: Overkill for a single-target macOS app

### 2. Post-build script for .app bundle assembly

**Decision**: Create a `scripts/assemble-app.sh` script that takes the `swift build` output binary and assembles a proper macOS `.app` bundle with all required resources.

**Rationale**: SPM doesn't know how to create `.app` bundles. The assembly is mechanical: create the directory structure, copy the binary, copy Info.plist, compile the asset catalog with `actool`, copy resources, and sign. A shell script is transparent and debuggable.

The bundle structure:
```
Claude Island.app/
  Contents/
    MacOS/ClaudeIsland          (binary from swift build)
    Info.plist                   (processed -- variables replaced with actual values)
    Resources/
      AppIcon.icns               (compiled from .xcassets via actool)
      claude-island-state.py     (Python hook script)
      Assets.car                 (compiled asset catalog)
    Frameworks/
      Sparkle.framework/         (copied from SPM build artifacts)
```

### 3. Resolve Info.plist variable substitution at build time

**Decision**: Create a concrete `Info.plist` with hardcoded values instead of Xcode build-setting variables like `$(PRODUCT_BUNDLE_IDENTIFIER)`. Store version numbers in a single `version.xcconfig`-style file or directly in the build/assemble script, and use `sed` or `PlistBuddy` to inject them during assembly.

**Rationale**: The current Info.plist uses `$(PRODUCT_BUNDLE_IDENTIFIER)`, `$(CURRENT_PROJECT_VERSION)`, and `$(MARKETING_VERSION)` which are Xcode build settings. Outside Xcode, these need explicit values. A simple template approach (`sed` substitution) is transparent and requires no additional tooling.

### 4. Use `actool` CLI for asset catalog compilation

**Decision**: Compile `Assets.xcassets` using `xcrun actool` during the bundle assembly step.

**Rationale**: `actool` is part of the Xcode Command Line Tools and is the standard way to compile `.xcassets` outside Xcode. It produces `Assets.car` and `AppIcon.icns`. This avoids converting the asset catalog to loose files and keeps the existing icon workflow intact.

**Alternative considered**: Manually converting PNGs to `.icns` using `iconutil` and skipping the asset catalog entirely. This works but loses the structured asset management and would require maintaining two icon workflows.

### 5. Makefile as the developer-facing interface

**Decision**: Provide a `Makefile` with targets: `build` (debug), `release`, `run`, `clean`, `assemble`, `sign`, `notarize`, `dmg`, `release-full`.

**Rationale**: `make` is universally available, self-documenting (via `make help`), and handles dependencies between steps. It's the standard terminal-first build interface for projects that need more than a single command.

### 6. Handle Sparkle framework embedding

**Decision**: After `swift build`, locate the Sparkle.framework in SPM's build artifacts (`.build/artifacts/`) and copy it into the `.app` bundle's `Frameworks/` directory. Update `@rpath` settings as needed.

**Rationale**: Sparkle distributes as an XCFramework via SPM. When SPM resolves it, the framework binary ends up in `.build/artifacts/sparkle/`. The binary needs to be in the app bundle for runtime loading. The release script already expects to find Sparkle tools in a similar artifacts directory -- this just changes the path from DerivedData to `.build/`.

### 7. Keep .xcodeproj in .gitignore (optional Xcode use)

**Decision**: Remove the existing `ClaudeIsland.xcodeproj` from version control and add it to `.gitignore`. Developers who want Xcode can open `Package.swift` directly (Xcode supports this natively) or generate a project with `swift package generate-xcodeproj`.

**Rationale**: The `.xcodeproj` becomes a derived artifact, not a source of truth. This avoids merge conflicts from `.pbxproj` changes and makes the transition clean. Xcode can open SPM packages directly since Xcode 11.

## Risks / Trade-offs

**[SPM executable vs. app bundle mismatch]** SPM doesn't natively produce `.app` bundles, requiring a custom assembly script.
-> Mitigation: The assembly script is straightforward (directory creation, file copying, code signing) and can be validated by checking the bundle structure. This pattern is used by other SPM-based macOS apps.

**[Sparkle XCFramework compatibility]** Sparkle distributes as an XCFramework with binary artifacts. SPM binary dependencies can be finicky outside Xcode.
-> Mitigation: Sparkle explicitly supports SPM. The `.build/artifacts/` directory will contain the framework. If issues arise, we can vendor the Sparkle framework directly.

**[Asset catalog compilation dependency]** `actool` requires Xcode Command Line Tools, which means `xcode-select` must still point to a valid Xcode installation (or standalone CLT).
-> Mitigation: This is already a requirement for `swift build` itself. The dependency on Apple's toolchain cannot be fully eliminated for macOS app development.

**[Info.plist variable substitution]** Moving from Xcode-managed variables to manual substitution introduces a risk of version numbers getting out of sync.
-> Mitigation: Store version in a single file (`VERSION` or similar) and have the assembly script read from it. Single source of truth.

**[Code signing in CI]** Without Xcode's automatic signing, code signing requires explicit certificate and identity management.
-> Mitigation: `codesign` CLI with `--sign "Developer ID Application: ..."` is well-documented. The existing team ID (`2DKS5U9LV4`) and automatic signing can be replicated with explicit identity specification.

**[Mixpanel branch dependency]** Mixpanel is currently pinned to `master` branch, which may behave differently in standalone SPM resolution vs. Xcode's SPM integration.
-> Mitigation: Pin to a specific version tag instead of a branch for reproducible builds.
