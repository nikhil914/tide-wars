#!/usr/bin/env bash
# Imports the project, runs the GUT suite, then boots the game headless for
# 600 frames and fails on any engine error or warning.
# Set GODOT to point at a Godot 4.6.3 binary if it is not on PATH as `godot`.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}

echo "== import"
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true

echo "== unit tests"
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit -glog=1

echo "== boot check"
boot=$("$GODOT" --headless --path . --quit-after 600 2>&1) || {
  echo "$boot"
  echo "boot check failed: godot exited with an error" >&2
  exit 1
}
if grep -E "ERROR|WARNING|SCRIPT ERROR" <<< "$boot"; then
  echo "boot check failed" >&2
  exit 1
fi
echo "boot ok"
