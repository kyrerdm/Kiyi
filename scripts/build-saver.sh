#!/bin/bash
# Build a real ScreenSaverView bundle; do not install or change macOS preferences.
set -euo pipefail
cd "$(dirname "$0")/.."
kiyi_saver_version="${1:-2.8.1}"
kiyi_saver_build="${2:-289}"
kiyi_saver_output="$PWD/build/ScreenSaver/Kıyı Matris.saver"
mkdir -p "$kiyi_saver_output/Contents/MacOS" "$kiyi_saver_output/Contents/Resources" build/module-cache
for kiyi_saver_arch in arm64 x86_64; do
  xcrun swiftc -swift-version 5 -O -emit-library -module-name KiyiMatrisScreenSaver \
    -target "$kiyi_saver_arch-apple-macos14.0" -module-cache-path "$PWD/build/module-cache" \
    App/boringNotch/private/KiyiMatrixRenderer.swift App/boringNotch/private/KiyiMatrixSnapshot.swift \
    App/MatrisScreenSaver/MatrisScreenSaver.swift \
    -framework AppKit -framework ScreenSaver \
    -Xlinker -install_name -Xlinker @loader_path/KiyiMatrisScreenSaver \
    -o "$PWD/build/ScreenSaver/Matris-$kiyi_saver_arch"
done
lipo -create build/ScreenSaver/Matris-arm64 build/ScreenSaver/Matris-x86_64 -output "$kiyi_saver_output/Contents/MacOS/KiyiMatrisScreenSaver"
python3 - "$kiyi_saver_output" "$kiyi_saver_version" "$kiyi_saver_build" <<'PY'
import sys,plistlib
from pathlib import Path
p=Path(sys.argv[1])/'Contents/Info.plist'
p.write_bytes(plistlib.dumps({'CFBundleIdentifier':'local.kayra.adanotch.MatrisScreenSaver','CFBundleName':'Kıyı Matris','CFBundleDisplayName':'Kıyı Matris','CFBundleExecutable':'KiyiMatrisScreenSaver','CFBundlePackageType':'BNDL','CFBundleShortVersionString':sys.argv[2],'CFBundleVersion':sys.argv[3],'LSMinimumSystemVersion':'14.0','NSPrincipalClass':'KiyiMatrisScreenSaverView','NSHumanReadableCopyright':'kyrerdm · GPL-3.0; see bundled LICENSE and corresponding Kıyı source.'}))
PY
cp LICENSE "$kiyi_saver_output/Contents/Resources/LICENSE"
codesign --force --sign - "$kiyi_saver_output"
codesign --verify --strict "$kiyi_saver_output"
printf '%s\n' "$kiyi_saver_output"
