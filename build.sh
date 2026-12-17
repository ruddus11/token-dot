#!/bin/zsh
# Builds build/TokenDot.app (release, ad-hoc signed). Does not launch anything.
set -euo pipefail
cd "${0:A:h}"

# Keep build paths (home directory, user name) out of the binary: remap them in
# Swift/C debug info and drop debug symbols at link time.
SCRATCH="$PWD/.build"
FLAGS=(
  -Xswiftc -file-prefix-map -Xswiftc "$PWD=."
  -Xswiftc -debug-prefix-map -Xswiftc "$PWD=."
  -Xcc "-ffile-prefix-map=$PWD=."
  -Xlinker -S -Xlinker -x
)
swift build -c release --scratch-path "$SCRATCH" "${FLAGS[@]}"
BIN="$(swift build -c release --scratch-path "$SCRATCH" --show-bin-path)/TokenDot"

# Verify the replacement before moving the currently installed bundle.
APP="build/TokenDot-$$.app"
TARGET=build/TokenDot.app
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/TokenDot"
strip -S -x "$APP/Contents/MacOS/TokenDot"
if LC_ALL=C grep -aq -e "/Users/" "$APP/Contents/MacOS/TokenDot"; then
  echo "error: build path leaked into binary" >&2; rm -rf "$APP"; exit 1
fi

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
