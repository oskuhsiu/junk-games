#!/bin/sh
set -eu
cd "$(dirname "$0")"
output=../../build/macos
mkdir -p "$output"
/usr/bin/swiftc -O WtfcBleHost.swift main.swift -o "$output/WtfcBleHost" \
    -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist
/usr/bin/codesign --force --sign - "$output/WtfcBleHost"
