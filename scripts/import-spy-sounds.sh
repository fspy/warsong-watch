#!/usr/bin/env bash
# Import Spy's alert sounds into Warsong Watch's external override folder.
#
# The files are not part of Warsong Watch: Spy is All Rights Reserved, so they
# are copied next to the addon instead of into the repository, and addon updates
# never touch them. Run this once per install; re-run after changing Spy's
# sounds unless you pass --force (existing custom files are kept by default).
#
# Usage:
#   scripts/import-spy-sounds.sh [--force] [AddOns path]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_ADDONS="/mnt/games/World of Warcraft/_forever_/Interface/AddOns"

FORCE=0
if [ "${1:-}" = "--force" ]; then
	FORCE=1
	shift
fi
ADDONS="${1:-$DEFAULT_ADDONS}"
SOURCE="${SPY_SOUNDS:-$ADDONS/Spy/Sounds}"
DEST="$ADDONS/WarsongWatchSounds"

if [ ! -d "$SOURCE" ]; then
	echo "Spy sounds not found: $SOURCE" >&2
	echo "Set SPY_SOUNDS to Spy's Sounds folder, or install Spy next to Warsong Watch." >&2
	exit 1
fi
if [ ! -d "$ADDONS" ]; then
	echo "AddOns folder not found: $ADDONS" >&2
	exit 1
fi

mkdir -p "$DEST"

# Our event name -> Spy file base name.
MAP=(
	"kos:detected-kos"
	"guild:detected-kosguild"
	"enemy:detected-nearby"
	"stealth:detected-stealth"
	"targeting:detected-kosaway"
)

copied=0
skipped=0
for pair in "${MAP[@]}"; do
	name="${pair%%:*}"
	base="${pair#*:}"
	found=""
	for ext in ogg mp3; do
		if [ -f "$SOURCE/$base.$ext" ]; then
			found="$SOURCE/$base.$ext"
			break
		fi
	done
	if [ -z "$found" ]; then
		echo "missing: $base (.ogg/.mp3)" >&2
		continue
	fi
	ext="${found##*.}"
	target="$DEST/$name.$ext"
	if [ -f "$target" ] && [ "$FORCE" = 0 ]; then
		echo "kept:    $name.$ext"
		skipped=$((skipped + 1))
		continue
	fi
	cp "$found" "$target"
	echo "copied:  $name.$ext"
	copied=$((copied + 1))
done

echo "Warsong Watch sounds in $DEST (copied $copied, kept $skipped)"
echo "Use /reload in game; each alert kind uses its file automatically."
