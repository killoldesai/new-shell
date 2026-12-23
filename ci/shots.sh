#!/bin/bash
# Opens the app at chosen moments and saves a picture of each one.
set -euo pipefail
# Usage: shots.sh phone|small|pad|languages|store-iphone|store-ipad|duo-outer|duo-inner|duo-wide|store-duo-outer|store-duo-inner NewShell.app
part="$1"; app="$2"; id=app.newshell.crab
mkdir -p shots
start() { # a new simulator of the first kind that matches
  local kind; kind=$(xcrun simctl list devicetypes | grep -E "$1" | head -1 | sed -E 's/.*\((com[^)]*)\).*/\1/')
  sim=$(xcrun simctl create shots "$kind")
  xcrun simctl boot "$sim"
  xcrun simctl bootstatus "$sim" -b
  xcrun simctl install "$sim" "$app"
  data=$(xcrun simctl get_app_container "$sim" "$id" data)
}
BIG="iPhone 1[67] Pro Max" SMALL="iPhone SE \(3rd generation\)" PAD="iPad Pro .*13-inch" DUO="iPhone Duo"
screen="" # which display to photograph, only for iPhone Duo
pose() { # opens, closes or turns iPhone Duo: angle, orientation
  local try
  xcrun -sdk iphonesimulator clang -fobjc-arc -arch arm64 -framework Foundation -framework IOKit ci/hinge.m -o hinge
  xcrun simctl spawn "$sim" "$PWD/hinge" "$1" "$2"
  sleep 10
  xcrun simctl io "$sim" enumerate > shots/displays.txt
  xcrun devicectl device info displays -d "$sim" --json-output shots/displays.json >/dev/null || true
  screen=$(python3 -c 'import json;print(next(d["displayId"] for d in json.load(open("shots/displays.json"))["result"]["displays"] if d.get("backlightState")=="activeOn" and d.get("name","").startswith("LCD")))')
  echo "display $screen"
}
shot() {
  local name="$1"; shift
  local ready="$data/tmp/ready" png="shots/$name.png" go try
  rm -f "$ready"
  for go in 1 2 3; do # a fresh simulator can open the app late, or not at all
    xcrun simctl launch --terminate-running-process "$sim" "$id" "$@" >/dev/null || true
    for try in $(seq 60); do [ -f "$ready" ] && break 2; sleep 0.5; done
  done
  [ -f "$ready" ] || { echo "$name: never settled"; blank=1; }
  for try in 1 2 3 4 5 6; do
    sleep 1
    xcrun simctl io "$sim" screenshot ${screen:+--display=$screen} "$png" >/dev/null 2>&1
    full "$png" && return
  done
  echo "$name: blank picture"; blank=1
}
blank=0
full() { # an empty launch screen packs into far fewer bytes than any real screen
  local w h; w=$(sips -g pixelWidth "$1" | awk '/pixelWidth/{print $2}'); h=$(sips -g pixelHeight "$1" | awk '/pixelHeight/{print $2}')
  [ $(($(stat -f %z "$1") * 1000)) -gt $((w * h * 35)) ]
}
some() {
  shot "$1-welcome" -demo welcome -t 2
  shot "$1-welcome-date" -demo welcome -t 2 -step 3
  shot "$1-widgets" -demo home -t 2 -page widgets
  shot "$1-tour" -demo home -t 2 -tour home
  shot "$1-home" -demo home -t 2
  shot "$1-home-tall" -demo home -t 2 -days 60 -unlocked YES
  shot "$1-pick" -demo pick -t 2
  shot "$1-write" -demo write -t 2
  shot "$1-hold" -demo hold -t 10
  shot "$1-out" -demo hold -t 91
  shot "$1-days" -demo home -t 2 -sheet days
  shot "$1-contact" -demo home -t 2 -sheet contact
  shot "$1-shells" -demo home -t 2 -page shells
  shot "$1-settings" -demo home -t 2 -page settings
  shot "$1-privacy" -demo home -t 2 -page privacy
  shot "$1-arrive" -demo home -t 2 -page arrive -days 60 -unlocked YES
  shot "$1-share" -demo home -t 2 -page share
  shot "$1-unlock" -demo home -t 2 -page unlock -days 21
  shot "$1-colour" -demo home -t 2 -page colour
}
# The six App Store pictures in each language.
stores() {
  xcrun simctl status_bar "$sim" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
  for l in en es fr de pt-BR; do
    shot "store-$1-$l-1" -demo eat -t 2.4 -unlocked YES -AppleLanguages "($l)"
    shot "store-$1-$l-2" -demo home -t 2 -days 14 -unlocked YES -AppleLanguages "($l)"
    shot "store-$1-$l-3" -demo hold -t 10 -unlocked YES -AppleLanguages "($l)"
    case $l in es) w="te extraño";; fr) w="tu me manques";; de) w="du fehlst mir";; pt-BR) w="tô com saudade";; *) w="i miss you";; esac
    shot "store-$1-$l-4" -demo write -t 2 -words "$w" -unlocked YES -AppleLanguages "($l)"
    shot "store-$1-$l-5" -demo home -t 2 -page shells -days 45 -unlocked YES -AppleLanguages "($l)"
    shot "store-$1-$l-6" -demo home -t 2 -page widgets -days 21 -unlocked YES -AppleLanguages "($l)"
  done
}

case "$part" in
phone)
  start "$BIG"
  for s in 0 1 2 3 4; do shot "01-welcome-$s" -demo welcome -t 2 -step "$s"; done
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
  shot 23-privacy -demo home -t 2 -page privacy
  for c in blue pink lilac mint gold; do shot "colour-$c" -demo eat -t 5.7 -item phone -unlocked YES -colour "$c"; done
  shot 24-colour -demo home -t 2 -page colour
  shot 25-widgets -demo home -t 2 -page widgets
  shot 26-widgets-off -demo home -t 2 -page widgets -widgetsOff YES
  shot 27-tour-home -demo home -t 2 -tour home
  for p in shells settings widgets share; do shot "27-tour-$p" -demo home -t 2 -page "$p" -tour "$p"; done
  shot 21-ready -demo home -t 2 -days 21
  shot 22-shells-ready -demo home -t 2 -page shells -days 21
  ;;
small) # the smallest iPhone, then very large text
  start "$SMALL"
  some small
  shot small-bite -demo eat -t 2.4 -item photo
  xcrun simctl ui "$sim" content_size accessibility-extra-large
  some big
  ;;
pad)
  start "$PAD"
  some pad
  shot pad-bite -demo eat -t 2.4 -item photo
  ;;
languages) # each language on iPad
  start "$PAD"
  for l in es fr de pt-BR; do
    for p in welcome pick; do shot "$l-$p" -demo "$p" -t 2 -AppleLanguages "($l)"; done
    shot "$l-home" -demo home -t 2 -AppleLanguages "($l)"
    shot "$l-out" -demo hold -t 91 -AppleLanguages "($l)"
    for p in shells settings unlock privacy widgets; do shot "$l-$p" -demo home -t 2 -page "$p" -days 21 -AppleLanguages "($l)"; done
  done
  ;;
store-iphone) start "$BIG"; stores iphone ;;
store-ipad) start "$PAD"; stores ipad ;;
duo-outer) start "$DUO"; pose 0 portrait; some duo-outer; shot duo-outer-bite -demo eat -t 2.4 -item photo ;;
duo-inner) start "$DUO"; pose 180 landscape-left; some duo-inner; shot duo-inner-bite -demo eat -t 2.4 -item photo ;;
duo-wide) start "$DUO"; pose 180 portrait; some duo-wide; shot duo-wide-bite -demo eat -t 2.4 -item photo ;;
store-duo-outer) start "$DUO"; pose 0 portrait; stores duo-outer ;;
store-duo-inner) start "$DUO"; pose 180 landscape-left; stores duo-inner ;;
*) echo "unknown part $part"; exit 1 ;;
esac
[ "$blank" = 0 ]
