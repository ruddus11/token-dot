#!/bin/zsh
# Builds build/TokenDot.app (release, ad-hoc signed). Does not launch anything.
set -euo pipefail
cd "${0:A:h}"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/TokenDot"

# Verify the replacement before moving the currently installed bundle.
APP="build/TokenDot-$$.app"
TARGET=build/TokenDot.app
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/TokenDot"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>local.tokendot.app</string>
  <key>CFBundleName</key><string>TokenDot</string>
  <key>CFBundleDisplayName</key><string>TokenDot</string>
  <key>CFBundleExecutable</key><string>TokenDot</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>2.2</string>
  <key>CFBundleVersion</key><string>4</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
if [[ -d "$TARGET" ]]; then
  mv "$TARGET" "$HOME/.Trash/TokenDot-$(date +%Y%m%d-%H%M%S)-$$.app"
fi
mv "$APP" "$TARGET"
echo "built $(pwd)/$TARGET"
