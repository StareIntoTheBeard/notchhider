#!/bin/bash
# Builds NotchHider.app (with its NotchShim helper) next to this script.
# Needs Xcode command line tools (xcode-select --install).
set -e
cd "$(dirname "$0")"
APP=NotchHider.app
SHIM="$APP/Contents/Helpers/NotchShim.app"
pkill -x NotchHider 2>/dev/null || true
pkill -x NotchShim 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$SHIM/Contents/MacOS"

swiftc -O NotchHider.swift -o "$APP/Contents/MacOS/NotchHider"
swiftc -O NotchShim.swift -o "$SHIM/Contents/MacOS/NotchShim"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>NotchHider</string>
<key>CFBundleIdentifier</key><string>com.subatomic.notchhider</string>
<key>CFBundleName</key><string>NotchHider</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
EOF

cat > "$SHIM/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>NotchShim</string>
<key>CFBundleIdentifier</key><string>com.subatomic.notchshim</string>
<key>CFBundleName</key><string>NotchShim</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSPrefersDisplaySafeAreaCompatibilityMode</key><true/>
</dict></plist>
EOF

codesign --force --sign - "$SHIM"
codesign --force --sign - "$APP"
echo "Built $APP"
open "$APP"
