#!/bin/sh
set -eu
cd "$(dirname "$0")"
project=$(cd ../.. && pwd)
headers="$project/build/ios-headers"
source_dir="${GODOT_SOURCE:-$headers/godot-4.7-stable}"
sdk=$1
configuration=$2
output=$3
target=arm64-apple-ios15.0
if [ "$sdk" = iphonesimulator ]; then
    target="$(uname -m)-apple-ios15.0-simulator"
fi
define=-DNDEBUG
if [ "$configuration" = Debug ]; then
    define=-DDEBUG_ENABLED
fi
if [ ! -d "$source_dir/core" ]; then
    echo "Set up Godot 4.7 headers as described in docs/ios-controller.md." >&2
    exit 1
fi
(
    cd "$source_dir"
    PYTHONPATH="$headers/scons${PYTHONPATH:+:$PYTHONPATH}" python3 -m SCons -Q platform=ios \
        vulkan=no metal=no core/disabled_classes.gen.h core/extension/gdextension_interface.gen.h \
        core/profiling/profiling.gen.h core/object/gdvirtual.gen.h
)
sysroot=$(xcrun --sdk "$sdk" --show-sdk-path)
xcrun swiftc -target "$target" -sdk "$sysroot" -module-name WtfcBleHostPlugin \
    -parse-as-library -O -whole-module-optimization -emit-objc-header-path "$output/WtfcPeripheral-Swift.h" \
    -emit-object -o "$output/WtfcPeripheral.o" \
    "$project/macos-plugins/wtfc-ble-host/WtfcBleHost.swift" WtfcPeripheral.swift
xcrun clang++ -target "$target" -isysroot "$sysroot" -fobjc-arc -std=gnu++17 -fno-exceptions \
    -DIOS_ENABLED -DAPPLE_EMBEDDED_ENABLED -DUNIX_ENABLED -DTHREADS_ENABLED "$define" \
    -I"$source_dir" -I"$source_dir/platform/ios" -I"$output" -O2 -c WtfcBleHost.mm -o "$output/WtfcBleHost.o"
xcrun libtool -static "$output/WtfcPeripheral.o" "$output/WtfcBleHost.o" -o "$output/libWtfcBleHost.a"
