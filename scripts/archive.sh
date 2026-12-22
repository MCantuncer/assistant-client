#!/bin/bash
# Builds the release archive for a real iPhone, without a signing identity.
# The entitlements are embedded with an ad-hoc signature, because exporting for
# TestFlight reads them from the archive and signs again with the real one.
#
# Usage: scripts/archive.sh <build number>
set -euo pipefail

BUILD_NUMBER="${1:?usage: scripts/archive.sh <build number>}"
ARCHIVE=build/DayTracker.xcarchive
APP="$ARCHIVE/Products/Applications/DayTracker.app"

xcodebuild archive \
  -quiet \
  -project DayTracker.xcodeproj \
  -scheme DayTracker \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO

codesign --force --sign - --entitlements DayTracker/Resources/DayTracker.entitlements "$APP"

# Things App Store Connect rejects a build for, checked before uploading.
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Info.plist"; }
test "$(plist CFBundleIdentifier)" = com.mcantuncer.daytracker
test "$(plist CFBundleVersion)" = "$BUILD_NUMBER"
test "$(plist ITSAppUsesNonExemptEncryption)" = false
plist CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName
plist NSHealthShareUsageDescription
plist NSHealthUpdateUsageDescription
plist NSCalendarsFullAccessUsageDescription
test -f "$APP/PrivacyInfo.xcprivacy"
codesign -d --entitlements - --xml "$APP" 2>/dev/null | grep -q com.apple.developer.healthkit
echo "Archive ready: $(plist CFBundleShortVersionString) ($BUILD_NUMBER)"
