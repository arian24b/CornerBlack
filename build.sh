#!/bin/bash
set -euo pipefail
version=${1:-1.0.0}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
mkdir -p build
cd build
curl -fsSL --retry 3 https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/Sparkle-2.11.1.tar.xz -o Sparkle.tar.xz
echo "d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98  Sparkle.tar.xz" | shasum -a 256 -c -
tar xf Sparkle.tar.xz
app=CornerBlack.app/Contents
mkdir -p "$app"/{MacOS,Frameworks}
ditto --arch arm64 Sparkle.framework "$app/Frameworks/Sparkle.framework"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CornerBlack</string>
<key>CFBundleIdentifier</key><string>com.arian24b.CornerBlack</string>
<key>CFBundleName</key><string>CornerBlack</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$version</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>SUFeedURL</key><string>https://github.com/arian24b/CornerBlack/releases/latest/download/appcast.xml</string>
<key>SUPublicEDKey</key><string>$(cat ../public.key)</string>
<key>SUEnableAutomaticChecks</key><false/>
</dict></plist>
PLIST
plutil -lint "$app/Info.plist"
bin="$app/MacOS/CornerBlack"
xcrun swiftc -swift-version 5 -O -target arm64-apple-macos13.0 -F . -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks ../main.swift -o "$bin"
codesign --force --deep --sign - CornerBlack.app
codesign --verify --deep --strict CornerBlack.app
test "$(lipo -archs "$bin")" = arm64
"$bin" --test
ditto -c -k --keepParent CornerBlack.app CornerBlack-arm64.zip
