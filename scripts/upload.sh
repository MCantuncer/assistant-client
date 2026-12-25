#!/bin/bash
# Signs the archive from archive.sh for the App Store and sends it to TestFlight.
# Needs TEAM_ID, KEY_ID, ISSUER_ID and PRIVATE_KEY; see testflight.yml.
set -euo pipefail

KEY_DIR="$HOME/.appstoreconnect/private_keys"
KEY_PATH="$KEY_DIR/AuthKey_$KEY_ID.p8"
mkdir -p "$KEY_DIR"
(umask 077 && printf '%s\n' "$PRIVATE_KEY" > "$KEY_PATH")

cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>export</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST
plutil -lint build/ExportOptions.plist

xcodebuild -exportArchive \
  -archivePath build/DayTracker.xcarchive \
  -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/export \
  -allowProvisioningUpdates \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  -authenticationKeyPath "$KEY_PATH"

# A build without HealthKit would upload fine and then fail on the phone.
IPA=$(ls build/export/*.ipa)
unzip -q "$IPA" -d build/ipa
codesign -d --entitlements - --xml build/ipa/Payload/DayTracker.app 2>/dev/null \
  | grep -q com.apple.developer.healthkit

xcrun altool --upload-app --type ios --file "$IPA" --apiKey "$KEY_ID" --apiIssuer "$ISSUER_ID"
