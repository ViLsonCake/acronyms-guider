#!/bin/sh
# Builds Acronyms.app and installs it to /Applications.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product AcronymsApp

app=.build/Acronyms.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/AcronymsApp "$app/Contents/MacOS/Acronyms"
cp Sources/AcronymsApp/Resources/Info.plist "$app/Contents/Info.plist"
cp Sources/AcronymsApp/Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"

rm -rf /Applications/Acronyms.app
cp -R "$app" /Applications/Acronyms.app
# The build copy would otherwise show up as a second app in Spotlight.
rm -rf "$app"
echo "Installed /Applications/Acronyms.app"
