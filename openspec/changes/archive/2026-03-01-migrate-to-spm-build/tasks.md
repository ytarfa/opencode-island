## 1. Create Package.swift

- [x] 1.1 Create `Package.swift` at the project root declaring the `ClaudeIsland` executable target with source directory `ClaudeIsland/`, macOS 15 platform, and Swift 5 tools version
- [x] 1.2 Add all three SPM dependencies: swift-markdown (0.5.0..<1.0.0), Sparkle (2.0.0..<3.0.0), and mixpanel-swift (pinned to a specific version tag instead of master branch)
- [x] 1.3 Configure target dependencies linking Markdown, Sparkle, and Mixpanel products
- [x] 1.4 Add resource declarations: copy `Resources/claude-island-state.py` as a process resource, exclude `Assets.xcassets` and `Info.plist` from source compilation
- [x] 1.5 Add Swift settings for default MainActor isolation and approachable concurrency
- [x] 1.6 Verify `swift package resolve` succeeds and `swift build` compiles all 60 source files without errors

## 2. Create VERSION file

- [x] 2.1 Create a `VERSION` file at the project root containing the current version (`1.2`) and build number (`3`) in a simple parseable format (e.g., `VERSION=1.2` and `BUILD=3` on separate lines)

## 3. Create app bundle assembly script

- [x] 3.1 Create `scripts/assemble-app.sh` that creates the `Claude Island.app/Contents/{MacOS,Resources,Frameworks}` directory structure
- [x] 3.2 Add binary copy step: copy the compiled binary from `.build/release/ClaudeIsland` to `Claude Island.app/Contents/MacOS/ClaudeIsland`
- [x] 3.3 Add Info.plist processing: copy `ClaudeIsland/Info.plist` to `Contents/Info.plist`, replacing `$(PRODUCT_BUNDLE_IDENTIFIER)` with `com.celestial.ClaudeIsland`, `$(CURRENT_PROJECT_VERSION)` with build number, `$(MARKETING_VERSION)` with version string from VERSION file
- [x] 3.4 Add asset catalog compilation: use `xcrun actool` to compile `ClaudeIsland/Assets.xcassets` into `Contents/Resources/` producing `Assets.car` and `AppIcon.icns`
- [x] 3.5 Add Python resource copy: copy `ClaudeIsland/Resources/claude-island-state.py` to `Contents/Resources/`
- [x] 3.6 Add Sparkle framework embedding: locate `Sparkle.framework` in `.build/artifacts/` and copy it to `Contents/Frameworks/`, updating `@rpath` as needed
- [x] 3.7 Add code signing: sign the bundle with `codesign --force --deep --sign` using Developer ID identity, `--options runtime` for hardened runtime, and `--entitlements` pointing to `ClaudeIsland/Resources/ClaudeIsland.entitlements`

## 4. Create Makefile

- [x] 4.1 Create `Makefile` at project root with targets: `build` (default, debug), `release`, `run`, `clean`, `assemble`, `help`
- [x] 4.2 `build` target: runs `swift build`
- [x] 4.3 `release` target: runs `swift build -c release`
- [x] 4.4 `assemble` target: depends on `release`, then runs `scripts/assemble-app.sh`
- [x] 4.5 `run` target: depends on `assemble`, then runs `open "build/Claude Island.app"`
- [x] 4.6 `clean` target: removes `.build/` and `build/` directories
- [x] 4.7 `help` target: prints all targets with descriptions

## 5. Update build and release scripts

- [x] 5.1 Rewrite `scripts/build.sh` to use `swift build -c release` and invoke `scripts/assemble-app.sh` instead of `xcodebuild archive`/`xcodebuild -exportArchive`, producing the same output at `build/export/Claude Island.app`
- [x] 5.2 Update `scripts/create-release.sh` to search for Sparkle tools in `.build/artifacts/sparkle/` instead of `~/Library/Developer/Xcode/DerivedData/`
- [x] 5.3 Update `scripts/create-release.sh` to read version from the `VERSION` file as a fallback (in addition to reading from the built app's Info.plist)

## 6. Remove Xcode project dependency

- [x] 6.1 Add `ClaudeIsland.xcodeproj/` to `.gitignore`
- [x] 6.2 Remove `ClaudeIsland.xcodeproj/` from git tracking with `git rm -r --cached ClaudeIsland.xcodeproj/`

## 7. Verify end-to-end

- [x] 7.1 Run `make clean && make build` and verify debug compilation succeeds
- [x] 7.2 Run `make assemble` and verify the `.app` bundle has correct structure (Info.plist, icons, resources, frameworks, binary)
- [x] 7.3 Run `make run` and verify the app launches and functions correctly
- [x] 7.4 Run `codesign --verify --deep --strict` on the assembled bundle to verify signing
