#!/bin/bash
# Writes dist/offline-translate.rb, the Homebrew cask for both DMGs:
#   dist/OfflineTranslate-<version>-AppleSilicon.dmg and dist/OfflineTranslate-<version>-Intel.dmg
# Env: VERSION (default from packaging/version), DIST (default dist).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION="${VERSION:-$(cat packaging/version)}"
DIST="${DIST:-dist}"
sha() {
  local dmg="$DIST/OfflineTranslate-$VERSION-$1.dmg"
  [[ -f "$dmg" ]] || { echo "missing $dmg" >&2; exit 1; }
  shasum -a 256 "$dmg" | awk '{print $1}'
}
ARM="$(sha AppleSilicon)"
INTEL="$(sha Intel)"
sed -e "s/__VERSION__/$VERSION/g" -e "s/__SHA256_ARM__/$ARM/" -e "s/__SHA256_INTEL__/$INTEL/" \
  packaging/offline-translate.rb.template > "$DIST/offline-translate.rb"
echo "cask: $DIST/offline-translate.rb"
