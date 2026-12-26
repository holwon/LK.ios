#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/.audit/screenshots/current.png}"
mkdir -p "$(dirname "$OUT")"
xcrun simctl io booted screenshot "$OUT"
echo "$OUT"
