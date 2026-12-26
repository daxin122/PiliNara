#!/bin/bash
set -euo pipefail
flutter pub get
flutter build ios --release --no-codesign \
  --dart-define=KAZUMI_APPID="${KAZUMI_APPID:-}" \
  --dart-define=KAZUMI_KEY="${KAZUMI_KEY:-}"
mkdir Payload
ditto build/ios/iphoneos/Runner.app Payload/Runner.app
find Payload/Runner.app/Frameworks -type d -name '*.framework' -exec codesign --force --sign - --preserve-metadata=identifier,entitlements {} \;
zip -qry Kazumi-2.5.1-LiquidGlass-CleanGrid.ipa Payload
