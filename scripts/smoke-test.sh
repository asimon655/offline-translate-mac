#!/bin/bash
# End-to-end check of a built app on the Mac it runs on (CI runs it on Apple Silicon and on Intel):
#   1. the bundled Python downloads a real language pack and translates with it (LiteRT on this CPU);
#   2. the app itself starts and renders every window with --snapshot, using that pack.
#
#   scripts/smoke-test.sh "build/Offline Translate.app" [snapshot-dir]
#
# Needs network access to dl.google.com. The app's modelsDir default is pointed at a temporary folder and restored.
set -euo pipefail
APP="${1:?usage: smoke-test.sh <app> [snapshot-dir]}"
OUT="${2:-$(mktemp -d)/snapshots}"
PY="$APP/Contents/Resources/helper/bin/python3"
BIN="$APP/Contents/MacOS/OfflineTranslate"
DOMAIN=com.asimon655.OfflineTranslate
WORK="$(mktemp -d)"
step() { printf '\n==> %s\n' "$*"; }

[[ -x "$PY" ]] || { echo "no bundled Python at $PY (release builds only)" >&2; exit 1; }
step "Machine: $(uname -m), app: $(lipo -archs "$BIN"), helper Python: $(lipo -archs "$PY")"
sw_vers

step "Translating with a real language pack"
"$PY" -s -X pycache_prefix="$WORK/pycache" - "$WORK/models" <<'PY'
import platform, sys, time
from offline_translate import Translator
print("python", platform.python_version(), platform.machine())
t = Translator(sys.argv[1])
t.download("iw")
for text, target in [("Good morning, how are you today?", "iw"), ("בוקר טוב, מה שלומך?", "en")]:
    start = time.monotonic()
    r = t.translate(text, target=target)
    print(f"{text!r} -> {r.text!r} ({r.source}->{r.target}, {time.monotonic() - start:.2f}s)")
    assert r.text.strip() and r.text != text, "empty or unchanged translation"
    if target == "iw":
        assert any("֐" <= c <= "׿" for c in r.text), "expected Hebrew output"
PY

step "Starting the app (--snapshot $OUT)"
OLD_MODELS="$(defaults read "$DOMAIN" modelsDir 2>/dev/null || true)"
restore() {
  if [[ -n "$OLD_MODELS" ]]; then defaults write "$DOMAIN" modelsDir "$OLD_MODELS"; else defaults delete "$DOMAIN" modelsDir 2>/dev/null || true; fi
}
trap restore EXIT
defaults write "$DOMAIN" modelsDir "$WORK/models"
mkdir -p "$OUT"
"$BIN" --snapshot "$OUT" &
PID=$!
for _ in $(seq 180); do
  kill -0 "$PID" 2>/dev/null || break
  sleep 1
done
if kill -0 "$PID" 2>/dev/null; then
  kill "$PID"
  echo "the app didn't finish --snapshot within 3 minutes" >&2
  exit 1
fi
wait "$PID" || { echo "the app exited with status $?" >&2; exit 1; }
[[ -s "$OUT/menu.txt" ]] || { echo "the app didn't write $OUT/menu.txt" >&2; exit 1; }
ls "$OUT"
echo
echo "smoke test passed"
