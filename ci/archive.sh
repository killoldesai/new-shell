#!/bin/bash
# Checks the App Store build and gives it its entitlements: archive.sh <archive> <build number>
# The build is made without an Apple account. Signing later copies the entitlements from what is set here.
set -euo pipefail
app="$1/Products/Applications/NewShell.app" widget="$1/Products/Applications/NewShell.app/PlugIns/NewShellWidget.appex" bad=0
codesign -f -s - --entitlements NewShellWidget/NewShellWidget.entitlements "$widget"
codesign -f -s - --entitlements NewShell/NewShell.entitlements "$app"
codesign --verify --strict --deep "$app"
is() { if [ "$2" = "$3" ]; then echo "ok   $1: $2"; else echo "::error::$1 is '$2', not '$3'"; bad=1; fi; }
get() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist" 2>/dev/null || true; }
is "app id" "$(get "$app" CFBundleIdentifier)" app.newshell.crab
is "widget id" "$(get "$widget" CFBundleIdentifier)" app.newshell.crab.widget
for b in "$app" "$widget"; do
  is "version" "$(get "$b" CFBundleShortVersionString)" 1.0.0
  is "build" "$(get "$b" CFBundleVersion)" "$2"
  is "shared storage" "$(codesign -d --entitlements - --xml "$b" 2>/dev/null | plutil -extract 'com\.apple\.security\.application-groups.0' raw -o - -)" group.app.newshell.crab
  is "privacy file" "$([ -f "$b/PrivacyInfo.xcprivacy" ] && echo yes)" yes
  is "chips" "$(lipo -archs "$b/$(get "$b" CFBundleExecutable)")" arm64
done
is "encryption" "$(get "$app" ITSAppUsesNonExemptEncryption)" false
is "icon" "$(get "$app" CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)" AppIcon
is "languages" "$(ls -d "$app"/*.lproj | xargs -n1 basename | sed 's/.lproj//' | sort | tr '\n' ' ')" "de en es fr pt-BR "
# The test-only screens must not be in the App Store build.
is "test screens" "$(strings - "$app/NewShell" | grep -c 'demoGame' || true)" 0
echo "Made with $(get "$app" DTXcode), $(get "$app" DTSDKName)"
exit $bad
