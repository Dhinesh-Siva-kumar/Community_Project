#!/bin/sh
# Adds DEBUG-ONLY networking exceptions to the *built* Info.plist so the app
# can reach a backend running on the developer's laptop over plain HTTP
# (simulator -> localhost, physical device -> LAN IP).
#
# Release/Profile builds are left untouched: App Transport Security stays at
# its default (HTTPS only) and no local-network prompt is declared.
set -e

if [ "${CONFIGURATION}" != "Debug" ]; then
  exit 0
fi

PLIST="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
BUDDY=/usr/libexec/PlistBuddy

"$BUDDY" -c "Delete :NSAppTransportSecurity" "$PLIST" 2>/dev/null || true
"$BUDDY" -c "Add :NSAppTransportSecurity dict" "$PLIST"
"$BUDDY" -c "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" "$PLIST"
# LAN IPs (e.g. http://192.168.1.20:3000) are not covered by
# NSAllowsLocalNetworking, so allow arbitrary loads in Debug only.
"$BUDDY" -c "Add :NSAppTransportSecurity:NSAllowsArbitraryLoads bool true" "$PLIST"

"$BUDDY" -c "Delete :NSLocalNetworkUsageDescription" "$PLIST" 2>/dev/null || true
"$BUDDY" -c "Add :NSLocalNetworkUsageDescription string 'Debug builds connect to a development server on your local network.'" "$PLIST"
