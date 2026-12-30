#!/bin/bash
# make.sh: makes a fresh build and packs it into dist/Blame-<version>.dmg. The first time it downloads dmgbuild.
set -euo pipefail
cd "$(dirname "$0")/../.."
work=.build/dmg app=dist/Blame.app
mkdir -p "$work"
if [ ! -x "$work/venv/bin/dmgbuild" ]; then
    /usr/bin/python3 -m venv "$work/venv"
    "$work/venv/bin/pip" install -q --disable-pip-version-check dmgbuild==1.6.5 ds_store==1.3.1 mac_alias==2.2.2
fi

./Tools/build.sh
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
archs=$(lipo -archs "$app/Contents/MacOS/Blame")
[[ $archs == *arm64* && $archs == *x86_64* ]] || { echo "not built for both architectures"; exit 1; }

xcrun swiftc -swift-version 6 -default-isolation MainActor -enable-upcoming-feature MemberImportVisibility -target "$(uname -m)-apple-macos14.0" \
    Blame/CatPicture.swift Blame/Verdict.swift Tools/gifs/scene.swift Tools/dmg/main.swift -o "$work/background"
"$work/background" "$work/background.png" 1
"$work/background" "$work/background@2x.png" 2
tiffutil -cathidpicheck "$work/background.png" "$work/background@2x.png" -out "$work/background.tiff" 2> /dev/null

dmg=dist/Blame-$version.dmg
rm -f "$dmg"
"$work/venv/bin/dmgbuild" --no-hidpi -s Tools/dmg/settings.py -D app="$app" -D background="$work/background.tiff" "Blame $version" "$dmg" > "$work/dmgbuild.log" 2>&1 \
    || { cat "$work/dmgbuild.log"; exit 1; }
echo "$dmg is ready"
