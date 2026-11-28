#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

tocVersion=$(sed -n 's/^## Version: //p' WarsongWatch.toc | tr -d '\r')
tag="${1:-$tocVersion}"
base="${tag%%-*}"
interface=$(sed -n 's/^## Interface: //p' WarsongWatch.toc | tr -d '\r' | cut -d, -f1 | tr -d ' ')

if ! [[ "$tag" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]]; then
	echo "Tag must be X.Y.Z or X.Y.Z-beta.N" >&2
	exit 1
fi
if [ "$base" != "$tocVersion" ]; then
	echo "Tag base $base does not match TOC version $tocVersion" >&2
	exit 1
fi

rm -rf dist
mkdir -p dist/WarsongWatch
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
	"$ROOT/" "dist/WarsongWatch/"

(cd dist && zip -qr "WarsongWatch-${tag}-forever.zip" WarsongWatch)

cat > dist/release.json <<EOF
{
  "releases": [
    {
      "filename": "WarsongWatch-${tag}-forever.zip",
      "nolib": false,
      "metadata": [
        {
          "flavor": "forever",
          "interface": ${interface}
        }
      ]
    }
  ]
}
EOF

echo "Built dist/WarsongWatch-${tag}-forever.zip"
echo "Built dist/release.json"
echo "Serve it for a local WoWUp install: scripts/serve.sh"
