#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DERIVED="${DERIVED:-/tmp/fuyue-dd}"
DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 18 Pro}"
SIMULATOR="${SIMULATOR:-iPhone 18 Pro}"
SCHEME="${SCHEME:-Fuyue}"
RUN_UI_TESTS="${RUN_UI_TESTS:-0}"

xcodegen generate >/dev/null

xcodebuild \
  -project Fuyue.xcodeproj \
  -scheme "$SCHEME" \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  build

TEST_ONLY="FuyueTests"
if [[ "$RUN_UI_TESTS" == "1" ]]; then
  TEST_ONLY="FuyueTests,FuyueUITests"
fi

xcodebuild \
  -project Fuyue.xcodeproj \
  -scheme "$SCHEME" \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  -only-testing:"$TEST_ONLY" \
  test

APP_PATH="$DERIVED/Build/Products/Debug-iphonesimulator/Fuyue.app"
if [[ -d "$APP_PATH" ]]; then
  xcrun simctl boot "$SIMULATOR" 2>/dev/null || true
  xcrun simctl install booted "$APP_PATH"
  xcrun simctl launch booted app.fuyue.reader || true
fi

echo "verify: OK"
