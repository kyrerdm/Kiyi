#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
kiyi_saver_app="$1"
kiyi_saver_entitlements="$(mktemp -t kiyi-saver-entitlements)"
trap 'rm -f "$kiyi_saver_entitlements"' EXIT
codesign -d --entitlements :- "$kiyi_saver_app" > "$kiyi_saver_entitlements" 2>/dev/null
kiyi_saver_version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$kiyi_saver_app/Contents/Info.plist")
kiyi_saver_build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$kiyi_saver_app/Contents/Info.plist")
bash scripts/build-saver.sh "$kiyi_saver_version" "$kiyi_saver_build"
ditto "build/ScreenSaver/Kıyı Matris.saver" "$kiyi_saver_app/Contents/Resources/Kıyı Matris.saver"
codesign --force --sign - --preserve-metadata=entitlements,requirements,flags "$kiyi_saver_app"
python3 - "$kiyi_saver_app" "$kiyi_saver_entitlements" <<'PY_CHECK'
import sys,plistlib,subprocess
before=plistlib.load(open(sys.argv[2],'rb'))
after=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',sys.argv[1]],stderr=subprocess.DEVNULL))
assert before==after, 'Embedding must preserve all entitlements'
PY_CHECK
codesign --verify --deep --strict "$kiyi_saver_app"
