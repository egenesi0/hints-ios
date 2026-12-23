#!/usr/bin/env bash
# Takes screenshots of the app in the iOS Simulator, in light and dark mode.
# Runs on macOS (CI: .github/workflows/app.yml).
#
#   scripts/screenshots.sh build/Build/Products/Debug-iphonesimulator/Hints.app screenshots
#
# The app reads launch arguments to open each screen with fixed data, so the
# pictures are the same on every run. Add one line to "shots" per new screen.
set -euo pipefail

app="$1"
out="$2"
bundle_id="com.egenesio.hints"
mkdir -p "$out"
here="$(cd "$(dirname "$0")" && pwd)"
blank=()

# $1: png. True while the app still shows its empty launch screen.
is_blank() {
  local bmp
  bmp="$(mktemp -d)/shot.bmp"
  sips -s format bmp "$1" --out "$bmp" >/dev/null
  python3 "$here/is_blank.py" "$bmp"
}

# Newest iOS runtime, and a simulator for a device type on it (created if missing).
runtime=$(xcrun simctl list runtimes available -j | python3 -c '
import json, sys
rs = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS"]
print(max(rs, key=lambda r: tuple(int(x) for x in r["version"].split(".")))["identifier"])
')
echo "Runtime: $runtime"

# $1: device type name pattern (python regex). Prints a UDID, or nothing if no such type.
simulator() {
  xcrun simctl list -j | python3 -c '
import json, re, sys, subprocess
data = json.load(sys.stdin)
pattern, runtime = sys.argv[1], sys.argv[2]
for d in data["devices"].get(runtime, []):
    if d.get("isAvailable", True) and re.fullmatch(pattern, d["name"]):
        print(d["udid"]); sys.exit()
supported = {t["identifier"] for r in data["runtimes"] if r["identifier"] == runtime for t in r.get("supportedDeviceTypes", [])}
for t in sorted(data["devicetypes"], key=lambda t: t["name"], reverse=True):
    if re.fullmatch(pattern, t["name"]) and (not supported or t["identifier"] in supported):
        print(subprocess.check_output(["xcrun", "simctl", "create", t["name"], t["identifier"], runtime], text=True).strip()); sys.exit()
' "$1" "$runtime"
}

# $1 udid, $2 label, $3 content size, $4 appearances, $5... shots ("name|args")
shoot() {
  local udid="$1" label="$2" size="$3" appearances="$4"; shift 4
  echo "== $label: $(xcrun simctl list devices | grep "$udid")"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  xcrun simctl ui "$udid" content_size "$size"
  xcrun simctl install "$udid" "$app"
  # The first launch on a fresh simulator can take longer than the wait below.
  xcrun simctl launch "$udid" "$bundle_id" >/dev/null
  sleep 10
  for appearance in $appearances; do
    xcrun simctl ui "$udid" appearance "$appearance"
    for shot in "$@"; do
      local name="${shot%%|*}" args="${shot#*|}"
      xcrun simctl terminate "$udid" "$bundle_id" 2>/dev/null || true
      # shellcheck disable=SC2086
      xcrun simctl launch "$udid" "$bundle_id" $args >/dev/null
      sleep "${SHOT_WAIT:-4}"
      local file="$out/$label-$appearance-$name.png" tries=0
      xcrun simctl io "$udid" screenshot "$file" >/dev/null
      # A slow simulator can need much longer than the wait above.
      while is_blank "$file" && [ "$tries" -lt 8 ]; do
        tries=$((tries + 1)); sleep 5
        xcrun simctl io "$udid" screenshot "$file" >/dev/null
      done
      if is_blank "$file"; then blank+=("$file"); fi
      echo "$file (extra waits: $tries)"
    done
  done
  xcrun simctl shutdown "$udid" || true
}

shots=(
  "01-onboarding|-demo YES -screen onboarding1"
  "02-artists|-demo YES -screen onboarding2"
  "03-service|-demo YES -screen onboarding3"
  "04-discover|-demo YES -screen discover"
  "05-drag|-demo YES -screen drag"
  "06-revealed|-demo YES -screen revealed"
  "07-caughtup|-demo YES -screen caughtup"
  "08-offline|-demo YES -screen offline"
  "09-daily|-demo YES -screen daily"
  "10-dailyreveal|-demo YES -screen dailyreveal"
  "11-dailydone|-demo YES -screen dailydone"
  "12-crate|-demo YES -screen crate"
  "13-settings|-demo YES -screen settings"
  "14-hum|-demo YES -screen hum"
)

# The main set on a 6.3" Pro, light and dark.
shoot "$(simulator 'iPhone \d+ Pro')" pro large "light dark" "${shots[@]}"
# Smallest screen.
small=$(simulator 'iPhone SE.*' || true)
[ -n "$small" ] || small=$(simulator 'iPhone \d+e')
shoot "$small" small large dark "${shots[@]}"
# Largest accessibility text size.
shoot "$(simulator 'iPhone \d+ Pro')" a11y-text accessibility-extra-extra-extra-large dark "${shots[@]}"

if [ "${#blank[@]}" -gt 0 ]; then
  echo "::error::Still blank after 40 more seconds: ${blank[*]}"
  exit 1
fi
