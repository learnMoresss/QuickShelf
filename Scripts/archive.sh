#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."

xcodegen generate

PRODUCT_DIR="$PWD/build/Products/Release"
PRODUCT="$PRODUCT_DIR/QuickShelf.app"
STAGING="$PWD/build/dmg"
DMG="$PWD/build/QuickShelf-0.1.3.dmg"

xcodebuild -project QuickShelf.xcodeproj -scheme QuickShelf -configuration Release \
  CONFIGURATION_BUILD_DIR="$PRODUCT_DIR" build

# Embed explicit designated requirements so local builds have predictable
# identity metadata. Because these are ad-hoc builds, macOS may still ask the
# user to renew Accessibility approval after replacing the executable.
EXTENSION="$PRODUCT/Contents/PlugIns/QuickShelfFinderExtension.appex"
codesign --force --sign - \
  --requirements '=designated => identifier "com.blacktom.QuickShelf.FinderExtension"' \
  --entitlements Config/FinderExtension.entitlements "$EXTENSION"
codesign --force --sign - \
  --requirements '=designated => identifier "com.blacktom.QuickShelf"' \
  "$PRODUCT"

codesign --verify --deep --strict "$PRODUCT"
rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$PRODUCT" "$STAGING/QuickShelf.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname QuickShelf -srcfolder "$STAGING" -ov -format UDZO "$DMG"
rm -rf "$STAGING"

echo "$DMG"
