#!/usr/bin/env bash
# Install or remove the WW Chat Probe test addon (not part of Warsong Watch).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_ADDONS="/mnt/games/World of Warcraft/_forever_/Interface/AddOns"

REMOVE=0
if [ "${1:-}" = "--remove" ]; then
	REMOVE=1
	shift
fi
ADDONS="${1:-$DEFAULT_ADDONS}"
DEST="$ADDONS/WWChatProbe"

if [ ! -d "$ADDONS" ]; then
	echo "AddOns folder not found: $ADDONS" >&2
	exit 1
fi

if [ "$REMOVE" = 1 ]; then
	rm -rf "$DEST"
	echo "Removed $DEST"
	exit 0
fi

rm -rf "$DEST"
mkdir -p "$DEST"
rsync -a "$ROOT/tools/chatprobe/" "$DEST/"

echo "Installed the chat probe to $DEST"
echo "Use /reload in game, then /wwprobe."
echo "Remove it with: $0 --remove"
