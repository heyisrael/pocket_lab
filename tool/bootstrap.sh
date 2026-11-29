#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v flutter >/dev/null 2>&1; then
  echo 'Install Flutter 3.38.1 or newer and put flutter on PATH first.' >&2
  exit 1
fi
# Flutter generates platform runners using the SDK installed on your machine.
# Existing application source and tests are preserved (no --overwrite).
flutter create --empty --project-name pocket_lab --org dev.israel.pocketlab --platforms "${POCKET_LAB_PLATFORMS:-android,web}" --no-pub .
python3 tool/configure_platforms.py
python3 tool/brand_assets.py
flutter pub get
printf '\nPocket Lab is ready. Run: flutter run -d <device-id>\n'
