# What the Fun Car

**Coast Dispatch · 0.3.3** is a Godot 4.7 driving game for iPad and desktop. Drive a patrol car, fire engine or ambulance on a call at Breakwater Bay, or race any of the five vehicles. The [Coast Dispatch illustrated report](docs/coast-dispatch.html) includes in-game pictures and three playable sirens. The [Postcard Rally report](docs/postcard-rally.html) contains footage and maps of the original circuits.

## Run

On this Mac, double-click `Play.command`. On other platforms, open `project.godot` in Godot 4.7 and press Play. From an imported project directory, you can also run `godot --path .`.

Select **Patrol Car**, **Fire Engine** or **Ambulance** on the garage ticket. **Take Call** starts that vehicle's assignment at Breakwater Bay. The diamond on the map marks the next stop. Each Duty Log shows the work completed, elapsed time and quality score. A lower quality penalty wins, with elapsed time breaking ties. Retry starts a new assignment. Change Event returns to the garage.

| Dispatch | Assignment |
| --- | --- |
| Patrol Car · Parade Escort | Lead the fish float through three junctions. Slow below 18 km/h at each line and wait for the float. Driving more than 27 m ahead accrues convoy delay. |
| Fire Engine · Dock Fire | Stop inside each of two marked bays, point the cab at the burning cargo and switch the pump on. An active pump locks the truck. Switch it off to realign. Spray that misses the fire adds waste time. |
| Ambulance · Smooth Transfer | Stop at the medical tent to pick up the patient, drive through both guide markers, then stop at Bayside Clinic and hand off. A hard brake or a side impact with the patient on board adds a rough event. |

To take a responder for a test drive, switch **Event** to Time Trial or Stamp Run, choose a course, then press **Drive**. Each race begins on the start line and ends after one lap through the ordered checkpoints. The finish ticket lists three sector times and offers Retry or Change Event.

| Selection | Options |
| --- | --- |
| Course | Breakwater Bay · 1,102 m coastal circuit. Red Mesa · 974 m canyon circuit. |
| Car | Rally Pickup #07, Comet GT #23, Patrol Car, Fire Engine or Ambulance. |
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
| Toggle emergency siren | Siren | H |
| Use pump / pick up / hand off | Context button above GO | F |
| Change forward / reverse in any car or event | Gear, while stopped | G, while stopped |
| Siren level / mute | Pause → Siren Volume / Mute Siren | Same pause controls |
| Reduce camera motion | Pause → Camera Motion | M or the pause menu |
| Simulate device roll | Uses gravity | Hold Q/E |

Tab moves between menu buttons. Enter activates the focused choice. The left and right arrows cycle a focused selector. At speed, turn and tap the brake or lift off the accelerator to slide. Counter-steer and return the wheel toward center to recover. Holding the brake stops the car even with the accelerator pressed. Paint is saved per vehicle. Siren volume, siren mute and camera motion are saved across sessions. Sirens start on dispatch, stop during work or handoff, and are manually available in races.

## Gravity alignment

Start in landscape with the Home button on the right. Rotate either way. At 90° and exactly 120°, the current long edge stays the bottom. Beyond 120°, the HUD, pedals and steering reference switch to the opposite edge. When turning back, that edge stays selected through 60° from the original starting position. Below 60°, the original edge becomes the bottom again. A held pedal stays active until its finger lifts.

The scene's downward direction continuously follows Earth's gravity projected onto the display, including during an edge change. Steering is centered on the selected landscape orientation. Calibrate adjusts the steering trim independently. With the tablet flat, the last valid orientation is held until gravity projects onto the display again. Desktop Q/E simulates rotation and the same edge switches. A/D steers independently.

In every race and duty, come to a stop, tap **Gear D** to select **R**, then press **GO** to back up. Brake before shifting back to **D**. Starting or retrying an event puts the car in Drive.

iPad body vibration is unavailable. This version uses audio, directional camera impulses, road vibration on screen, body lean, brake lights and tire smoke. The Home-right sensor reading and rendered horizon have been cross-checked on the physical Pp iPad. See [verification](docs/verification.md).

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

The Simulator uses 12.5% 3D render scale while keeping the HUD at native resolution. Physical-device and desktop builds use the default 3D scale. Native acceleration and braking have been verified on the Intel Simulator; its slow software rendering limits timing and handling assessment. Current native coverage and pending checks are recorded in [verification](docs/verification.md). The Pp iPad gravity samples and before/after screenshots are recorded there alongside the remaining physical-device checks.

## Verification

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/motion_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/car_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/game_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/dispatch_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/reverse_smoke.gd
```

Normal play saves `circuit_record.cfg` under Godot’s per-application user-data directory. The runtime checks and capture tool write separate records under `build/`.

The race smoke checks complete sessions, penalty scoring, ordered sector progression, pause momentum and a fresh reload of the isolated records. The dispatch smoke drives three calls and checks early actions, reversing, siren and pump state, retries and quality-ranked records. `tools/capture_preview.gd` uses the same driving inputs to capture both courses under `build/postcard-preview/`.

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
