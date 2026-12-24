#!/usr/bin/env bash
# Takes screenshots of the app in the iOS Simulator, in light and dark mode.
# Runs on macOS (CI: .github/workflows/app.yml).
#
#   scripts/screenshots.sh build/Build/Products/Debug-iphonesimulator/Hints.app screenshots [set]
#
# The set is pro-light, pro-dark, small, a11y-text, italian or italian-small. Without one, it takes them all.
#
# The app reads launch arguments to open each screen with fixed data, so the
# pictures are the same on every run. Add one line to "shots" per new screen.
set -euo pipefail

app="$1"
out="$2"
set="${3:-all}"
bundle_id="com.egenesio.hints"
mkdir -p "$out"
scratch="$(mktemp -d)"
here="$(cd "$(dirname "$0")" && pwd)"
missing=()

# Runs a command, killing it after $1 seconds: simctl can hang for good on a slow Mac.
limit() { perl -e 'alarm shift; exec @ARGV or die "$!\n"' "$@"; }

# Setup commands: three tries of up to 3 minutes each.
patiently() {
  local try
  for try in 1 2 3; do
    if limit 180 "$@"; then return 0; fi
    log "try $try failed: ${*:1:4}"
    sleep 10
  done
  return 1
}

# Right after booting, a simulator keeps the Mac busy for minutes and everything crawls.
settle() {
  local try load
  for try in $(seq 30); do
    load=$(uptime | sed -E 's/.*load averages?: *([0-9]+).*/\1/')
    if [ "$load" -lt "${MAX_LOAD:-12}" ]; then break; fi
    sleep 10
  done
  log "settled (load $load)"
}

log() { echo "$(date -u +%H:%M:%S) $*"; }

# $1: png. True while the app still shows its empty launch screen.
is_blank() {
  local bmp="$scratch/shot.bmp"
  [ -s "$1" ] || return 0 # the screenshot itself timed out
  sips -s format bmp "$1" --out "$bmp" >/dev/null
  python3 "$here/is_blank.py" "$bmp"
}

# $1 udid, $2 file
capture() {
  rm -f "$2"
  limit 60 xcrun simctl io "$1" screenshot "$2" >/dev/null || log "screenshot timed out or failed"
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
  log "== $label: $(xcrun simctl list devices | grep "$udid")"
  limit 60 xcrun simctl boot "$udid" 2>/dev/null || true
  limit 600 xcrun simctl bootstatus "$udid" -b >/dev/null
  log "booted"
  settle
  patiently xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  patiently xcrun simctl ui "$udid" content_size "$size"
  patiently xcrun simctl install "$udid" "$app"
  # The first launch on a fresh simulator can take longer than the wait below.
  patiently xcrun simctl launch "$udid" "$bundle_id" >/dev/null
  sleep 10
  settle
  for appearance in $appearances; do
    patiently xcrun simctl ui "$udid" appearance "$appearance"
    for shot in "$@"; do
      local name="${shot%%|*}" args="${shot#*|}"
      local file="$out/$label-$appearance-$name.png" tries=0
      # Without a restart, a running app ignores the arguments and shows the previous screen.
      # shellcheck disable=SC2086
      if ! limit 120 xcrun simctl launch --terminate-running-process "$udid" "$bundle_id" $args >/dev/null &&
        ! limit 120 xcrun simctl launch --terminate-running-process "$udid" "$bundle_id" $args >/dev/null; then
        log "$name: the app didn't launch"
        missing+=("$file")
        continue
      fi
      sleep "${SHOT_WAIT:-4}"
      capture "$udid" "$file"
      # A slow simulator can need much longer than the wait above.
      while is_blank "$file" && [ "$tries" -lt 8 ]; do
        tries=$((tries + 1)); sleep 5
        capture "$udid" "$file"
      done
      if is_blank "$file"; then
        missing+=("$file")
      elif [ "$tries" -gt 0 ]; then
        sleep 5 # it has only just appeared: let it settle
        capture "$udid" "$file"
      fi
      log "$file (extra waits: $tries)"
    done
  done
  limit 60 xcrun simctl shutdown "$udid" || true
}

shots=(
  "01-onboarding|-demo YES -screen onboarding1"
  "02-artists|-demo YES -screen onboarding2"
  "02-artistsscrolled|-demo YES -screen artistsscrolled"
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
  "12-cratescrolled|-demo YES -screen cratescrolled"
  "12-cratesearch|-demo YES -screen cratesearch"
  "13-settings|-demo YES -screen settings"
  "13-yourartists|-demo YES -screen yourartists"
  "14-hum|-demo YES -screen hum"
)

italian=("${shots[@]/%/ -AppleLanguages (it) -AppleLocale it_IT}")

wants() { [ "$set" = all ] || [ "$set" = "$1" ]; }

# The main set on a 6.3" Pro, light and dark.
if wants pro-light; then shoot "$(simulator 'iPhone \d+ Pro')" pro large light "${shots[@]}"; fi
if wants pro-dark; then shoot "$(simulator 'iPhone \d+ Pro')" pro large dark "${shots[@]}"; fi
# Smallest screen.
if wants small || wants italian-small; then
  small=$(simulator 'iPhone SE.*' || true)
  [ -n "$small" ] || small=$(simulator 'iPhone \d+e')
fi
if wants small; then shoot "$small" small large dark "${shots[@]}"; fi
# Italian: its texts are longer.
if wants italian; then shoot "$(simulator 'iPhone \d+ Pro')" italian large light "${italian[@]}"; fi
if wants italian-small; then shoot "$small" italian-small large light "${italian[@]}"; fi
# Largest accessibility text size.
if wants a11y-text; then
  shoot "$(simulator 'iPhone \d+ Pro')" a11y-text accessibility-extra-extra-extra-large dark "${shots[@]}"
fi

if [ "${#missing[@]}" -gt 0 ]; then
  echo "::error::Blank after 40 more seconds, or not launched: ${missing[*]}"
  exit 1
fi
