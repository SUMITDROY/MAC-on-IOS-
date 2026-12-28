#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../apps/macos-host"
swift build
bin=$(swift build --show-bin-path)
app="$bin/Bridge.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks"
mkdir -p "$app/Contents/Resources/node_modules"
cp ../../services/signalling/local.cjs "$app/Contents/Resources/"
ditto ../../services/signalling/node_modules/ws "$app/Contents/Resources/node_modules/ws"
cp "$bin/Bridge" "$app/Contents/MacOS/Bridge"
ditto "$bin/WebRTC.framework" "$app/Contents/Frameworks/WebRTC.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/Bridge"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.bridge.host</string>
<key>CFBundleExecutable</key><string>Bridge</string>
<key>CFBundleName</key><string>Bridge</string>
<key>CFBundleShortVersionString</key><string>0.5.0</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSCameraUseContinuityCameraDeviceType</key><true/>
<key>NSCameraUsageDescription</key><string>List cameras for your preferred device selection.</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>Connect to the phone you approve.</string>
</dict></plist>
PLIST
codesign --force --sign "${BRIDGE_SIGN_IDENTITY:--}" "$app/Contents/Frameworks/WebRTC.framework"
codesign --force --sign "${BRIDGE_SIGN_IDENTITY:--}" "$app"
codesign --verify --strict --deep "$app"
echo "$app"
