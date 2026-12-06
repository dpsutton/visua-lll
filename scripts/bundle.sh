#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

choice=A
if [ -f Tools/icon-choice ]; then
  choice=$(tr -d '[:space:]' < Tools/icon-choice)
fi

swift build -c release

mkdir -p dist/icon-candidates
for c in A B C; do
  swift Tools/MakeIcon.swift dist/icon-candidates "$c"
done
swift Tools/MakeIcon.swift dist/icon-candidates "$choice" >/dev/null

app=dist/VisuaLLL.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/VisuaLLL "$app/Contents/MacOS/VisuaLLL"
iconutil -c icns -o "$app/Contents/Resources/VisuaLLL.icns" dist/icon-candidates/VisuaLLL.iconset

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>VisuaLLL</string>
<key>CFBundleIdentifier</key><string>local.visua-lll</string>
<key>CFBundleName</key><string>visua-lll</string>
<key>CFBundleDisplayName</key><string>visua-lll</string>
<key>CFBundleIconFile</key><string>VisuaLLL</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
printf '%s\n' "$app"
