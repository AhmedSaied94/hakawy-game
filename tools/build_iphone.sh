#!/usr/bin/env bash
# Builds the game for iPhones:  tools/build_iphone.sh
# Only a Mac with Xcode 26 or newer can do it, see codemagic.yaml. There is no Apple developer
# account yet, so the game is not signed: whoever installs it has to do that.
set -euo pipefail
cd "$(dirname "$0")/.."

out="build/ios"
app="$out/device/Build/Products/Release-iphoneos/hakawy.app"
rm -rf "$out"
mkdir -p "$out/Payload"

tools/make_xcode_project.sh "$out/xcode"
xcodebuild -quiet -project "$out/xcode/hakawy.xcodeproj" -scheme hakawy -configuration Release \
	-sdk iphoneos -destination "generic/platform=iOS" -derivedDataPath "$out/device" \
	CODE_SIGNING_ALLOWED=NO build
lipo "$app/hakawy" -verify_arch arm64
# The game itself, and not just the engine.
find "$app" -name '*.pck' -size +1M | grep .

cp -R "$app" "$out/Payload"
(cd "$out" && zip --quiet --recurse-paths --symlinks hakawy-unsigned.ipa Payload)
