#!/usr/bin/env bash
# Signs the app and uploads it to App Store Connect. Run from shared-garden/ after ios/build.sh
# (with APPLE_TEAM_ID set). Needs APPLE_TEAM_ID, ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 (the
# text of the .p8 key file). Apple's own cloud signing makes and keeps the certificate, so no
# certificate or profile has to be made or stored by hand.
set -euo pipefail
: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_P8:?}"
ARCHIVE=build/SharedGarden.xcarchive
KEY_DIR=$(mktemp -d)
KEY="$KEY_DIR/AuthKey.p8"
trap 'code=$?; rm -rf "$KEY_DIR"; if [ $code -ne 0 ]; then echo "::error title=upload::failed (exit $code)%0A$(grep -hE "error:|Error |ITMS|rror Domain" /tmp/archive.log /tmp/upload.log 2>/dev/null | head -15 | awk "{printf \"%s%%0A\", \$0}")"; fi' EXIT
(umask 077; printf '%s\n' "$ASC_KEY_P8" > "$KEY")

xcodebuild -project build/ios/SharedGarden.xcodeproj -scheme SharedGarden -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -archivePath "$ARCHIVE" archive \
  > /tmp/archive.log 2>&1 || { tail -60 /tmp/archive.log; false; }
# The export step reads which capabilities the app asks for from a signature, so give it a
# placeholder one; the real signature replaces it.
APP="$ARCHIVE/Products/Applications/SharedGarden.app"
codesign --force --sign - --entitlements build/ios/SharedGarden/SharedGarden.entitlements "$APP"

cat > "$KEY_DIR/options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$APPLE_TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>uploadSymbols</key><true/>
</dict>
</plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$KEY_DIR/options.plist" \
  -exportPath build/upload -allowProvisioningUpdates -authenticationKeyPath "$KEY" \
  -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" \
  > /tmp/upload.log 2>&1 || { tail -60 /tmp/upload.log; false; }
echo "::notice title=upload::sent to App Store Connect. It shows under TestFlight once Apple has processed it."
