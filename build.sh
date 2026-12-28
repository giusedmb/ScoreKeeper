#!/bin/zsh
# Usage: ./build.sh [derived-data-folder]  — compiles for the simulator and prints only errors
cd "$(dirname "$0")"
export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}
xcodebuild -project ScoreKeeper.xcodeproj -scheme ScoreKeeper -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "${1:-/tmp/scorekeeper-dd}" CODE_SIGNING_ALLOWED=NO ARCHS=arm64 build 2>&1 | grep -E "^/.*(error|warning):|\*\* BUILD" | sort -u
