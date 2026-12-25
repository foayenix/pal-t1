#!/bin/bash
# Walks through PAL on a simulated iPhone and saves a picture of every step.
# The steps are in integration_test/phone_test.dart. Needs a Mac with Xcode.
#
#   tool/walk_iphone.sh [folder for the pictures] [which iPhone]
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p "${1:-build/walk}"
out=$(cd "${1:-build/walk}" && pwd)
phone=$(xcrun simctl create PAL "${2:-iPhone 17}")
trap 'xcrun simctl delete "$phone"' EXIT
xcrun simctl bootstatus "$phone" -b

# With a server address the app opens the camera to scan. Nothing is sent. The
# first build takes longer than a test may, so there is no time limit.
flutter test integration_test --device-id "$phone" --ignore-timeouts \
  --dart-define=PAL_API_URL=https://example.com --dart-define=PICTURES="$out" \
  --reporter expanded 2>&1 |
  while IFS= read -r line; do
    printf '%s\n' "$line"
    case $line in
      *'PICTURE '*)
        xcrun simctl io "$phone" screenshot "$out/${line##*PICTURE }.png" \
          < /dev/null || echo "No picture of this step"
        ;;
    esac
  done
