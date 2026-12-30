#!/bin/bash
# build.sh: makes a fresh Release build for Apple chips and Intel and puts Blame.app in dist/
set -euo pipefail
cd "$(dirname "$0")/.."
work=.build/release
rm -rf "$work"; mkdir -p "$work" dist

# The coverage data and the list of symbols contain paths with the name of the user, so both stay out.
# DEPLOYMENT_POSTPROCESSING removes the symbols, and also the right for debuggers that Xcode adds otherwise.
xcodebuild build -project Blame.xcodeproj -scheme Blame -configuration Release -destination generic/platform=macOS -derivedDataPath "$work" \
    ENABLE_CODE_COVERAGE=NO DEPLOYMENT_POSTPROCESSING=YES \
    > "$work/build.log" 2>&1 || { grep 'error:' "$work/build.log"; exit 1; }

rm -rf dist/Blame.app
ditto "$work/Build/Products/Release/Blame.app" dist/Blame.app
echo "dist/Blame.app is ready"
