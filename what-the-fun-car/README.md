# What the Fun Car

Godot 4.7 / GDScript racing prototype for iPad, with desktop controls for development.

Product requirements: [SPEC](docs/SPEC.md). Broad extension ideas: [ROADMAP](docs/ROADMAP.md). Near-term work packages, aye task IDs and agent entry points: [PLAN](docs/PLAN.md). Current continuation context: [handoff](handoff.md).

Version 0.1 has one pickup, a 1.1 km closed circuit, four paint colors, first-person and chase cameras, acceleration, braking, controllable drift, physical barriers and cones, a minimap, ordered checkpoints, and a local best-lap record. Engine, tire and wind audio accompany collision impulses and body movement.

## Run

Open `project.godot` in Godot 4.7 and press Play, or run from this folder:

```bash
godot --path .
```

Press **DRIVE** or Enter. Pause opens Resume, Restart, Calibrate and Paint.

| Action | iPad | Desktop |
| :--- | :--- | :--- |
| Steering | Rotate the tablet like a wheel | A/D or arrow keys |
| Accelerator | Right-side GO pedal at thumb height | W / Up |
| Brake | Left-side BRAKE pedal at thumb height | S / Down / Space |
| Camera | Camera button | C |
| Pause / resume | Pause / Resume | P / Esc / Enter |
| Restart | Pause → Restart | R |
| Center the wheel | Pause → Calibrate | T |
| Change paint | Pause → Paint | Pause → Paint |
| Simulate device roll | Uses real gravity | Hold Q/E |
| Reduce camera movement | — | M |

At speed, steer and tap the brake or lift off the accelerator to initiate a slide. Counter-steer and straighten the wheel to regain grip. Holding the brake stops the car even when the accelerator remains pressed.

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

The game smoke drives the real physical circuit through the normal input actions and writes its test record under `build/`. Normal play saves `circuit_record.cfg` under Godot's per-application user-data directory.

Fast fixed-FPS runs can emit audio-resource cleanup warnings at process exit. A game-free reproduction and the observed timing limits are recorded in [verification](docs/verification.md).

## Project files

| Path | Contents |
| :--- | :--- |
| `scripts/` | Vehicle, track, motion input, cameras/race state, HUD and audio |
| `assets/` | Included car, textures and audio |
| `docs/` | Requirements and source research |
| `tests/` | Direct runtime verification |
| `tools/` | iOS build and preview capture |
| `third_party/` | Original license notices |

The extension blueprint records 36 directions, including more vehicles and maps, AI, optional items, working-vehicle missions, rally/off-road, free driving, ghosts, replays, multiplayer, editors and mods. Near-term slices have work packages; distant design details remain open. Source code is MIT; included third-party material retains its own license. See [asset credits](ASSET_CREDITS.md).
