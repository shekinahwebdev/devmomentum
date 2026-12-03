#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

configuration="${1:-release}"
swift build -c "$configuration" --product DevMomentum

binary=".build/${configuration}/DevMomentum"
app="build/DevMomentum.app"
logo_source="Resources/Branding/Source/DevMomentumLogo-source.jpg"
icon_source="Resources/Branding/Source/DevMomentumIcon-source.jpg"
if [[ ! -f Resources/AppIcon.icns || "$logo_source" -nt Resources/AppIcon.icns || "$icon_source" -nt Resources/AppIcon.icns || scripts/prepare-branding.swift -nt Resources/AppIcon.icns ]]; then
  swift scripts/prepare-branding.swift "$PWD" "$logo_source" "$icon_source"
fi
sound_dir="Resources/Sounds"
if [[ ! -f "$sound_dir/focus-start.caf" || scripts/prepare-sounds.swift -nt "$sound_dir/focus-start.caf" ]]; then
  swift scripts/prepare-sounds.swift "$PWD"
  for wav in "$sound_dir"/*.wav; do
    [[ -f "$wav" ]] || continue
    afconvert "$wav" "${wav%.wav}.caf" -d LEI16 -f caff
  done
fi
sound_dir="Resources/Sounds"
if [[ ! -f "$sound_dir/focus-start.caf" || Scripts/prepare-sounds.swift -nt "$sound_dir/focus-start.caf" ]]; then
  swift Scripts/prepare-sounds.swift "$PWD"
  for wav in "$sound_dir"/*.wav; do
    [[ -f "$wav" ]] || continue
    afconvert "$wav" "${wav%.wav}.caf" -d LEI16 -f caff
  done
fi
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/DevMomentum"
if [[ ! -f Resources/AppIcon.icns ]]; then
  echo "Resources/AppIcon.icns is missing. Run scripts/prepare-branding.swift before packaging." >&2
  exit 1
fi
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
mkdir -p "$app/Contents/Resources/Branding"
cp Resources/Branding/*.png "$app/Contents/Resources/Branding/"
mkdir -p "$app/Contents/Resources/Sounds"
cp "$sound_dir"/*.caf "$app/Contents/Resources/Sounds/" 2>/dev/null || true
cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>DevMomentum</string>
  <key>CFBundleIdentifier</key>
  <string>com.devmomentum.DevMomentum</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>DevMomentum</string>
  <key>CFBundleDisplayName</key>
  <string>DevMomentum</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.3.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticTermination</key>
  <false/>
  <key>NSSupportsSuddenTermination</key>
  <false/>
</dict>
</plist>
EOF
codesign --force --sign - "$app"
echo "Built $app"
if [[ "${2:-}" != "--no-open" ]]; then
  open "$app"
fi
