#!/bin/bash
set -e
cd "$(dirname "$0")/game"
engine="$(command -v godot || true)"
if [[ -z "$engine" ]]; then
    engine="/Applications/Godot.app/Contents/MacOS/Godot"
fi
"$engine" --headless --import --path .
exec "$engine" --path . "$@"
