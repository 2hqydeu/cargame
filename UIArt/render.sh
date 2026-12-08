#!/bin/bash
# Renders a page of UI art to a transparent PNG with headless Chrome:
#   ./render.sh flame.html flame_sheet.png 1024 1024
cd "$(dirname "$0")" || exit 1
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"
HERE="$(pwd -W)"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
	--user-data-dir="C:/Users/hayde/AppData/Local/Temp/cargame_ui_art" --default-background-color=00000000 \
	--virtual-time-budget=20000 --window-size="$3,$4" --screenshot="$HERE/$2" "file:///$HERE/$1" 2>/dev/null
ls -la "$2"
