#!/usr/bin/env bash
# Exports an unsigned release APK to build/tide-wars-unsigned.apk.
# Needs Godot 4.6.3 with the Android export templates installed. The "Android"
# preset uses the prebuilt template (no Gradle), so no Android SDK is needed for
# the export itself; sign the result with zipalign + apksigner afterwards.
# Set GODOT to point at the Godot binary if it is not on PATH as `godot`.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
out=build/tide-wars-unsigned.apk
mkdir -p build
rm -f "$out"
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release Android "$out"
test -s "$out"
echo "exported $out"
