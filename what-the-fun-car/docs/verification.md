# Port Alder vehicle landing and takeoff

The desktop flight cycle runs at fixed 60 Hz. Each case starts in Garage → Fly. Approach fixtures place the vehicle near the case location at cruise speed. Control events then drive the approach, contact, taxi, braking and flight. The touch cases inject landing, GO, BRAKE and takeoff contacts into the viewport.

- Airplane touched down at 22.58 m/s, took the taxiway into town, stopped, reversed, turned and drove forward again. One touchdown step traveled 0.38 m and the camera traveled 0.38 m. Paint, exterior, audio playback and ground momentum survived the handoff.
- The hangar tests recorded harmless contact, damage, a fatal strike, repeated contacts after separating on the ground and a hit in the same physics update as landing. A damaged Airplane reached 6.38 m/s after 55 acceleration ticks. The repaired aircraft reached 8.25 m/s with the same input.
- Rolling takeoff was exercised with Airplane and Rally Pickup, including a brake abort and a hangar hit during liftoff. The pickup landed on open ground and drove onto the airfield access road. Excavator and Forklift landed and took off with boost. The boost cases exercised pause, abort, retry, restart and a Forklift hangar hit.
- All three birds still flew and respawned after ground impact. The separate Free Drive airfield check taxied into town, and the Free Drive wreck check passed 35 assertions.
- Injected tabletop gravity preserved the camera roll and HUD edge at touchdown. The check also exercised tilt steering, centring and switching edges after raising the device. A hangar overflight showed altitude above ground. A pitched Rally Pickup touchdown waited for the road body to clear the runway.
- A low, level approach offered **LANDING** beside GO and stayed airborne until a fresh tap or **F**. The action disappeared above range and over the sea. The next qualifying approach accepted a fresh press after ignoring a held key or an earlier touch release. At 1 m above the runway, the Airplane slowed while keeping its gear clear and then touched down at about 23 m/s. An approach descending faster than it could safely arrest stayed unavailable.

CoreDevice installed and launched signed Release 0.5.0 (19) on Pp’s eighth-generation iPad running iPadOS 26.7.3. The bundled game pack passed all 58 desktop checks for landing eligibility, input, low approaches and impacts. Physical iPad handling and audio observations are pending. The flight logs, native build and device receipts are under `build/flight-cycles/`.

Run the flight cycle from this project directory.

```sh
godot --headless --fixed-fps 60 --path . --script res://tests/flight_cycle_smoke.gd
```

The fleet run used the same Alder Airfield runway for all 32 vehicles. The landing columns show the target speed, maximum descent rate, and maximum pitch, bank and slope. A qualifying surface has a continuous gear footprint within the slope limit. The speed readings and the distance from rest to established climb are measured with level runway support and full third-tier acceleration. The four aircraft had 246–311 m of runway remaining at established climb.

| Vehicle | Takeoff | Landing target / max descent (m/s) | Pitch / bank / slope (°) | Peak road speed (m/s) | Takeoff threshold (m/s) | Rest to climb (m) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Rally Pickup | Rolling | 16.0 / 3.3 | 8.9/10.0/7.0 | 40.05 | 18.00 | 41.37 |
| Comet GT | Rolling | 19.0 / 3.3 | 8.9/10.0/7.0 | 45.43 | 23.00 | 53.26 |
| Patrol Car | Rolling | 17.0 / 3.3 | 8.6/10.0/7.0 | 46.99 | 20.00 | 43.08 |
| Fire Engine | Rolling | 14.0 / 3.3 | 6.4/10.0/7.0 | 33.07 | 16.00 | 41.58 |
| Ambulance | Rolling | 16.0 / 3.3 | 7.3/10.0/7.0 | 39.34 | 18.00 | 42.24 |
| Box Truck | Rolling | 14.0 / 3.3 | 6.1/10.0/7.0 | 34.58 | 16.00 | 39.77 |
| Road Roller | Rolling | 11.0 / 3.3 | 7.4/10.0/7.0 | 26.60 | 13.00 | 38.10 |
| City Bus | Rolling | 14.0 / 3.3 | 4.9/10.0/7.0 | 31.98 | 16.00 | 42.92 |
| Parade Tank | Rolling | 13.0 / 3.3 | 6.9/10.0/7.0 | 30.22 | 15.00 | 41.27 |
| Alder Vale Locomotive | Rolling | 12.0 / 3.3 | 4.0/10.0/7.0 | 29.16 | 14.00 | 38.66 |
| Airplane | Rolling | 23.0 / 3.4 | 10.0/8.0/4.0 | 38.12 | 22.00 | 59.30 |
| Biplane | Rolling | 21.0 / 3.1 | 9.0/7.0/4.0 | 38.14 | 21.00 | 54.61 |
| Twin Turboprop | Rolling | 24.0 / 3.0 | 8.0/6.0/3.0 | 38.06 | 24.00 | 69.04 |
| Jet Airliner | Rolling | 26.0 / 2.8 | 7.0/6.0/3.0 | 37.96 | 26.00 | 80.24 |
| Passenger Van | Rolling | 16.0 / 3.3 | 6.5/10.0/7.0 | 37.82 | 18.00 | 43.44 |
| Family SUV | Rolling | 17.0 / 3.3 | 7.1/10.0/7.0 | 41.00 | 19.00 | 44.16 |
| City Hatch | Rolling | 17.0 / 3.3 | 9.8/10.0/7.0 | 42.51 | 19.00 | 42.78 |
| Family Sedan | Rolling | 17.0 / 3.3 | 7.0/10.0/7.0 | 40.81 | 19.00 | 44.24 |
| Flatbed Tow | Rolling | 14.0 / 3.3 | 5.3/10.0/7.0 | 34.35 | 16.00 | 40.03 |
| Mail Van | Rolling | 16.0 / 3.3 | 9.2/10.0/7.0 | 40.04 | 18.00 | 41.37 |
| Baggage Tug | Boost | 7.5 / 2.8 | 10.0/10.0/7.0 | 9.85 | 6.00 | 12.59 |
| Refuse Truck | Rolling | 13.0 / 3.3 | 5.4/10.0/7.0 | 30.99 | 15.00 | 40.17 |
| Street Sweeper | Boost | 7.0 / 2.8 | 9.5/10.0/7.0 | 8.87 | 5.50 | 11.73 |
| Snowplow | Rolling | 14.0 / 3.3 | 6.2/10.0/7.0 | 32.71 | 16.00 | 42.18 |
| Bucket Truck | Rolling | 14.0 / 3.3 | 5.9/10.0/7.0 | 33.43 | 16.00 | 40.93 |
| Mobile Crane | Boost | 10.5 / 2.8 | 5.1/10.0/7.0 | 13.74 | 9.00 | 20.04 |
| Concrete Mixer | Rolling | 13.0 / 3.3 | 5.6/10.0/7.0 | 31.74 | 15.00 | 39.23 |
| Excavator | Boost | 4.2 / 2.8 | 9.2/10.0/7.0 | 5.87 | 3.00 | 7.41 |
| Forklift | Boost | 5.5 / 2.8 | 9.6/10.0/7.0 | 7.68 | 4.00 | 8.99 |
| Farm Tractor | Boost | 10.5 / 2.8 | 7.9/10.0/7.0 | 13.28 | 9.00 | 19.23 |
| Broadcast Truck | Rolling | 13.0 / 3.3 | 5.9/10.0/7.0 | 32.48 | 15.00 | 38.47 |
| Offroad Pickup | Rolling | 16.0 / 3.3 | 8.9/10.0/7.0 | 40.05 | 18.00 | 41.37 |

# Fleet, circuit opponents and Tailwind

Godot 4.7 ran the integrated game at `ec41dd4` on 2026-11-19. The Garage offered 31 vehicles. Each of the 20 working vehicles completed its own assignment with physical steering and pedals. The duty checks also exercised unsuccessful operations, retry, pause and return to the Garage. The four civilian road trials passed 50 checks. The SUV crossed its crest at 50.70 km/h and the sedan braked to a stop in 12.07 m after crossing at 60.93 km/h.

An independent check used an isolated save with eight earlier circuit results. Across two fresh game processes it passed 622 write-side and 206 read-side checks. These covered five score comparisons per duty, the shorter-time tiebreak, stored rule versions, switching away from running tools and sirens, and reading every prior circuit result. The per-vehicle register and source measurements are under `build/qa/fleet-1911/integration/`.

All 31 vehicles completed Time Trial and Stamp Run on both circuits. Eight groups of laps started with empty race records. A fresh Godot process selected every combination through the Garage and verified all 124 saved results, including raw times, sector times, stamp penalties and best scores. The measurements are in `build/qa/fleet-1911/circuits-final/accepted/124-laps.json`.

Both circuits supported pure and Tailwind races with computer opponents. On Breakwater Bay the fastest Club rival finished in 102.41 s and the fastest Expert rival in 76.85 s. The Tailwind force comparison measured 1.350 times the usual forward drive and an expiry at 120 physics ticks. A separate Red Mesa run combined an Expert field, two successful player ticket uses, touch pedals, tilt calibration, pause, retry and a record reload.

The controls checks passed 70 observations, including simultaneous pedal holds through a screen-edge change and independent release at each finger's original position. The comfort checks passed 42 observations for acceleration, kerb rumble, recovering grip, opposite-direction impacts, audio gain and persistent settings. In-game audio capture identified all three emergency sirens and the fire pump. The player later confirmed three checks on the eighth-generation Pp iPad running 0.5.0 (14). The default and adjusted pedals were reachable with independent brake release, Full and Reduced camera motion were comfortable, and all three sirens were distinguishable through the built-in speakers with the siren button in reach. [Controls](TICKETS.md#t-1b89257d6ba1b514d27c) · [Comfort and feedback](TICKETS.md#t-5cbc89f2b2243b212129) · [Fleet acceptance](TICKETS.md#t-071aa631c8623f18cff8)

On the eighth-generation Pp iPad with iPadOS 26.7.3, an automated XCTest opened the signed Release build, enabled Items, selected one Club rival and started the race. The accelerator brought the pickup to 62 km/h. Pause and Change Event returned to the Garage. The passing test, eight screenshots and device receipts are in `build/qa/fleet-1911/device/`. On the iPad (A16) Simulator running iOS 26.5, native touches enabled Items and an Expert rival, started the race and opened the pause menu. The passing pause test and the Garage captures are under `build/qa/fleet-1911-native/`.

# Civil aircraft and circuit records

On 2026-11-19, Godot 4.7 exercised the original Airplane, Biplane, Twin Turboprop and Jet Airliner through the Garage. Each climbed, descended, turned both ways, hit the ground and returned to flight with the selected model, paint and body kit. Each also reached 50 km/h on the Alder Airfield runway, turned and braked to a stop. The chase and side captures show the biplane’s stacked wings, the turboprop’s two propellers and the jet’s swept wings and underwing engines. The logs, measurements and six-view contact sheet are in `build/civil-aircraft-qa/`.

All 56 combinations of 14 vehicles, two circuits and two race events finished a full lap with three sectors. A fresh game loaded all 56 best scores from an isolated file. The touch-driven Red Mesa Stamp Run retained the first 82.132 s score after an 88.049 s retry. The prototype record and seeded earlier route and rule versions kept their values. On each circuit, crossing the finish after skipping checkpoint 2 produced no record. Falling past the edge returned the car to the selected grid with its clock and checkpoints reset. Results are in `build/game-smoke.json`, `build/swarm-race-acceptance/` and `build/w05-circuits.log`.

Xcode built an unsigned arm64 iPad Debug app. Desktop Godot loaded the app’s bundled game pack and passed all 89 flight and taxi checks using injected input. The source build also passed 47 graphical checks. Physical iPad flight and handling were not exercised in this run.

# Port Alder bird flight

Godot 4.7 passed 103 checks through the Garage flight picker using touch events and simulated gravity. The seagull, pigeon and eagle each climbed, dived and turned both ways. Pausing held the wing pose and position. After a ground impact, the same bird returned to the starting altitude in 1.15 seconds and could flap again. The existing fleet passed 134 checks through the new picker.

The 18.7-second desktop capture in `build/bird-flight-qa/bird-flight.mp4` shows all three birds climbing and gliding at 1024 × 768 and 30 fps. Both pigeon wingtips stay visible through the top and bottom of a straight climbing stroke at 3.6 beats per second. The frame sequence and joint measurements are in the same folder.

The unsigned arm64 iPad Debug build succeeded. A desktop Godot run loaded its bundled game pack, launched each bird, and verified the flight animations, wind audio, vehicle engine audio and asset credits. The game-pack SHA-256 is `b39e5335df9f8cb831fef6c9ac40961c8af89a4f3c2542a789212a67d9b8b872`. Bird flight has not been exercised on a physical iPad.

# Vehicle fleet, flight and Alder Airfield

Godot 4.7 passed 123 checks through the Garage and pause controls. All 11 vehicles flew with the same painted, equipped model used on the ground. Reloading the game restored each vehicle’s paint and body kit alongside existing race and dispatch records. The pickup, locomotive and airplane flew through a cloud bank and beacon, hit the island on a dive and respawned. The motion checks covered both landscape orientations with injected gravity.

All 44 combinations of vehicle, circuit and event completed a full lap with three sectors. The race checks compared each score and reloaded all 44 best results in a fresh game. The legacy rolling-lap record survived. This run’s per-race results are in `build/swarm-race-acceptance/previous-44.json`.

On Port Alder, the airplane taxied 279.7 m from the runway onto the town road with zero impacts. The locomotive accelerated to 40 km/h on Market Street. With the same two-second throttle input, the road roller reached 31 km/h and the box truck reached 51 km/h. The original railway passed 148 checks. The desktop OpenGL capture includes a six-second bus flight video and screenshots of the airplane and locomotive on the ground.

The unsigned arm64 iPad Debug build succeeded. Its bundled game pack matches the export, SHA-256 `7eb4dbcd3cc83c6f3ec7863d478a697cbeffa5ee101be5b258d8d2b2efd60a03`. Flight frame times on a physical iPad remain unmeasured for this build. Local results are in `build/flight-fleet-qa/` and `build/fleet-preview/`.

# Alder Vale Railway, 0.5.0 (10)

Pp’s eighth-generation iPad installed and launched the development-signed arm64 Release. CoreDevice returned version 0.5.0 and build 10 for `com.changyow.whatthefuncar`. The signed iPad and Simulator Release apps contain the same game pack, SHA-256 `2d37cf736717dda4ba32b8439c2bfd9b0eceb53f3fb545e59e42c84587b019ec`.

On the native iPad Simulator, XCTest boarded the train, changed West Point between Orchard Line and Kiln Cut, accelerated to 7 km/h, braked to zero, paused and resumed at the same distance, then returned to the Garage. A second test on the same release used two fingers on GO and POINTS. The board changed from Orchard Line at rest to Kiln Cut at 2 km/h. Screenshots and results are in `build/qa/alder-rail-native/`.

A separate Simulator capture logged incoming touch events with the same Release engine, railway HUD and routing code. While finger zero held GO, the native test driver sent two distinct POINTS presses on finger one. Both toggles reached the turnout and left the throttle held. A calibrated gesture delivered one press and one release for each contact, selected the alternate branch once and kept accelerating after the points finger lifted. Both sequences are in `build/qa/alder-rail-input-probe/`.

| Check | Observed result |
| --- | --- |
| Rail alignment | Six segments total 2,791.43 m. The two inner lines cross twice near x = ±123.4 m, z = 0. Each stays on its original edge at both crossings. |
| Points and train | All eight route choices passed. The locomotive and coach follow the chosen branch while straddling a turnout, including when reversing. Trailing points align before the vehicle centres enter and keep their alignment after clearance. The complete route checks ran 16 km in each direction. |
| Cab and observation views | Known gravity and angular-rate inputs exercised side and vertical looking, centring, near-flat holds and both landscape bottoms. Camera vectors confirmed the look direction in both gears and views. |
| Garage and controls | The 148 railway observations passed, including accelerating, braking, rejecting a shift in motion, pause, restart, returning to the previous Garage selection and entering Free Drive. Viewport touch events held the pedal through a 180° HUD flip, threw the points with a second finger and released each contact independently. Disabling branch selection in an isolated test copy produced eight failures. |
| Scenery and sound | Native Mac OpenGL captures show both positions of the same turnout from 20 m, the working cab, observation coach, orchard, harbour and station. Four original PCM streams passed playback checks. The windmill's rotation stopped on pause. |
| Roads | All 20 course, car and race combinations completed and reloaded their records. The three dispatch calls completed. Port Alder passed 106 checks, and the motion regression retained the 120° bottom-edge threshold. |

Runtime output and device receipts are in `build/alder-rail-release/`. The rail-specific test produces `build/railway-smoke.json`. [Interactive rail atlas, pictures and sound](alder-vale-railway.html)

# Low-speed steering, 0.4.2 (9)

Pp’s iPad received and launched development-signed Godot/Xcode Release 0.4.2 (9). CoreDevice read back the installed version. The signed arm64 app and the Release Simulator app share game-pack SHA-256 `c0c67c33237f7bb370bdbe49fb339411c94c8d48ac943969a1a2e0aa498441ad`. The 0.4.2 Garage tab in the report is a native screenshot of this installation.

A dedicated iPad (A16) Simulator ran the same release pack. Native touch entered Market Square from the Garage, held GO, braked, paused and resumed. The UI test completed with one pass and zero failures. The result bundle is `build/qa/port-alder-native/native-hid.xcresult`.

All five cars completed four direct Jolt measurements at approximately 2.7 m/s. Each run used throttle control to maintain speed, one full turn to settle, and another full turn for the circle fit. The direction of yaw reversed with the gear. Left and right diameters matched within 0.001 m. [Turning table and street-width guide](port-alder.html#steering)

| Car | 0.4.1 forward centre diameter | 0.4.2 forward | 0.4.2 reverse |
| --- | ---: | ---: | ---: |
| Rally Pickup | 14.20 m | 7.85 m | 7.85 m |
| Comet GT | 14.20 m | 7.23 m | 7.23 m |
| Patrol Car | 11.62 m | 6.51 m | 6.51 m |
| Fire Engine | 23.96 m | 11.44 m | 11.46 m |
| Ambulance | 16.67 m | 8.98 m | 8.99 m |

A separate first U-turn from straight travel tracked all collision-body corners to 180 degrees of yaw. The pickup occupied 10.301 m and the fire engine 14.630 m. The pickup fits a clear 11 m strip when positioned toward the outside before turning. At 15 m/s and 35% steering, the pickup and fire engine cruising radii differed by less than 0.001 m between the old and tuned drivetrains.

The 20 original race combinations completed and reloaded their records. All three duties completed. The updated car passed the island's 106 headless checks and drove a 1.72 km loop through all three districts. Evidence is in `build/turning-tuned-0.4.2.json`, `build/turning-baseline-0.4.1.json`, `build/turning-cruise-comparison.json`, `build/first-uturn-0.4.2.json` and `build/turning-release/`.

# Port Alder, 0.4.1 (8)

Pp's eighth-generation iPad reported bundle `com.changyow.whatthefuncar`, version 0.4.1, build 8, after installation and launch. The preceding 0.4.0 (7) used the Godot Debug template and Xcode Debug. Build 8 uses the Godot Release template, Xcode Release and an Apple Development signature for direct device installation. The exported arm64 engine archive matches the official release template by SHA-256. The independently built device and Simulator game packs share SHA-256 `8dd182c2c8b2e62dce08bf94b4e0700674911239824cc8d09e9690583ee78568`. [Street map, collision photographs and physical iPad footage](port-alder.html)

| Check | Observed result |
| --- | --- |
| Road network and scenery | All 79 street vertices form one connected network with 55 junctions and 10,399.5 m of roads. The 77 building footprints and 80 orchard trunks clear the pavement. Six cleared lots hold drum triangles or tire slaloms. |
| Obstacle density | 803 movable bodies cover all 17 streets and several yards. The original 37 left eight streets empty. The largest measured along-road gap in the new layout is 39.12 m. Sampled cross-sections leave at least 6.21 m on one side for a bypass. Physics shape queries at all 803 starting poses found no overlap with fixed structures. |
| Driving and collisions | The pickup drove 1,718 m from Market Square through Orchard Lane and Cannery Row and back. Throttle contact with a house stopped the car. Reverse took it 4.73 m clear. Native Jolt impacts dislodged each of the five loose-object types. Their rendered poses followed their physics bodies and reset together. |
| Garage and records | All five cars entered town and reversed, and the three responders operated their sirens. Pause froze moving props, driving beyond the island recovered the car, and leaving Free Drive preserved the race save byte for byte. The race regression completed all 20 car/course/event combinations. Dispatch completed all three duties. |
| Direct engine checks | The headless run passed 106 checks. The OpenGL run passed 116, including the ten checks that read GPU-backed MultiMesh instances. |
| Physical iPad | The 0.4.0 native touch run opened Free Drive, accelerated, braked, paused and resumed. On 0.4.1 the player was already driving when the Garage-start automation attached. Its Garage prerequisite timed out before any touch was sent. The on-device footage records actual play across all three districts, with first-person and chase views. A separate live screenshot shows 3.06 km and 92 km/h. |
| Rendering | In a continuous 12-second excerpt of the physical town drive, 359 consecutive frame transitions all changed visibly in the 30 fps recording. Nine device-wide Core Animation samples during the Release play session returned 58–60 fps. The player also switched to Red Mesa during that session. The recording and Core Animation sample cover different intervals. On a fixed set of desktop views, batching 803 props reduced their draw calls from 868 to 83 in Market Square, 674 to 57 at the cannery, and 567 to 49 in the orchard. |

Local evidence is in `build/port-alder-smoke.json`, `build/port-alder-smoke-headless.json`, `build/port-alder-report/` and `build/qa/port-alder-native/`.

# iPad gravity and all-vehicle reverse, 0.3.3 (6)

The signed update was installed and launched on the eighth-generation Pp iPad. CoreDevice read back 0.3.3 build 6. [Illustrated before/after and native reverse capture](coast-dispatch.html#ipad).

| Test | Direct observation |
| --- | --- |
| Physical iPad before | In 0.3.1, a same-frame capture returned raw gravity (−8.154, −1.096, −5.337) m/s² and a clockwise camera roll of 82.35°. The native screenshot showed a readable garage ticket and a sideways lighthouse. |
| Physical iPad after | With the iPad-axis correction, a second same-frame capture returned (−6.563, −0.134, −7.286) m/s² and a counterclockwise camera roll of 1.17°. The lighthouse stood above the track, with the original HUD edge still selected. Replaying this second vector through the old equation gives 88.83° clockwise. The shots were taken at slightly different physical tilts. |
| Native Simulator UI rotation | A fixed-landscape iPad Simulator rendered both revisions with device-axis gravity injected at the engine boundary. Originally −30° held and −31° flipped. In the corrected 23-sample sweep, the image and HUD telemetry agreed for both directions. 30°, 31°, 90° and exactly 120° held. At 121° the HUD flipped once, held through 180° and the return to 60°, and switched back at 59°. The level camera roll was 0°. |
| Reverse in every mode | The baseline failed gear visibility and shifting in all ten car/race-mode combinations. The corrected regression physically drove all five vehicles in Time Trial and Stamp Run plus all three duties. It checked backward travel across the start line, braking, returning to forward, moving-shift rejection, pause/resume, retry reset and an inverted touch. All 13 selections passed, and all 20 forward race combinations and the three duties still finished. |
| Native Simulator reverse | A UIKit touch test started a Rally Pickup Time Trial, selected R, held GO, braked and reselected D. The speedometer showed 5 km/h and physics telemetry measured 1.107 m of backward displacement. XCTest reported one pass and zero failures. |

Raw photo/measurement pairs and an independent native screenshot of the installed 0.3.3 shipping app are in `build/qa/pp-gravity-physical/`. The simulator sweep is in `build/qa/pp-gravity-sim/` and native reverse evidence is in `build/qa/pp-gear-sim/`. The physical sampling tool and the simulator input injector were present only in measurement copies. The installed shipping pack SHA-256 is `38b555830376987b209cbcc8ee54518891fd6d1bb43a905ac950a1d39e16e211`.

# Landscape bottom edge 0.3.1

The eighth-generation Pp iPad received the signed 0.3.1 (4) update and CoreDevice launched it. An on-device bundle query confirmed the installed version. Its fixed landscape orientation starts with the Home button on the right.

The Godot motion smoke used gravity samples in both directions over two turns. At 120° the original bottom stayed selected, at 121° it switched, at 60° on the return it stayed switched, and at 59° it switched back. It also checked an inverted first reading, flat posture, calibration, a centered wheel at 0° and 180°, continuous camera alignment, the real HUD and a press and release on the inverted accelerator. A separate viewport input run verified pedal holds across the flip, independent release, rotated menu buttons and resizing. All three dispatch missions passed again. The angle checks used injected motion. Hand rotation on the physical iPad is the player trial.

# Coast Dispatch 0.3 verification

Verified on 2026-11-18 with Godot 4.7. [Open the illustrated report and siren player](coast-dispatch.html).

| Check | Observed result |
| --- | --- |
| Duties from the garage | Ordinary throttle, brake and steering inputs completed Parade Escort in 25.50 s, Dock Fire in 26.87 s and Smooth Transfer in 27.93 s. One deliberately held hard brake counted as one rough event in the ambulance. A separate rendered run delivered a patient with zero rough events. |
| Working rules and records | Reaching a junction alone accrued convoy delay without clearing the junction. Running the pump while facing away accrued waste without extinguishing a fire. Work at the starting grid was rejected. Only completed duties wrote records. A slower, smoother ambulance run displaced the quicker rough run. Equal-quality parade runs retained the faster time. All three duty records survived reload alongside the seeded race result. |
| Race compatibility | All five vehicles physically completed Time Trial and Stamp Run on both circuits. Twenty separate records reloaded. The three responders could sound their sirens during test drives. The original two cars retained their prior performance and the legacy rolling-lap entry. |
| Vehicle geometry and handling | The procedural police, fire and ambulance bodies measure 2.00 × 1.70 × 3.72 m, 2.27 × 2.76 × 5.01 m and 2.09 × 2.41 × 4.38 m (width × height × length). All wheel bottoms meet the ground plane. From 18 m/s, full braking took 6.66 m, 8.41 m and 11.62 m respectively. The maximum reverse speed measured on the fire engine was 11.98 km/h. |
| Inputs and scene resets | The duty smoke checked a stopped D/R shift, rejected moving shifts, physical reverse, braking, pump lock under throttle, reset to forward, split camera modes, pause/resume and fresh targets on retry. Synthetic screen contacts operated a side button while another contact remained on a pedal. Three different service stamps and unobstructed chase/result views were checked on desktop OpenGL. |
| Siren and pump audio | Godot played and looped the three embedded WAVs and pump, stopped the old stream on vehicle changes and routed mute/level exclusively to the Siren bus. In an anonymous spectral identification test, A matched the fire engine’s long tone and paired pulses, B the patrol car’s four repeated rises, and C the ambulance’s evenly alternating tones. All matched the hidden key. The samples measure −18.00 to −18.01 LUFS. This check used signal analysis. |
| iPad and report | Xcode built unsigned arm64 device and x86_64 Simulator apps, both version 0.3.0 (3). Native iPad (A16) Simulator touches exercised vehicle selection, Take Call, siren switching, pause, mute, resume and acceleration. Offline Chrome at 390 px and 1,440 px loaded all five embedded illustrations, enlarged each gameplay picture, played all three sirens and completed the blind audition controls. |
| Cold launch and upgrade | An imported 0.2 checkout at `934b1b8` kept its existing Godot cache during upgrade. Running `Play.command` imported the 0.3 assets, then completed all three duties and verified the siren streams. A second, fresh 0.3 copy imported and launched the main scene through the same command. Both exited successfully. |

On the eighth-generation Pp iPad running iPadOS 26.7.3, CoreDevice installed and launched the development-signed game and read back version 0.3.0 (3). The signed arm64 app has the same game-pack SHA-256 as the verified Simulator and unsigned device builds, `239c610912d2f0305c3ce74e2429f54fb4652af01ccc225fde5a700046814d9f`.

A Simulator XCTest that held GO and tapped Siren in Time Trial delivered two complete second-finger down/up pairs for one synthesized tap. The HUD fired twice and returned to its previous state. An isolated native trace captured both pairs. The engine-level three-contact check passed with one toggle per tap and independent pedal release. Physical two-finger siren operation has not been measured.

Desktop evidence is in `build/game-smoke.json` and `build/dispatch-review/`. Native XCTest evidence is in `build/qa/responder-native/`. Physical iPad speaker listening, motion sensing and hand comfort remain open.

# Postcard Rally 0.2 verification

Verified on 2026-11-18. The [offline illustrated report](postcard-rally.html) contains the rendered game, route diagrams, a 13-second recording with game audio, times for the eight physical laps and a native Simulator screenshot.

| Check | Observed result |
| --- | --- |
| Courses and car classes | Godot drove both courses with both cars through normal throttle, brake and steering input. Breakwater Bay measures 1,101.98 m and Red Mesa measures 973.79 m. The four-second full-throttle test reached 111.03 km/h in the pickup and 134.46 km/h in the Comet. |
| Time Trial and Stamp Run | All eight course/car/event combinations finished with three positive splits summing to the lap time. Two Bay stamp runs collected three gates. Two Mesa stamp runs deliberately missed all three and added exactly 15 seconds. A separate rendered Mesa lap missed gate two and scored 1:12.10 from 1:07.10 of driving. |
| Validity and storage | An early finish crossing produced no result. Eight independent records survived a fresh game instance, with the old rolling-lap section preserved. A slower retry showed the sector difference and retained the faster personal best. Paint and reduced camera motion survived reload. |
| Driving and feedback | The original injected-gravity and car-physics checks passed. Both cars stopped under combined accelerator and brake, recovered from drift, and produced directional impacts. Actual cone contacts moved a cone on each course and restart restored their positions. A rendered Comet slide displayed wheel tracks, smoke, and 105 km/h. |
| Native iPad builds | The unsigned Debug arm64 device app and x86_64 Simulator app identify as 0.2.0 (2), device family 2. The iPad (A16) iOS 26.5 Simulator rendered the game at 2360 × 1640 with a native-resolution HUD. |
| Native input | Native XCTest taps on the installed release selected the course, car and event, started driving, switched cameras, paused and returned to the entry ticket. A targeted run accelerated to 42 km/h, braked to 0, changed camera motion to Reduced, restored Full and returned to the selected event. |
| First launch and report | Two fresh source copies imported the assets sequentially and launched the main scene from Play.command. The HTML report loaded offline in Chrome at 1440 and 390 px, switched courses, opened full-size pictures and played its embedded H.264/AAC recording. |

Record and image evidence is under `build/game-smoke.json`, `build/postcard-preview/`, `build/postcard/` and `build/qa/postcard-native/`. The final native evidence is in `release-native.xcresult` and `release-controls.xcresult`. The first harness misread a combined speed/unit string and a camera control label. The targeted retest recognized the speed with its unit, tapped the observed pause-button coordinates and verified each resulting state on the same installed binary. The installed Simulator PCK and both build products have SHA-256 `29526bdffee114ece48fcf1a8fe1b4a134412c6ae27f8510df1aec06bd3b48e4`. The real-time behavior of the Intel Simulator varies with host load. One intermediate cold launch needed about 125 seconds to show the grid. Physical iPad sensor alignment, grip, audio and frame times still require a device session.

A cold headless import using Godot’s parallel importer crashed in a worker thread. Sequential import completed on fresh project copies. Driving loops start when the race becomes active, fade to a stop on pause and restart on resume. Two fresh imports, launches and grid exits and the complete race smoke exited cleanly. The earlier audio-only shutdown reproducer is described below.

# Version 0.1 archive

Checked 2026-11-18 with Godot 4.7 and Xcode 26.5.

| Check | Observed result |
| :--- | :--- |
| Gravity projection | Passed injected gravity angles through 360°, crossing 180°, independent calibration, and fully flat posture |
| Vehicle runtime | Acceleration, 144.7 km/h speed limit, brake priority, drift/recovery, reset and wall collisions passed |
| Physical circuit | Completed a full 1,102.7 m traversal in 79.3 simulated seconds through normal input actions; ordered checkpoints and isolated saved record passed |
| Track collision surface | 5,510 road and barrier ray checks passed |
| HUD multitouch | Both pedals, independent releases, expanded hit margins and release-on-disable passed at three viewport sizes |
| Rendered runtime | 40 engine-event checks passed; start, camera, pause/resume momentum, reset, calibration, paint, collision and feedback exercised |
| Tablet aspect ratio | 1024×768 window / 1280×960 logical view verified; pedal centers at 55% height, with 160×190 logical touch areas |
| iOS compilation | Unsigned arm64 Debug app built successfully, iPad device family, iOS 14 minimum |
| iPad Simulator compilation | Unsigned x86_64 Debug app built successfully with the Simulator SDK 26.5, iPad family and iOS 14 minimum; separate artifact and build log |
| Native Simulator installation and launch | Passed on iPad (A16), iOS 26.5; full-screen landscape game captured |
| Native Simulator start and pedals | Passed true-ready DRIVE, visible GO acceleration to 54 km/h, BRAKE to zero, pressed textures and eventual release |
| Native Simulator acceptance | All 14 required cases passed: native start/pedals, views, pause/resume momentum, reset, paint/calibration, simultaneous inputs/independent releases, layout and bounded health |

The rendered desktop runtime checks injected actual Godot keyboard/mouse events. Native macOS focus and event delivery were not established because the UI automation tool could bind only the Godot Project Manager. Physical iPad grip, sensors, multitouch, performance and device execution remain deferred.

Simulator identity is `314C0B96-587F-4542-BEEA-0FD34FC5A9BE`, with a 1180×820-point game view. Raw framebuffer and XCTest image orientation vary; retained manifests identify the original captures. Tests use native XCTest synthesized touches, without game accessibility queries, Godot event injection or product debug controls. An isolated UIKit counter recorded actual touch locations and established the interface-Right coordinate transform `(x,y) → (820-y,x)` for this target. Boundary evidence is in `build/qa/uikit-input-validation/REPORT.md`.

Independent true-ready DRIVE required an actual DRIVE/zero-clock screenshot before one tap and observed the running HUD afterward. Native GO showed 9/28/46 km/h at 5/10/14 seconds held, then 54 km/h after release. BRAKE showed its pressed texture and reduced speed to 33, then zero. Later settled captures show both pedals released. Exact release latency was not measured. Evidence is in `build/qa/simulator-resolution-retest/report.md`, `results.json`, native xcresults and mapped screenshots.

The Simulator uses `rendering/scaling_3d/scale.simulator=0.125`; its 3D scene is coarse while 2D HUD geometry remains native. Physical-device and desktop rendering use the default scale. Across comparable 34-second native cases, race-clock progress increased from 0.14 seconds to 3.86 seconds. These are clock observations, not FPS. Native startup, drawing and responses remain slow; Simulator results do not establish real-time handling or physical-iPad performance. [Godot 4.7 iOS documentation](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_ios.html) limits Simulator rendering to Compatibility.

Original failed accessibility, coordinate, startup-readiness and sky-only probes remain under `build/qa/simulator`, `simulator-native-hid`, `simulator-closeout`, `simulator-final` and `simulator-render-fix`. Framework callbacks and early splash captures were not promoted to gameplay passes. The original sky was restored byte-for-byte. Current source and both final app architectures/platforms/PCK hashes are in `build/final-build-evidence.json`.

The native-interaction prerequisite `t-074b23d289a083e22415` and full native acceptance `t-6941ce1ab7239d9b764a` are closed after primary review of the independent evidence and both final builds. Physical gravity, sensors, grip and performance remain pending. Native startup also reproduced an unsupported `mouse_get_position` display-server error; no crash or causal link to interaction delays was established, and no new error appeared during the bounded acceptance sessions.

The final independent native acceptance is retained in `build/qa/simulator-acceptance/report.md` and `results.json`, with one result bundle per executed method. Moving pause held the displayed clock at 0:18.80; resuming without GO restored 21 km/h from a pre-pause 22 km/h. Paint changed the visible chase car to teal. With both pedals pressed, the car stopped; releasing BRAKE while retaining GO reaccelerated to 13 km/h. The opposite independent-release direction also passed. The installed Simulator executable and PCK match the final build, recorded in `build/final-installed-simulator-evidence.json`. No physical sensor or real-time performance result is inferred from this coverage.

Accelerated headless game runs emit audio-resource cleanup warnings on process exit. A minimal SceneTree containing only a looping WAV player reproduced retained playback objects without game code, Ogg assets or callbacks. Its real-time capped run exited cleanly, as did an accelerated run allowing 200 ms after explicit teardown. These observations support an accelerated-test cleanup-timing limitation; they do not establish the exact engine mechanism or all backends. Completed native rendered QA runs were also clean. No continuing gameplay failure was reproduced.

The bounded diagnostic and complete commands/results are retained in `build/qa/audio-warning/REPORT.md` and `results.json`. No production change was required for that diagnosis.

Generated evidence is in `build/`: `game-smoke.json`, the iOS build log, preview images, and `qa/20261118-desktop/report.md` with per-case results and retained initial failures. These files are not part of source control. Tests save their lap record inside `build/`; normal play uses the application user-data directory.


# Four-station passenger service, 0.5.1 (20)

The `passenger-service-20261127` source is committed as `977ad07` and has railway-script digest `990632fc45c9cd8340d8f333609f331644c7923dc6397775f5dfb1470aedf5ef`; individual hashes are in `build/qa/passenger-service-20261127/source-final.json`. Checks used Godot 4.7 on an Intel Mac and the existing Garage entry.

| Acceptance | Observed result |
| --- | --- |
| A1, A2: notches and input | Keyboard repeat selects once; F1 reaches 5 km/h within one second; F4 to F1 decelerates smoothly; reversing includes an exact stopped frame; braking retains notch and direction. Direct viewport touch and mouse probes cover all 12 notches, clamping, cancellation, emulated-event filtering, press-time coordinates across a HUD flip and independent second-finger actions. |
| A3, A4: route and stops | Forward spawn previews Orchard at 308 m; changing West Points gives Kiln at 369 m; reverse gives East Return at 864 m. Occupied-path previews remain committed. All four stations open at 8 m and refuse at 8.1 m; actual door geometry boards at center and ±1.25 m, and rejects boarding at ±4 m while allowing door opening. East Return includes reverse-facing boarding. |
| A5: first round | Physical-frame notch commands drive Alder → Orchard → East Return → Alder, stopping within 0.18 m of each marker. Fares reach $2, $5 and $9. The Orchard passenger bound for Alder has 57.083 seconds of patience left when the door opens. |
| A6–A8: service boundaries | The standalone service runner passes 27 checks for six seats, first-vacancy/shared 20-second refill scheduling, deferred generation at the open station, fixed destinations, individual deadlines, exact-deadline expiry, fare locking, interrupted transfers and single settlement. An additional direct edge probe confirms that cancelling a timely locked alighter and reopening after expiry pays $0, a refilled Kiln queue remains waiting when six seats are full, and three East Return passengers alight before its queue boards. A driven Kiln trip earns $1; a new session skipping Kiln retains the expired passenger until legal opening and earns $0. |
| A9: lifecycle | Manual pause, independent focus/background notifications and repeated notifications freeze position, selected notch, speed, service time, transfer progress and income until Resume. Restart resets service; Garage preserves the previous road selection and Free Drive entry. |
| A10: desktop rendering | OpenGL captures at all four stopping positions show platform-side Chase views, readable new station signs, white stop lines, amber queue lines, sliding door panels and passenger movement. Alder's original platform, building and canopy remain. Capture positions use a route-location fixture; driven-route evidence is the separate smoke run. |

`railway_smoke.gd` reports **PASS, 289 observations, 0 failures**, exits 0 and writes `build/railway-smoke.json` with zero failures. Its final console is clean of script and runtime errors. `rail_service_smoke.gd` exits 0 with 27 checks and no errors. The ignored evidence directory contains route, geometry and pointer probes and four desktop screenshots.

On the iPad (A16) Simulator, iOS 26.5, one native XCTest passes with zero failures in 222.104 seconds. Native touches enter Railway from Garage, open the door at spawn, show BOARDING and ORCHARD 1, then close the door with the passenger retained. No engine input or state injection is used in this native test. The installed Simulator app is 0.5.1 (20), pack SHA-256 `318dc5216b0f4b9c5462948f31ced732485f0c203710daf8189730bcffd3efe7`. Native receipts, source hashes, screenshots and the XCTest result are under `build/qa/passenger-service-20261127/simulator/`.

Observed Simulator intervals are 59.995 seconds from Railway touch to the parking observation and 36.841 seconds from door touch to the boarding observation; these include OCR/capture overhead. A process sample is dominated by software GLES post-processing. These observations describe this Simulator session's slow response and do not establish hardware latency.

Native iPad/Simulator notch selection and dragging, a stop after motion, second-finger throttle plus POINTS/BRAKE/door, both HUD bottoms and native trip/fare observations remain unverified. The available native harness covers the bounded Garage/door path; headless event mapping and desktop captures provide separate evidence for the remaining behavior. Physical-device build, install and testing are excluded from this run.


The full existing sweep attempted all 39 smoke runners: the two focused railway/service runners above and 37 other scripts. Detailed commands and per-script outcomes are retained in `build/qa/passenger-service-20261127/full-suite/summary.md` and `results.final.tsv`. Road pedal gestures, motion and foreground checks pass. `flight_ground_smoke` requires a renderer and passes in a desktop OpenGL window.

The wider suite is not green. `reverse_smoke` fails 31 Garage-selection assertions across 84 selections on both this source and an isolated archive of baseline `69caf1a`; its baseline console is retained. `port_alder_smoke` fails 17 responder-siren assertions in both headless and graphical modes. Its test uses the work-assignment `CALLS` set, while production permits sirens only for `RaceAudio.SIRENS`; the test and both owning production files are unchanged from the baseline. These are adjacent findings, separate from unavailable verification.

`game_smoke` does not complete within its 180-second bound after printing multiple passing vehicle/event rows. Four successful runners report resource cleanup errors at shutdown: `best_ghost_smoke`, `civic_smoke`, `coastal_trial_smoke` and `dispatch_smoke`. Their functional completion and the cleanup errors are recorded separately.


The required flight-operation runner completes in the final isolated headless run: **965 checks, 0 failures**, exit 0, all seven scenarios passing, with no script/runtime error markers, in 109.935 seconds. Earlier duplicated headless runs had conflicting outcomes, and a graphical rerun timed out; the final run uses the correct headless mode after the competing runners and Simulator app have stopped. Its exact command, source commit and receipt are in `full-suite/flight_cycle_smoke.lead-headless.json`.

Across the 37 wider runners, 30 complete cleanly when including the graphical flight-ground fallback, four complete with the shutdown resource warnings named above, two fail on the adjacent reverse/siren expectations, and `game_smoke` remains incomplete at its time bound. The ticket's required railway, road-pedal and flight-operation smoke paths pass; the native coverage gaps remain separate.
