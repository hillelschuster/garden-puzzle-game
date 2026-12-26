#!/usr/bin/env bash
# Builds the app for a real iPhone without signing it, to prove the release build works, and
# checks what App Store Connect refuses most often. Run from shared-garden/ after ios/build.sh.
set -euo pipefail
ARCHIVE=build/SharedGarden.xcarchive
trap 'code=$?; if [ $code -ne 0 ]; then echo "::error title=ios device::failed (exit $code)%0A$(grep -E "error:|Undefined|ld:" /tmp/archive.log 2>/dev/null | head -15 | awk "{printf \"%s%%0A\", \$0}")"; fi' EXIT
xcodebuild -project build/ios/SharedGarden.xcodeproj -scheme SharedGarden -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -archivePath "$ARCHIVE" archive \
  > /tmp/archive.log 2>&1 || { tail -60 /tmp/archive.log; false; }
APP="$ARCHIVE/Products/Applications/SharedGarden.app"
test -f "$APP/PrivacyInfo.xcprivacy"
info() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Info.plist"; }
# An App Store icon with an alpha channel is refused.
test "$(sips -g hasAlpha build/ios/SharedGarden/Images.xcassets/AppIcon.appiconset/Icon-1024.png | awk '/hasAlpha/{print $2}')" = no
test "$(info ITSAppUsesNonExemptEncryption)" = false
# "Required reason" APIs the binary uses; every one must be declared in the privacy manifest.
uses=$( (nm -u "$APP/SharedGarden" | grep -E "NSUserDefaults|systemUptime|mach_absolute_time|_stat$|_fstat|statfs|statvfs|NSFileCreationDate|NSFileModificationDate|activeInputModes" || true) | awk '{print $NF}' | sort -u | tr '\n' ' ')
declared=$(plutil -extract NSPrivacyAccessedAPITypes json -o - "$APP/PrivacyInfo.xcprivacy")
collected=$(plutil -extract NSPrivacyCollectedDataTypes json -o - "$APP/PrivacyInfo.xcprivacy" || echo none)
echo "::notice title=ios device::archived $(info CFBundleIdentifier) $(info CFBundleShortVersionString) ($(info CFBundleVersion)), iOS $(info MinimumOSVersion)+, SDK $(info DTSDKName), $(du -sh "$APP" | cut -f1)"
echo "::notice title=ios privacy::uses $uses%0Adeclares $declared%0Acollects $collected%0Akeys $(plutil -convert json -o - "$APP/Info.plist" | python3 -c 'import json,sys; print(" ".join(sorted(json.load(sys.stdin))))')"
