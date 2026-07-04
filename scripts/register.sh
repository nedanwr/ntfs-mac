#!/usr/bin/env bash
#
# register.sh — Spike 1: build the host app + appex and register the FSKit
# module with the system so it becomes eligible for probing/mounting.
#
# FSKit modules are discovered from an installed, code-signed app bundle. The
# module must also be enabled by the user in:
#   System Settings → General → Login Items & Extensions → File System Extensions
#
# This script builds a Debug app, copies it to /Applications, nudges pluginkit,
# and prints the module's registration status.
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$REPO_ROOT/NTFSMac/NTFSMac.xcodeproj"
APPEX_ID="nedanwr.NTFSMac.NTFSExtension"
DERIVED="$REPO_ROOT/Vendor/build/xcode-derived"

echo ">> Building NTFSMac (Debug) ..."
xcodebuild -project "$PROJECT" -scheme NTFSMac -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" \
  build | tail -3

APP="$DERIVED/Build/Products/Debug/NTFSMac.app"
if [[ ! -d "$APP" ]]; then
  echo "error: build produced no app at $APP" >&2
  exit 1
fi

echo ">> Installing to /Applications ..."
rm -rf /Applications/NTFSMac.app
cp -R "$APP" /Applications/NTFSMac.app

echo ">> Registering with pluginkit (LaunchServices + pluginkit) ..."
/usr/bin/pluginkit -a /Applications/NTFSMac.app/Contents/PlugIns/NTFSExtension.appex || true

echo ""
echo "== Registration status =="
/usr/bin/pluginkit -m -v -i "$APPEX_ID" || echo "(module not yet listed — enable it in System Settings)"

echo ""
echo "== Registered FSKit modules =="
/usr/bin/pluginkit -m -p com.apple.fskit.fsmodule || true

echo ""
echo "Next: enable the extension in"
echo "  System Settings → General → Login Items & Extensions → File System Extensions"
