#!/bin/bash
# Builds PAL for the App Store and, after you typed "upload", sends it to App
# Store Connect, where TestFlight picks it up. Needs a Mac with Xcode that is
# signed in to your Apple developer account. Nothing leaves the Mac before.
#
#   tool/testflight.sh
set -euo pipefail
cd "$(dirname "$0")/.."

stop() {
  printf '\n%s\n' "$1" >&2
  exit 1
}

setting() {
  python3 -c 'import json, sys; print(json.load(open("release.json")).get(sys.argv[1], ""))' "$1"
}

[ "$(uname)" = Darwin ] || stop 'Only a Mac can build this.'
flutter=$(command -v flutter || true)
[ -n "$flutter" ] || flutter="$HOME/pal-flutter/bin/flutter"
[ -x "$flutter" ] || stop 'Flutter is not on this Mac. docs/LAUNCH.md says how to get it.'

server=$(setting PAL_API_URL)
contact=$(setting PAL_CONTACT)
if [ -n "$server" ]; then
  # With an address the app opens the camera and asks to send the photo. When
  # the server then has no key, every scan fails.
  health=$(curl --silent --show-error --max-time 20 "${server%/}/health" || true)
  case $health in
    *'"recognition":true'*) ;;
    *) stop "The scanner does not answer at $server. Set ANTHROPIC_API_KEY there, or leave PAL_API_URL empty in release.json." ;;
  esac
fi

# Apple refuses a number that is not higher than the last one.
version=$(sed -n 's/^version: \([^+]*\).*/\1/p' pubspec.yaml)
number=$(date -u +%y%m%d%H%M)
archive=build/ios/archive/Runner.xcarchive
rm -rf "$archive" build/ios/ipa

"$flutter" build ipa --build-number="$number" --dart-define-from-file=release.json
# Flutter also reports success when only the last step, the signing, failed.
ls build/ios/ipa/*.ipa > /dev/null 2>&1 ||
  stop 'Xcode could not sign the app for the App Store. The reason is a few lines up.'
id=$(/usr/libexec/PlistBuddy -c 'Print :ApplicationProperties:CFBundleIdentifier' "$archive/Info.plist")

printf '\nPoint and Lift %s (%s) is ready.\n' "$version" "$number"
printf '  App id:   %s  (stays for good after the first upload)\n' "$id"
printf '  Scanner:  %s\n' "${server:-off, testers get the list of equipment}"
printf '  Contact:  %s\n' "${contact:-none, so keep it to your own team}"
printf '\nType upload to send it to App Store Connect, or press Return to stop: '
read -r answer || answer=
[ "$answer" = upload ] || stop 'Nothing was sent.'

options=$(mktemp -d)
trap 'rm -rf "$options"' EXIT
cat > "$options/upload.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>upload</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
</dict>
</plist>
PLIST
xcrun xcodebuild -exportArchive -archivePath "$archive" \
  -exportOptionsPlist "$options/upload.plist" -exportPath "$options/out" \
  -allowProvisioningUpdates ||
  stop "It did not go through. If the reason above does not help, run: open $archive
Then choose Distribute App in the window that opens."
printf '\nSent. App Store Connect shows it under TestFlight once Apple has processed it.\n'
