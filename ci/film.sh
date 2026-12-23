#!/bin/bash
# Records the app's animations for the App Store video. Usage: film.sh iphone|ipad language NewShell.app part parts [clip names, or how they start]
set -euo pipefail
dev="$1" lang="$2" app="$3" part="$4" parts="$5" only="${6:-}" id=app.newshell.crab
case "$dev" in iphone) kind="iPhone 17 Pro" ;; ipad) kind="iPad Pro .*13-inch" ;; esac
case "$lang" in es) w="te extraño" ;; fr) w="tu me manques" ;; de) w="du fehlst mir" ;; pt-BR) w="tô com saudade" ;; *) w="i miss you" ;; esac
type=$(xcrun simctl list devicetypes | grep -E "^$kind \(" | head -1 | sed -E 's/.*\((com[^)]*)\).*/\1/')
[ -n "$type" ] || type=$(xcrun simctl list devicetypes | grep -E "$kind" | head -1 | sed -E 's/.*\((com[^)]*)\).*/\1/')
sim=$(xcrun simctl create film "$type")
xcrun simctl boot "$sim"; xcrun simctl bootstatus "$sim" -b
xcrun simctl install "$sim" "$app"
data=$(xcrun simctl get_app_container "$sim" "$id" data)
xcrun simctl launch "$sim" "$id" -demo home -film YES -unlocked YES -words "$w" -part "$part" -parts "$parts" ${only:+-only "$only"} -AppleLanguages "($lang)"
for i in $(seq 3300); do [ -f "$data/tmp/ready" ] && break; [ $((i % 30)) = 0 ] && echo "$i s: $(find "$data/tmp/film" -name "*.jpg" | wc -l) frames"; sleep 1; done
[ -f "$data/tmp/ready" ] || { echo "the film never finished"; ls "$data/tmp/film" || true; exit 1; }
mkdir -p film
tar -cf film/frames.tar -C "$data/tmp" film # a Linux job makes the clips
ls -la film
