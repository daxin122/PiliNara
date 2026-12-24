#!/bin/bash
# Standalone build. Uses a disposable checkout, Flutter SDK and Pub cache.
set -euo pipefail
[[ $(uname -s) == Darwin ]] || { echo "Requires macOS with Xcode 26 and CocoaPods."; exit 1; }
for cmd in git pod python3 xcodebuild; do
  command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }
done
xcodebuild -version
[[ $(xcrun --sdk iphoneos --show-sdk-version | cut -d. -f1) -ge 26 ]] || exit 1
out=${IPA_OUT:-"$HOME/Downloads"}
mkdir -p "$out"
out=$(cd "$out" && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export PUB_CACHE="$temp/cache"
export FLUTTER_ROOT="$temp/flutter"
export PATH="$FLUTTER_ROOT/bin:$PATH"
git clone --branch liquid-glass-ipa https://github.com/daxin122/PiliNara.git "$temp/app"
cd "$temp/app"
git checkout --detach 1506e7695b2833eaef74f91e88fb415f7c7676af
git clone --depth=1 --branch 3.47.9 https://github.com/flutter/flutter.git "$FLUTTER_ROOT"
flutter precache --ios
build=$(git rev-list --count HEAD)
version=$(awk '/^version:/{print $2}' pubspec.yaml | cut -d+ -f1)
printf '{"pili.name":"%s","pili.code":%s,"pili.hash":"%s","pili.time":%s}\n' "$version" "$build" "$(git rev-parse HEAD)" "$(date +%s)" >pili_release.json
patchdir="$PWD/lib/scripts"
git apply "$patchdir/bottom_sheet_ios_piliplus.patch"
git apply "$patchdir/geetest_ios.patch"
for p in modal_barrier text_selection mouse_cursor image_anim layout_builder navigation_drawer popup_menu fab null_safety_for_selectable_region selectable_region editable_text text_field scroll_position scrollable scrollable_gesture draggable_scrollable_sheet scaffold text text_painter sliver refresh_indicator double_tap_gesture media_query scroll_view bottom_sheet_ios_flutter navigator; do
  git -C "$FLUTTER_ROOT" apply "$patchdir/$p.patch"
done
flutter pub get
package_dir() {
  python3 - "$1" <<'PY'
import json,sys,urllib.parse
with open('.dart_tool/package_config.json') as f:
    uri=next(p['rootUri'] for p in json.load(f)['packages'] if p['name']==sys.argv[1])
assert uri.startswith('file:///')
print(urllib.parse.unquote(urllib.parse.urlparse(uri).path))
PY
}
material=$(package_dir material_ui)
for p in modal_barrier_material navigation_drawer popup_menu fab text_field scaffold refresh_indicator tabs bottom_sheet_ios_flutter_material; do
  git -C "$material" apply "$patchdir/material/$p.patch"
done
git -C "$(package_dir cupertino_ui)" apply "$patchdir/cupertino/bottom_sheet_ios_flutter.patch"
flutter build ios --release --no-codesign --build-number="$build" --dart-define-from-file=pili_release.json --no-pub
mkdir Payload
ditto build/ios/iphoneos/Runner.app Payload/Runner.app
app=Payload/Runner.app
find "$app/Frameworks" -type d -name '*.framework' -exec codesign --force --sign - --preserve-metadata=identifier,entitlements {} \;
xcrun lipo "$app/Runner" -verify_arch arm64
test -s "$app/Frameworks/App.framework/App"
LC_ALL=C grep -aq 'liquid_glass/tab_bar' "$app/Runner"
plutil -lint "$app/Info.plist"
ipa="PiliNara-LiquidGlass-$version-$(date +%Y%m%d%H%M%S).ipa"
zip -qry "$ipa" Payload
unzip -tq "$ipa"
mv "$ipa" "$out/"
echo "$out/$ipa"
