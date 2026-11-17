#!/bin/sh
# Screenshot of a mockup page: tools/html/shot.sh docs/interfaces/page.html out.png [width] [height]
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"
page=$(cd "$(dirname "$1")" && pwd -W)/$(basename "$1")
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --window-size="${3:-1400},${4:-1600}" --screenshot="$2" "file:///$page" 2>/dev/null
