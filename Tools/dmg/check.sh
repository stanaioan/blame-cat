#!/bin/bash
# check.sh: compares the app in the finished DMG with dist/Blame.app, looks for the name of the user, and takes a picture of the window.
# It ejects only this DMG. The picture is .build/dmg/window.png.
set -uo pipefail
cd "$(dirname "$0")/../.."
work=.build/dmg app=dist/Blame.app failed=0
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
dmg=dist/Blame-$version.dmg
check() { if "${@:2}"; then echo "ok      $1"; else echo "FAILED  $1"; failed=1; fi; }

check "the DMG is not damaged" hdiutil verify -quiet "$dmg"
line=$(hdiutil attach "$dmg" -readonly -noautoopen 2> /dev/null | grep /Volumes/) || { echo "FAILED  it can't be opened"; exit 1; }
device=${line%%[[:space:]]*} volume=/Volumes/${line#*/Volumes/}
trap 'hdiutil detach -quiet "$device" && echo "ejected $device" || echo "NOT ejected: $device"' EXIT
packed=$volume/Blame.app
echo "        $volume on $device: $(ls -A "$volume" | tr '\n' ' ')"

check "it is read-only" sh -c "mount | grep '^$device ' | grep -q read-only"
check "Applications leads to /Applications" [ "$(readlink "$volume/Applications")" = /Applications ]
check "every file of the app is the same as in the build" diff -r "$app" "$packed"
list() { (cd "$1" && find . -type f -exec stat -f '%Sp %z %m %N' {} \; | sort; cd "$1" && find . -type d -exec stat -f '%Sp %N' {} \; | sort; xattr -r . | grep -v com.apple.provenance); }
build=$PWD/$app
check "rights, sizes and dates too, and no extra attributes" [ "$(list "$build")" = "$(list "$packed")" ]
check "the signature is valid for both architectures" codesign --verify --strict --deep --all-architectures "$packed"
check "it is ad hoc, without a name" sh -c "codesign -dvv '$packed' 2>&1 | grep -q '^Signature=adhoc' && ! codesign -dvv '$packed' 2>&1 | grep -q '^Authority'"
check "Apple chips and Intel" [ "$(lipo -archs "$packed/Contents/MacOS/Blame" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ]
check "version $version (1)" [ "$(plutil -extract CFBundleShortVersionString raw "$packed/Contents/Info.plist") ($(plutil -extract CFBundleVersion raw "$packed/Contents/Info.plist"))" = "$version (1)" ]

# The DMG itself, and everything in it without the compression, also what was deleted while it was made.
rm -f "$work"/raw.*
hdiutil convert -quiet "$dmg" -format UDTO -o "$work/raw"
check "the name of the user is nowhere" /usr/bin/python3 -I Tools/dmg/names.py "$dmg" "$work/raw.cdr"
rm -f "$work/raw.cdr"

xcrun swiftc Tools/dmg/window.swift -o "$work/window"
open -g "$volume"
for _ in $(seq 20); do sleep 0.5; window=$("$work/window" "Blame $version" | head -1); [ -n "$window" ] && break; done
sleep 1.5
check "a picture of the window" screencapture -x -o "-l${window:-0}" "$work/window.png"
exit $failed
