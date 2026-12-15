#!/usr/bin/env bash
# Exports an unsigned APK to build/tide-wars-unsigned.apk.
# Pass "debug" for a debuggable build from the debug template; release is the default.
# Needs Godot 4.6.3 with the Android export templates installed. The "Android"
# preset uses the prebuilt template (no Gradle), so no Android SDK is needed for
# the export itself; sign the result with zipalign + apksigner afterwards.
# Set GODOT to point at the Godot binary if it is not on PATH as `godot`.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
mode=${1:-release}
case "$mode" in
  release|debug) ;;
  *) echo "usage: tools/build_apk.sh [release|debug]" >&2; exit 2 ;;
esac
out=build/tide-wars-unsigned.apk
mkdir -p build
rm -f "$out"
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
"$GODOT" --headless --path . "--export-$mode" Android "$out"
test -s "$out"
echo "exported $mode build to $out"
