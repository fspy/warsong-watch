#!/usr/bin/env bash
set -euo pipefail

DEFAULT_ADDONS="/mnt/games/World of Warcraft/_forever_/Interface/AddOns"
ADDONS="${1:-$DEFAULT_ADDONS}"
DEST="$ADDONS/WarsongWatch"

rm -rf "$DEST"
echo "Removed $DEST"
echo "WoWUp can install or update the addon now."
