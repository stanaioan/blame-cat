#!/bin/bash
# make.sh: makes the pictures for the README in docs/. It needs ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/../.."
work=.build/gifs
rm -rf "$work"; mkdir -p "$work" docs

# The app's own code without its start, as in a Release build. The version in the panel comes from the project.
version=$(sed -n 's/.*"MARKETING_VERSION": "\(.*\)".*/\1/p' Blame.xcodeproj/project.xcproj | head -1)
plutil -create xml1 "$work/Info.plist"
plutil -insert CFBundleShortVersionString -string "$version" "$work/Info.plist"
sources=(); for file in Blame/*.swift; do [ "$file" = Blame/BlameApp.swift ] || sources+=("$file"); done
xcrun swiftc -O -swift-version 6 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault \
    -enable-upcoming-feature InferIsolatedConformances -enable-upcoming-feature MemberImportVisibility -target "$(uname -m)-apple-macos14.0" \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$work/Info.plist" \
    "${sources[@]}" Tools/gifs/*.swift -o "$work/gifs"

make() {
    local raw="$work/$1" gif="docs/$1.gif"
    "$work/gifs" gif "$1" "$raw"
    ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 16x16 -i "$raw.colors" -frames:v 1 "$raw.png"
    ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s "$(cat "$raw.size")" -framerate 12 -i "$raw.rgba" -i "$raw.png" \
        -lavfi "[0][1]paletteuse=dither=none:alpha_threshold=128" -loop 0 "$gif"
    # Read back, it must be the same as what was drawn.
    /usr/bin/python3 -I Tools/gifs/corners.py "$gif"
    ffmpeg -v error -y -i "$gif" -fps_mode passthrough -f rawvideo -pix_fmt rgba "$raw.back"
    "$work/gifs" same "$raw.rgba" "$raw.back"
    rm "$raw.rgba" "$raw.back"
}
for name in hero fat small bone asleep; do make "$name" > "$work/$name.txt" 2>&1 & done
jobs=$(jobs -p) failed=0
"$work/gifs" panel docs/panel.png
for job in $jobs; do wait "$job" || failed=1; done
cat "$work"/*.txt
exit $failed
