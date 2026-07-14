#!/bin/bash
# Snapin.app을 Release로 빌드해 드래그 설치형 DMG로 패키징한다.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodebuild -project post-it.xcodeproj -scheme post-it \
    -configuration Release -derivedDataPath build build

APP=build/Build/Products/Release/Snapin.app
STAGE=build/dmg-stage
DMG=build/Snapin.dmg

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "Snapin" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"
echo "Created: $DMG"
