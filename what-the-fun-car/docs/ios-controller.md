# Android controller on iPad

1. Turn on Bluetooth on both devices. In the iPad Garage, tap **VR / BLE** and allow Bluetooth access. Leave the game in the foreground.
2. Choose **Single View** for one screen or **Stereo VR** for a headset. The iPad starts in Single View and remembers your choice.
3. Open [VR Controller](../../vr-ble/controller/README.md) on Android, grant nearby device access and choose the code displayed on the iPad.
4. In **Controls**, tap the left half for Metro City or the right half for flight. Swipe to change the vehicle or flyer, then tap the selected side to start. See the [driving and flight controls](../README.md#vr-driving-and-flight).

Returning to the Garage or sending the iPad game to the background stops the Bluetooth session. Reconnect from Android after reopening the selection screen or returning to the game. If the iPad reports that Bluetooth access is required, open **Settings → Privacy & Security → Bluetooth** and enable **What the Fun Car**.

## Build the iPad game

Use Xcode, Godot 4.7 stable and its matching iOS export template. Run these commands from `what-the-fun-car/` to prepare the native plugin headers once.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
mkdir -p build/ios-headers
curl -fsSL https://codeload.github.com/godotengine/godot/tar.gz/refs/tags/4.7-stable -o build/ios-headers/godot-4.7.tgz
tar -xzf build/ios-headers/godot-4.7.tgz -C build/ios-headers
python3 -m pip install --target build/ios-headers/scons scons==4.9.1
```

If you already have a Godot 4.7 source checkout, set `GODOT_SOURCE` to that directory and skip the download and extraction. The build script also accepts SCons from the active Python environment.

```sh
python3 tools/build_ios.py --release
```

Use [the iOS build script](../README.md#ios-build) for signed and unsigned builds. It compiles the Swift peripheral and Godot bridge, adds the `WtfcBleHost` plugin during export and includes the iPad Bluetooth permission description. Keep `plugins/WtfcBleHost=true` in the iOS export preset. For Bluetooth pairing, use a physical iPad.
