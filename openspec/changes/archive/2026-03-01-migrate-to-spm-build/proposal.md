## Why

The project currently depends entirely on Xcode for building, dependency resolution, and project configuration. This locks developers into using Xcode as their IDE and prevents building from the terminal with standard Swift tooling. Migrating to a standalone `Package.swift` as the source of truth enables building with `swift build`, editing with any text editor, and removes the opaque `.xcodeproj` as the project definition.

## What Changes

- **BREAKING**: Remove `ClaudeIsland.xcodeproj` as the project definition; replace with `Package.swift`
- Create a `Package.swift` that declares the macOS application target, all three SPM dependencies (swift-markdown, Sparkle, mixpanel-swift), and resource bundles (assets, Info.plist, entitlements, Python hook script)
- Update build scripts (`scripts/build.sh`, `scripts/create-release.sh`) to use `swift build` instead of `xcodebuild archive`/`xcodebuild -exportArchive`
- Add a `Makefile` with targets for common operations: `build`, `run`, `clean`, `release`, `archive`
- Handle asset catalog compilation outside Xcode (either via `actool` CLI or by converting app icons to a simpler bundling approach)
- Ensure code signing, entitlements, and hardened runtime work via command-line tooling
- Ensure the `.app` bundle structure is correctly assembled (Info.plist, icons, Python resource, Sparkle framework)

## Capabilities

### New Capabilities
- `spm-package-definition`: Package.swift manifest defining the macOS app target, dependencies, and build configuration
- `terminal-build-system`: Makefile and updated shell scripts for building, running, signing, and releasing the app entirely from the terminal
- `app-bundle-assembly`: Scripts and configuration to assemble a proper macOS .app bundle from `swift build` output, including Info.plist, icons, resources, entitlements, and code signing

### Modified Capabilities

## Impact

- **Build system**: Entire build pipeline changes from `xcodebuild` to `swift build` + shell scripts
- **Dependencies**: Same three packages (swift-markdown, Sparkle, mixpanel-swift) but resolved via `Package.swift` instead of `.xcodeproj` references
- **Code signing**: Must be handled explicitly via `codesign` CLI instead of Xcode's automatic signing
- **Asset compilation**: App icon asset catalog must be compiled via `actool` CLI or replaced with direct icon file bundling
- **Developer workflow**: Developers can now use any editor; `xcode-select` and Xcode.app command-line tools are still needed for the Swift compiler, SDKs, and `codesign`, but Xcode IDE is no longer required
- **CI/CD**: Build scripts become simpler and more portable (no Xcode scheme/workspace references)
- **Source files**: No Swift source code changes expected; this is purely a build infrastructure change
