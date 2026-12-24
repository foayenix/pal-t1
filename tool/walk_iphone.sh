#!/bin/bash
# Walks through PAL on a simulated iPhone and saves a picture of every step.
# The steps are in integration_test/phone_test.dart. Needs a Mac with Xcode.
#
#   tool/walk_iphone.sh [folder for the pictures] [which iPhone]
set -euo pipefail
cd "$(dirname "$0")/.."

out=${1:-build/walk}
mkdir -p "$out"
phone=$(xcrun simctl create PAL "${2:-iPhone 17}")
trap 'xcrun simctl delete "$phone"' EXIT
xcrun simctl bootstatus "$phone" -b

# With a server address the app opens the camera to scan. Nothing is sent.
address=--dart-define=PAL_API_URL=https://example.com

# Built on its own first, because Flutter gives up on a test that starts late.
flutter build ios --simulator --debug "$address" \
  --target integration_test/phone_test.dart
flutter test integration_test --device-id "$phone" "$address" \
  --reporter expanded 2>&1 |
  while IFS= read -r line; do
    printf '%s\n' "$line"
    case $line in
      *'PICTURE '*)
        xcrun simctl io "$phone" screenshot "$out/${line##*PICTURE }.png" ||
          echo "No picture of this step"
        ;;
    esac
  done
