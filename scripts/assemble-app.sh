#!/bin/bash
# Assemble a macOS .app bundle from swift build output
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="Claude Island"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"

# Configuration (default to release)
CONFIGURATION="${1:-release}"
SWIFT_BUILD_DIR="$PROJECT_DIR/.build/$CONFIGURATION"
BINARY_NAME="ClaudeIsland"

# Read version from VERSION file
VERSION_FILE="$PROJECT_DIR/VERSION"
if [ ! -f "$VERSION_FILE" ]; then
    echo "ERROR: VERSION file not found at $VERSION_FILE"
    exit 1
fi
source "$VERSION_FILE"
MARKETING_VERSION="${VERSION}"
BUILD_NUMBER="${BUILD}"

echo "=== Assembling $APP_NAME.app ==="
echo "Configuration: $CONFIGURATION"
echo "Version: $MARKETING_VERSION (build $BUILD_NUMBER)"
echo ""

# Check that the binary exists
if [ ! -f "$SWIFT_BUILD_DIR/$BINARY_NAME" ]; then
    echo "ERROR: Binary not found at $SWIFT_BUILD_DIR/$BINARY_NAME"
    echo "Run 'swift build -c $CONFIGURATION' first"
    exit 1
fi

# ============================================
# Step 1: Create bundle directory structure
# ============================================
echo "Creating bundle structure..."
rm -rf "$APP_BUNDLE"
mkdir -p "$CONTENTS/MacOS"
mkdir -p "$CONTENTS/Resources"
mkdir -p "$CONTENTS/Frameworks"

# ============================================
# Step 2: Copy binary
# ============================================
echo "Copying binary..."
cp "$SWIFT_BUILD_DIR/$BINARY_NAME" "$CONTENTS/MacOS/$BINARY_NAME"

# ============================================
# Step 3: Process Info.plist
# ============================================
echo "Processing Info.plist..."
cp "$PROJECT_DIR/ClaudeIsland/Info.plist" "$CONTENTS/Info.plist"

# Replace Xcode build-setting variables with actual values
sed -i '' "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/com.celestial.ClaudeIsland/g" "$CONTENTS/Info.plist"
sed -i '' "s/\$(CURRENT_PROJECT_VERSION)/$BUILD_NUMBER/g" "$CONTENTS/Info.plist"
sed -i '' "s/\$(MARKETING_VERSION)/$MARKETING_VERSION/g" "$CONTENTS/Info.plist"

# Add required keys that Xcode normally injects
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string $BINARY_NAME" "$CONTENTS/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Set :CFBundleExecutable $BINARY_NAME" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundlePackageType string APPL" "$CONTENTS/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Set :CFBundlePackageType APPL" "$CONTENTS/Info.plist"

# Verify no unresolved variables remain
if grep -q '$(' "$CONTENTS/Info.plist"; then
    echo "WARNING: Unresolved variables found in Info.plist:"
    grep '$(' "$CONTENTS/Info.plist"
fi

# ============================================
# Step 4: Compile asset catalog
# ============================================
echo "Compiling asset catalog..."
XCASSETS="$PROJECT_DIR/ClaudeIsland/Assets.xcassets"
if [ -d "$XCASSETS" ]; then
    xcrun actool "$XCASSETS" \
        --compile "$CONTENTS/Resources" \
        --platform macosx \
        --minimum-deployment-target 15.0 \
        --app-icon AppIcon \
        --output-partial-info-plist "$BUILD_DIR/assetcatalog_generated_info.plist" \
        2>/dev/null

    # Merge asset catalog generated info into Info.plist if it exists
    if [ -f "$BUILD_DIR/assetcatalog_generated_info.plist" ]; then
        # Extract CFBundleIconFile and CFBundleIconName if present
        ICON_FILE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIconFile" "$BUILD_DIR/assetcatalog_generated_info.plist" 2>/dev/null || true)
        ICON_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIconName" "$BUILD_DIR/assetcatalog_generated_info.plist" 2>/dev/null || true)
        if [ -n "$ICON_FILE" ]; then
            /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string $ICON_FILE" "$CONTENTS/Info.plist" 2>/dev/null || \
                /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile $ICON_FILE" "$CONTENTS/Info.plist"
        fi
        if [ -n "$ICON_NAME" ]; then
            /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string $ICON_NAME" "$CONTENTS/Info.plist" 2>/dev/null || \
                /usr/libexec/PlistBuddy -c "Set :CFBundleIconName $ICON_NAME" "$CONTENTS/Info.plist"
        fi
    fi
else
    echo "WARNING: Asset catalog not found at $XCASSETS"
fi

# ============================================
# Step 5: Copy Python resource
# ============================================
echo "Copying resources..."
PYTHON_SCRIPT="$PROJECT_DIR/ClaudeIsland/Resources/claude-island-state.py"
if [ -f "$PYTHON_SCRIPT" ]; then
    cp "$PYTHON_SCRIPT" "$CONTENTS/Resources/"
else
    echo "WARNING: Python hook script not found at $PYTHON_SCRIPT"
fi

# ============================================
# Step 6: Embed Sparkle framework
# ============================================
echo "Embedding Sparkle framework..."
SPARKLE_FRAMEWORK=""

# Search in SPM build artifacts
POSSIBLE_SPARKLE_PATHS=(
    "$PROJECT_DIR/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
    "$PROJECT_DIR/.build/artifacts/sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
)

for path in "${POSSIBLE_SPARKLE_PATHS[@]}"; do
    if [ -d "$path" ]; then
        SPARKLE_FRAMEWORK="$path"
        break
    fi
done

if [ -n "$SPARKLE_FRAMEWORK" ]; then
    cp -R "$SPARKLE_FRAMEWORK" "$CONTENTS/Frameworks/"

    # Update the binary's rpath to find Sparkle in Frameworks/
    install_name_tool -add_rpath "@executable_path/../Frameworks" "$CONTENTS/MacOS/$BINARY_NAME" 2>/dev/null || true
else
    echo "WARNING: Sparkle.framework not found in .build/artifacts/"
    echo "Sparkle auto-updates will not work."
fi

# ============================================
# Step 7: Code signing
# ============================================
echo "Signing app bundle..."

# Allow overriding signing identity via environment variable
SIGNING_IDENTITY="${CODESIGN_IDENTITY:-}"

if [ -z "$SIGNING_IDENTITY" ]; then
    # Try to find a Developer ID Application certificate
    SIGNING_IDENTITY=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | awk -F'"' '{print $2}')
fi

if [ -z "$SIGNING_IDENTITY" ]; then
    echo "WARNING: No Developer ID Application certificate found."
    echo "Signing with ad-hoc identity (app will not pass Gatekeeper)."
    echo "Set CODESIGN_IDENTITY env var to override."
    SIGNING_IDENTITY="-"
fi

ENTITLEMENTS="$PROJECT_DIR/ClaudeIsland/Resources/ClaudeIsland.entitlements"

# For ad-hoc signing, we need to disable library validation since the main
# binary and embedded frameworks won't share a real team identity.
if [ "$SIGNING_IDENTITY" = "-" ]; then
    ENTITLEMENTS="$BUILD_DIR/adhoc-entitlements.plist"
    cp "$PROJECT_DIR/ClaudeIsland/Resources/ClaudeIsland.entitlements" "$ENTITLEMENTS"
    /usr/libexec/PlistBuddy -c "Add :com.apple.security.cs.disable-library-validation bool true" "$ENTITLEMENTS" 2>/dev/null || true
fi

# Sign frameworks first (inside-out), then the app.
# Sparkle has nested code that must all share the same signing identity.
if [ -d "$CONTENTS/Frameworks/Sparkle.framework" ]; then
    # Sign XPC services first
    for xpc in "$CONTENTS/Frameworks/Sparkle.framework/Versions/B/XPCServices"/*.xpc; do
        [ -d "$xpc" ] && codesign --force --sign "$SIGNING_IDENTITY" --options runtime "$xpc"
    done
    # Sign nested apps
    for app in "$CONTENTS/Frameworks/Sparkle.framework/Versions/B"/*.app; do
        [ -d "$app" ] && codesign --force --sign "$SIGNING_IDENTITY" --options runtime "$app"
    done
    # Sign the Autoupdate executable
    if [ -f "$CONTENTS/Frameworks/Sparkle.framework/Versions/B/Autoupdate" ]; then
        codesign --force --sign "$SIGNING_IDENTITY" --options runtime \
            "$CONTENTS/Frameworks/Sparkle.framework/Versions/B/Autoupdate"
    fi
    # Sign the framework itself
    codesign --force --sign "$SIGNING_IDENTITY" --options runtime \
        "$CONTENTS/Frameworks/Sparkle.framework"
fi

codesign --force --sign "$SIGNING_IDENTITY" \
    --options runtime \
    --entitlements "$ENTITLEMENTS" \
    "$APP_BUNDLE"

echo ""
echo "=== Assembly Complete ==="
echo "App bundle: $APP_BUNDLE"

# Verify the bundle
echo ""
echo "Verifying..."
if codesign --verify --deep --strict "$APP_BUNDLE" 2>/dev/null; then
    echo "Code signature: VALID"
else
    echo "Code signature: INVALID (this is expected with ad-hoc signing)"
fi

echo ""
echo "Bundle contents:"
ls -la "$CONTENTS/MacOS/"
ls -la "$CONTENTS/Resources/" 2>/dev/null || true
ls -la "$CONTENTS/Frameworks/" 2>/dev/null || true
