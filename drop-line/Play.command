#!/bin/bash
set -e
cd -- "$(dirname -- "$0")"
exec /usr/local/bin/godot --path game "$@"
