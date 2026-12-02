#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 ]]; then
    printf 'Usage: %s <out_dir>\n' "$0" >&2
    exit 2
fi

mkdir -p -- "$1"
output="$(cd -- "$1" && pwd -P)"
tools_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
invocation=("$0" "$@")
cd -- "$tools_dir/.."
work="$(mktemp -d "$output/.capture.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT

log_command() {
    printf '%q ' "$@" >> "$work/commands"
    printf '\n' >> "$work/commands"
}

hash_game() {
    printf 'find game -type f -exec shasum -a 256 {} + | LC_ALL=C sort > %q\n' "$1" >> "$work/commands"
    find game -type f -exec shasum -a 256 {} + | LC_ALL=C sort > "$1"
}

log_command "${invocation[@]}"
hash_game "$work/game.before"
log_command cp -R game "$work/project"
cp -R game "$work/project"

godot=(
    /usr/local/bin/godot --path "$work/project" --resolution 1280x720 --fixed-fps 30
    --disable-vsync --disable-render-loop --audio-driver Dummy --script "$tools_dir/capture_review.gd" -- "$work"
)
printf '%q ' "${godot[@]}" >> "$work/commands"
printf '> %q 2> %q\n' "$work/godot.stdout" "$work/godot.stderr" >> "$work/commands"

status=0
"${godot[@]}" > "$work/godot.stdout" 2> "$work/godot.stderr" || status=$?
printf '%s\n' "$status" > "$work/godot.status"
cat -- "$work/godot.stdout"
cat -- "$work/godot.stderr" >&2
if [[ "$status" != 0 ]]; then
    exit "$status"
fi

hash_game "$work/game.after"
log_command diff -u "$work/game.before" "$work/game.after"
diff -u "$work/game.before" "$work/game.after"
log_command python3 "$tools_dir/assemble_capture.py" "$work" "$output"
python3 "$tools_dir/assemble_capture.py" "$work" "$output"
