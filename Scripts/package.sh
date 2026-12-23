#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
xcodebuild -scheme Liquid -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build/device CODE_SIGNING_ALLOWED=NO build
cd build
mkdir -p Payload
rm -rf Payload/Liquid.app
ditto device/Build/Products/Release-iphoneos/Liquid.app Payload/Liquid.app
app=Payload/Liquid.app
plutil -lint "$app/Info.plist"
test -s "$app/default.metallib"
test -s "$app/Assets.car"
xcrun lipo -verify_arch arm64 "$app/Liquid"
rm -f Liquid-unsigned.ipa
ditto -c -k --keepParent Payload Liquid-unsigned.ipa
unzip -tq Liquid-unsigned.ipa
shasum -a 256 Liquid-unsigned.ipa > SHA256SUMS
