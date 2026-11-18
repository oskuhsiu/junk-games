# What the Fun Car

**Postcard Rally · 0.2.0** is a Godot 4.7 racing game for iPad and desktop. The [illustrated report](docs/postcard-rally.html) includes gameplay footage, interactive course maps, the two cars and verification results. The [product specification](docs/SPEC.md), [roadmap](docs/ROADMAP.md) and [execution plan](docs/PLAN.md) describe the larger game.

## Run

On this Mac, double-click `Play.command`. On other platforms, open `project.godot` in Godot 4.7 and press Play. From an imported project directory, you can also run `godot --path .`.

Choose a course, car and event on the entry ticket, then press **Drive**. Each attempt begins on the start line and ends after one complete lap through the ordered checkpoints. The finish ticket lists three sector times and offers Retry or Change Event.

| Selection | Options |
| --- | --- |
| Course | Breakwater Bay · 1,102 m coastal circuit. Red Mesa · 974 m canyon circuit. |
| Car | Rally Pickup #07 or Comet GT #23. The Comet accelerates faster and has a higher yaw limit. |
| Event | Time Trial records the driving time. Stamp Run adds five seconds for each of three missed gates. |

Each course, car and event combination keeps its own local best. In Stamp Run the official time includes penalties. Subsequently crossing a sector displays its driving-time difference against the corresponding sector of the stored best. The old rolling-lap record remains in its original `circuit_01` section. The new standing-start sessions use separate entries.

| Action | iPad | Desktop |
| --- | --- | --- |
| Steer | Rotate the tablet | A/D or left/right arrows |
| Accelerate | Right GO pedal | W / Up |
| Brake | Left BRAKE pedal | S / Down / Space |
| Change camera | Top camera button | C |
| Pause / resume | Pause / Resume | P / Esc |
| Restart | Pause → Restart | R |
| Center the wheel | Pause → Calibrate | T |
| Change car color | Pause → Paint | Pause → Paint |
| Reduce camera motion | Pause → Camera Motion | M or the pause menu |
| Simulate device roll | Uses gravity | Hold Q/E |

Tab moves between menu buttons. Enter activates the focused choice. The left and right arrows cycle a focused selector. At speed, turn and tap the brake or lift off the accelerator to slide. Counter-steer and return the wheel toward center to recover. Holding the brake stops either car even with the accelerator pressed. Paint is saved per car, and the camera-motion setting is saved across sessions.

## Gravity alignment

The scene's downward direction follows Earth's gravity projected onto the display plane. Steering calibration changes only the wheel's neutral angle; it does not rotate the scene. Camera motion uses translation rather than decorative roll. Pedal hotzones remain attached to the tablet edges.

Godot 4.7 already remaps iOS gravity into interface coordinates. The project keeps a fixed landscape interface and applies continuous camera compensation independently of steering. When the tablet lies completely flat, the last valid direction is held until gravity has a meaningful projection again. Desktop Q/E simulates scene compensation while keyboard steering stays independent.

iPad body vibration is unavailable. This version uses audio, directional camera impulses, road vibration on screen, body lean, brake lights and tire smoke. Physical sensor behavior still requires the deferred iPad session.

## iOS build

Requires macOS, Xcode and the matching Godot 4.7 iOS export template. All generated files remain under `build/`.

```bash
python3 tools/build_ios.py
```

The default builds an unsigned iPad arm64 app without installation:

```text
build/ios/DerivedData/Build/Products/Debug-iphoneos/WhatTheFunCar.app
```

For a development-signed build, provide your Apple team identifier:

```bash
python3 tools/build_ios.py --sign --team-id YOUR_TEAM_ID
```

Local identifiers are kept in ignored `export_presets.cfg`; `export_presets.example.cfg` contains shareable settings. Development signing and physical installation are separate from the unsigned build.

For an unsigned iPad Simulator build using the current Mac's architecture:

```bash
python3 tools/build_ios.py --simulator
```

The simulator app is separate from the physical-device app:

```text
build/ios-simulator/DerivedData/Build/Products/Debug-iphonesimulator/WhatTheFunCar.app
```

Xcode logs are retained under `build/ios/xcodebuild.log` or `build/ios-simulator/xcodebuild.log`. The simulator option cannot be combined with development signing. Simulator launch and touch validation are recorded separately from successful compilation in [verification](docs/verification.md).

The Simulator uses 12.5% 3D render scale while keeping the HUD at native resolution. Physical-device and desktop builds use the default 3D scale. Native acceleration and braking have been verified on the Intel Simulator; its slow software rendering limits timing and handling assessment. Current native coverage and pending checks are recorded in [verification](docs/verification.md). Physical iPad testing remains scheduled for a later session.

## Verification

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/motion_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/car_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/game_smoke.gd
```

Normal play saves `circuit_record.cfg` under Godot’s per-application user-data directory. The runtime checks and capture tool write separate records under `build/`.

The game smoke checks eight complete sessions, penalty scoring, ordered sector progression, pause momentum and a fresh reload of the isolated records. `tools/capture_preview.gd` uses the same driving inputs to capture both courses under `build/postcard-preview/`.

## Project files

| Path | Contents |
| :--- | :--- |
| `scripts/` | Vehicle, track, motion input, cameras/race state, HUD and audio |
| `assets/` | Vehicle models and bodywork, textures, fonts and audio |
| `docs/` | Requirements, source research and illustrated release report |
| `tests/` | Direct runtime verification |
| `tools/` | iOS build and preview capture |
| `third_party/` | Original license notices |

The extension blueprint records 36 directions, including more vehicles and maps, AI, optional items, working-vehicle missions, rally/off-road, free driving, ghosts, replays, multiplayer, editors and mods. Near-term slices have work packages; distant design details remain open. Source code is MIT; included third-party material retains its own license. See [asset credits](ASSET_CREDITS.md).
