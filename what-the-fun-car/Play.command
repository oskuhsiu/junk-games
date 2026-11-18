#!/bin/bash
set -e
cd "$(dirname "$0")"
engine="$(command -v godot || true)"
if [[ -z "$engine" ]]; then
    engine="/Applications/Godot.app/Contents/MacOS/Godot"
fi
if [[ ! -f .godot/global_script_class_cache.cfg ]]; then
    "$engine" --headless --import --path .
fi
exec "$engine" --path . "$@"
