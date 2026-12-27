#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DERIVED="${DERIVED:-/tmp/lks-dd}"
DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 18 Pro}"
SIMULATOR="${SIMULATOR:-iPhone 18 Pro}"
SCHEME="${SCHEME:-LKS}"
RUN_UI_TESTS="${RUN_UI_TESTS:-0}"

xcodegen generate >/dev/null

xcodebuild \
  -project LKS.xcodeproj \
  -scheme "$SCHEME" \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  build

TEST_ONLY="LKSTests"
if [[ "$RUN_UI_TESTS" == "1" ]]; then
  TEST_ONLY="LKSTests,LKSUITests"
fi

xcodebuild \
  -project LKS.xcodeproj \
  -scheme "$SCHEME" \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  -only-testing:"$TEST_ONLY" \
  test

APP_PATH="$DERIVED/Build/Products/Debug-iphonesimulator/LKS.app"
if [[ -d "$APP_PATH" ]]; then
  xcrun simctl boot "$SIMULATOR" 2>/dev/null || true
  xcrun simctl install booted "$APP_PATH"
  xcrun simctl launch booted app.lks.reader || true
fi

echo "verify: OK"
