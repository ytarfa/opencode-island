#!/bin/bash
# Build Claude Island for release
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
EXPORT_PATH="$BUILD_DIR/export"

echo "=== Building Claude Island ==="
echo ""

# Clean previous builds
rm -rf "$BUILD_DIR"
mkdir -p "$EXPORT_PATH"

cd "$PROJECT_DIR"

# Build release binary with SPM
echo "Building release binary..."
swift build -c release

# Assemble the .app bundle
echo ""
echo "Assembling app bundle..."
"$SCRIPT_DIR/assemble-app.sh" release

# Copy the assembled app to the export path (for compatibility with create-release.sh)
if [ -d "$BUILD_DIR/Claude Island.app" ]; then
    cp -R "$BUILD_DIR/Claude Island.app" "$EXPORT_PATH/"
fi

echo ""
echo "=== Build Complete ==="
echo "App exported to: $EXPORT_PATH/Claude Island.app"
echo ""
echo "Next: Run ./scripts/create-release.sh to notarize and create DMG"
