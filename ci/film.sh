#!/bin/bash
# Records the app's animations for the App Store video. Usage: film.sh iphone|ipad language NewShell.app part parts
set -euo pipefail
dev="$1" lang="$2" app="$3" part="$4" parts="$5" id=app.newshell.crab
case "$dev" in iphone) kind="iPhone 17 Pro" ;; ipad) kind="iPad Pro .*13-inch" ;; esac
case "$lang" in es) w="te extraño" ;; fr) w="tu me manques" ;; de) w="du fehlst mir" ;; pt-BR) w="tô com saudade" ;; *) w="i miss you" ;; esac
type=$(xcrun simctl list devicetypes | grep -E "^$kind \(" | head -1 | sed -E 's/.*\((com[^)]*)\).*/\1/')
[ -n "$type" ] || type=$(xcrun simctl list devicetypes | grep -E "$kind" | head -1 | sed -E 's/.*\((com[^)]*)\).*/\1/')
sim=$(xcrun simctl create film "$type")
xcrun simctl boot "$sim"; xcrun simctl bootstatus "$sim" -b
xcrun simctl install "$sim" "$app"
data=$(xcrun simctl get_app_container "$sim" "$id" data)
xcrun simctl launch "$sim" "$id" -demo home -film YES -unlocked YES -words "$w" -part "$part" -parts "$parts" -AppleLanguages "($lang)"
for i in $(seq 1200); do [ -f "$data/tmp/ready" ] && break; [ $((i % 30)) = 0 ] && echo "$i s: $(find "$data/tmp/film" -name "*.jpg" | wc -l) frames"; sleep 1; done
[ -f "$data/tmp/ready" ] || { echo "the film never finished"; ls "$data/tmp/film" || true; exit 1; }
mkdir -p film
command -v ffmpeg >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 brew install -q ffmpeg >/dev/null
for d in "$data"/tmp/film/*/; do
  n=$(basename "$d")
  ffmpeg -v error -y -framerate 30 -i "$d%04d.jpg" -c:v libx264 -preset medium -crf 11 -pix_fmt yuv420p "film/$n.mp4"
  echo "$n $(ls "$d" | wc -l) frames"
done
