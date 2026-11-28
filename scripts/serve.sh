#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${1:-8000}"

if [ ! -d "$ROOT/dist" ]; then
	echo "dist/ is missing; run scripts/package.sh first" >&2
	exit 1
fi

cd "$ROOT/dist"
echo "Serving $ROOT/dist on http://localhost:$PORT"
echo "WoWUp → Install from URL → http://localhost:$PORT/<zip name>"
python3 -m http.server "$PORT"
