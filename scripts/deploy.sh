#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_ADDONS="/mnt/games/World of Warcraft/_forever_/Interface/AddOns"
ADDONS="${1:-$DEFAULT_ADDONS}"
DEST="$ADDONS/WarsongWatch"

if [ ! -d "$ADDONS" ]; then
	echo "AddOns folder not found: $ADDONS" >&2
	exit 1
fi

rm -rf "$DEST"
mkdir -p "$DEST"
rsync -a \
	--exclude '.git' \
	--exclude '.github' \
	--exclude 'dist' \
	--exclude 'scripts' \
	--exclude 'tools' \
	--exclude 'README.md' \
	--exclude 'CHANGELOG.md' \
	--exclude 'LICENSE' \
	--exclude '.gitignore' \
	--exclude '.pkgmeta' \
	--exclude '*.zip' \
	"$ROOT/" "$DEST/"

echo "Deployed working tree to $DEST"
echo "Remove it before WoWUp installs or updates: $ROOT/scripts/uninstall.sh"
