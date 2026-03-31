#!/bin/bash

# NoteMe Build Script
# Usage: ./build.sh && open build/NoteMe.app

set -e

APP_NAME="NoteMe"
BUILD_DIR="build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SOURCE_DIR="NoteMe"

echo "🔨 Building $APP_NAME..."

# Clean and create build directory structure
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

# Create Info.plist
cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleExecutable</key>
	<string>NoteMe</string>
	<key>CFBundleIconFile</key>
	<string></string>
	<key>CFBundleIdentifier</key>
	<string>com.noteme.app</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>Note Me</string>
	<key>CFBundleDisplayName</key>
	<string>Note Me</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.productivity</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>NSHumanReadableCopyright</key>
	<string>Copyright © 2026. All rights reserved.</string>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
EOF

# Compile Swift files
swiftc -o "$MACOS_DIR/$APP_NAME" \
  -target arm64-apple-macosx13.0 \
  -sdk $(xcrun --show-sdk-path) \
  -parse-as-library \
  -O \
  -framework SwiftUI \
  -framework AppKit \
  -framework Combine \
  "$SOURCE_DIR/NoteMeApp.swift" \
  "$SOURCE_DIR/ContentView.swift" \
  "$SOURCE_DIR/ThemeManager.swift" \
  "$SOURCE_DIR/NoteManager.swift" \
  "$SOURCE_DIR/NotesLibrary.swift"

echo "✅ Build successful: $APP_BUNDLE"
