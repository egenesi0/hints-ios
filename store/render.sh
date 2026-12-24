#!/usr/bin/env bash
# Renders the App Store pictures from screens.html, in English and Italian: 1320 x 2868 (6.9", large
# display) and, in the 6.3 folders, 1206 x 2622 (medium display, the one App Store Connect requires).
#   CHROME=/path/to/chrome store/render.sh
set -euo pipefail
cd "$(dirname "$0")"
chrome="${CHROME:-$(ls ~/.cache/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell | tail -1)}"
for lang in en it; do
  out=screenshots/$([ $lang = en ] && echo en-US || echo it)
  mkdir -p "$out/6.3"
  for n in 1 2 3 4 5 6; do
    "$chrome" --headless --no-sandbox --allow-file-access-from-files --hide-scrollbars --force-device-scale-factor=1 \
      --window-size=1320,2868 --virtual-time-budget=4000 --screenshot="$PWD/$out/$n.png" "file://$PWD/screens.html?lang=$lang&n=$n" 2>/dev/null
    magick "$out/$n.png" -background white -alpha remove -alpha off "PNG24:$out/$n.png" # Apple refuses transparency
    magick "$out/$n.png" -filter Lanczos -resize '1206x2622!' "PNG24:$out/6.3/$n.png"
  done
done
