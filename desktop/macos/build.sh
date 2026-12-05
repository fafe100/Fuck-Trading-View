#!/usr/bin/env bash
# Build the Mac app: dist-mac/Fuck-Trading-View.app
# Needs only the Xcode Command Line Tools (swiftc, sips, iconutil, codesign).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HERE="$ROOT/desktop/macos"
OUT="$ROOT/dist-mac"
APP="$OUT/Fuck-Trading-View.app"
EXE="FuckTradingView"
VERSION="$(node -p "require('$ROOT/package.json').version")"

cd "$ROOT"

echo "→ Building web app"
BASE_PATH=/ npm run build

echo "→ Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
sed "s/__VERSION__/$VERSION/g" "$HERE/Info.plist" > "$APP/Contents/Info.plist"
cp -R "$ROOT/dist" "$APP/Contents/Resources/web"

echo "→ Compiling native shell (arm64 + x86_64)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos12.0" \
    -o "$TMP/$EXE-$arch" "$HERE/main.swift"
done
lipo -create -output "$APP/Contents/MacOS/$EXE" "$TMP/$EXE-arm64" "$TMP/$EXE-x86_64"

echo "→ Making icon"
ICONSET="$TMP/AppIcon.iconset"
mkdir -p "$ICONSET"
SRC="$ROOT/public/icons/icon-512x512.png"
for size in 16 32 128 256 512; do
  sips -z $size $size "$SRC" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z $double $double "$SRC" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "→ Signing (ad hoc, for this Mac)"
codesign --force --deep --sign - "$APP"

echo "✓ Built $APP"
