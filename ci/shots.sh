#!/bin/bash
# Opens the app at chosen moments and saves a picture of each one.
set -euo pipefail
sim="$1"; app="$2"; id=app.newshell.crab
mkdir -p shots
xcrun simctl boot "$sim" 2>/dev/null || true
xcrun simctl bootstatus "$sim" -b
xcrun simctl install "$sim" "$app"
shot() {
  local name="$1"; shift
  xcrun simctl launch --terminate-running-process "$sim" "$id" "$@" >/dev/null
  sleep 3
  xcrun simctl io "$sim" screenshot "shots/$name.png" >/dev/null
}
shot 01-welcome -demo welcome -t 2
shot 02-home -demo home -t 2
shot 03-pick -demo pick -t 2
shot 04-write -demo write -t 2
shot 05-fly -demo eat -t 0.7 -item letter
shot 06-hug -demo eat -t 1.5 -item teddy
shot 07-bite -demo eat -t 2.4 -item photo
shot 08-note -demo eat -t 2.4
shot 09-chew -demo eat -t 3.8 -item tape
shot 10-happy -demo eat -t 5.7 -item phone
shot 11-hold -demo hold -t 10
shot 12-out -demo hold -t 91
shot 13-days -demo home -t 2 -sheet days
shot 14-contact -demo home -t 2 -sheet contact
shot 15-shells -demo home -t 2 -page shells
shot 16-settings -demo home -t 2 -page settings
shot 17-arrive -demo home -t 2 -page arrive -days 60 -unlocked YES
shot 18-share -demo home -t 2 -page share -days 21 -unlocked YES
shot 19-share-tall -demo home -t 2 -page share -days 60 -unlocked YES
for d in 0 3 7 14 21 30 45 60 90; do shot "home-$d" -demo home -t 2 -days "$d" -unlocked YES; done
shot 20-unlock -demo home -t 2 -page unlock -days 21
shot 21-ready -demo home -t 2 -days 21
shot 22-shells-ready -demo home -t 2 -page shells -days 21
