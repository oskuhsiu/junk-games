# What the Fun Car

**What the Fun Car** is a Godot 4.7 game for iPad and desktop. Fly over Port Alder, explore its streets by car, operate a passenger train, race the postcard circuits or take an emergency call at Breakwater Bay. [Railway atlas and illustrated report](docs/alder-vale-railway.html) · [Port Alder island map](docs/port-alder.html) · [Coast Dispatch](docs/coast-dispatch.html) · [Postcard Rally](docs/postcard-rally.html)

## Run

On this Mac, double-click `Play.command`. On other platforms, open `project.godot` in Godot 4.7 and press Play. From an imported project directory, you can also run `godot --path .`.

### F1

Choose **F1** in the Garage or press **F1**. **Solo Practice** starts the clock when the nose crosses the line. Try a later braking point on the 1,185 m straight at Atlas Circuit and compare the three sectors against your best valid lap. All four tyres outside the white lines invalidate the lap. Resetting returns you to the road and waits for a fresh crossing. Open **Pause → End Practice** for lap results.

**Computer Race** starts with three opponents over three laps. Choose one to three opponents, Club or Expert pace, Standard or Energy rules and three or six laps. Hold the throttle as the five red lights come on. Race time starts when they go out. Return a place gained off track within ten seconds of rejoining to avoid a five-second penalty. The first finisher starts a 90-second grace period. Records use final times including penalties, with separate bests for each setup.

| Control | Tablet | Keyboard |
| --- | --- | --- |
| Steer | Tilt after **Pause → Calibrate** | A / D |
| Throttle and brake | Slide up on the right and left pedals | W / Space |
| Shift down and up | − / + | Q / E |
| Toggle reverse at rest | R | R |
| Deploy energy and open the straight wing | Boost / Wing | B / F |
| Change view | View | C |
| Return to the road | Reset | Backspace |
| Pause or resume | Pause / Resume | Esc or P |

**Pause → F1 Controls** previews pedal height, size, opacity and the inward offset of both thumb controls. The outlines show where touches register. **Apply** saves the F1 layout separately. **Cancel** discards changes. **Defaults → Apply** returns to the current road pedal settings with no extra inset.

Automatic shifting and a 0° steering deadzone are the defaults. Change them during practice in **Pause**. A controller uses the left stick and the right and left triggers. A mint outline means Boost or Wing is available. Hold to activate. Amber means the request is unavailable. Lift or brake to recover charge and use Wing on eligible straights. Braking restores corner downforce.

In cockpit view, a short amber strip at a mirror edge warns of a nearby car alongside on that side. On the steering wheel, **LOCK** at the upper left means a front tyre is locking up. Ease off the brake. **SPIN** at the lower right means a rear tyre is spinning. Feed in less throttle.

During practice and six-lap races, tap **Pit** or press **I** to cycle through soft, medium, hard or no change. Select before the final turn. Pit assist follows the right-hand lane, observes the 80 km/h limit, stops for 2.8 seconds and merges back onto the straight. The pit readout identifies the most worn tyre and shows its compound, temperature and wear. It also shows the requested compound, automatic entry, service countdown and when to take over. In-laps and out-laps count without setting a best time. In six-lap races the computer chooses its stop based on tyre wear, lap times and the expected gap when it rejoins.

### Flight

Tap **Fly** in the Garage, then choose your current vehicle or a **Seagull**, **Pigeon** or **Eagle**. Hold the iPad comfortably in landscape as the flight starts over Port Alder. Tilt back to climb, forward to dive, and left or right to bank and turn. Return to your starting grip to fly straight and level.

Use the Garage’s **Car** selector to choose an aircraft before tapping **Fly**. **Airplane** is the original single-engine model. **Biplane** has two stacked wings, **Twin Turboprop** has a propeller on each wing, and **Jet Airliner** has swept wings and two underwing engines.

Climbing makes the birds flap. Level off or descend to watch them spread their wings and glide. The seagull has long, angled wings, the pigeon beats quickly and the eagle takes slow, deep strokes. Vehicles fly with their selected paint and body kit. All can pass through cloud banks and floating beacons.

While airborne in a vehicle, hold **CANNON** on iPad or **G** on desktop to fire bullets. Hits push and break small road objects, and concentrated fire can collapse a building. Vehicles with a game mass below 2,500 use the cannon. Heavier vehicles show **DROP BOMB**. Tap the button or press **G** to release one bomb, then wait for its cooldown before dropping another. Bombs fall with the vehicle’s forward momentum, explode on contact, push nearby objects with a shockwave and leave a blast mark. Aircraft and the locomotive use the same mass rule. Birds have no attack controls. **Pause → Restart** clears projectiles and blast marks and restores the scenery.

Line up with the Alder Airfield runway in a plane, or look for clear, level ground in a car. Fly low enough for **LANDING** to appear by the right pedal position. Tap it on iPad or press **F** on desktop to start the assisted descent. The button disappears when you fly out of range. Keep steering toward open ground, or climb to cancel the approach. After touchdown, use **GO**, **BRAKE** and tilt steering on iPad. On desktop, use **W / ↑** to drive, **2 / 3** for faster gears, **S / ↓** to reverse and **Space** to brake.

Drive forward until **TAKE OFF** or **BOOST TAKE OFF** becomes available in the same spot as the attack button, below the horn icon. Press **F** on desktop or tap the button with a second finger while holding **GO** on iPad. You can brake to cancel before liftoff or continue driving as long as you like. Release and press the desktop accelerator again to climb after liftoff. Impact damage stays with the vehicle through landing and takeoff. A severe impact or a crash into the sea sends the same vehicle back into the air repaired. **Pause → Restart** also restores it.

On desktop, **W / S** or **↑ / ↓** control climb and dive. **A / D** or **← / →** turn. **Pause → Centre Controls** sets a new neutral grip. **Pause → Garage** returns to vehicle selection.

### VR flight

Choose **VR Flight** in the Garage and ride the **Biplane**, **Seagull**, **Pigeon**, or **Eagle** over Port Alder. In **Sightseeing**, the flight follows a route while you look around. In **Head Steering**, look left or right to turn, up to climb, and down to descend. **Remote Control** uses controller inputs for flight while you look around independently. It returns to level flight when control packets stop. The VR selection and pause screens show the installation code and BLE connection status. Look straight ahead during the three-second countdown when starting or resuming to set your neutral view.

On desktop, use the arrow keys or drag with the right mouse button to look around in the side-by-side preview. Press **T** to centre the view. Click **Pause** or press **P / Esc** to adjust interpupillary distance (IPD) and lens distortion in the live preview, then resume or return to the Garage. Optics settings carry over for the current game session.

Run this command from the game directory to capture the desktop OpenGL baseline.

```sh
godot --path . --resolution 1280x800 --script res://tools/capture_vr_baseline.gd
```

The tool captures 20 seconds of default biplane sightseeing and writes screenshots, eye dimensions, and frame intervals to a new run folder under `build/vr-baseline/<window size>/`.

### Android build

Install the matching Godot 4.7 export templates and choose **Project → Install Android Build Template**. Set the JDK 17 path and Android SDK path in Godot’s Android editor settings and use the same SDK and JDK for Gradle. The Gradle template uses Android SDK 36 and build-tools 36.1.0.

In a fresh checkout, copy `export_presets.example.cfg` to `export_presets.cfg`. To keep existing presets, copy both Android sections to your local file and give them the next free preset number. Run these commands from the game directory.

```sh
android/build/gradlew -p android-plugins/wtfc-ble-host assembleRelease
mkdir -p build/android
godot --headless --path . --export-debug Android build/android/WhatTheFunCar.apk
```

The APK is an arm64 Gradle build for Android 8 and later.

Put the Android SDK’s `platform-tools` directory on your `PATH`, then connect an Android handset with USB debugging enabled. List the available serials and replace `SERIAL` with the handset’s serial.

```sh
adb devices
adb -s SERIAL install -r build/android/WhatTheFunCar.apk
```

Open **What the Fun Car** on the handset, then choose **VR Flight** in the Garage. On phones with BLE advertising, allow nearby access if prompted and select the displayed code in the standalone [VR Controller](../vr-ble/controller/README.md).

### Railway

Press **Railway** in the Garage. Pick a train, service, starting station and direction, then press **Drive**. The unified network has 12 surface stations and six underground stations along the tunnel. In order from west to east, they are West Arcade, Library Square, Central Market, Lantern Walk, Garden Court and East Arcade. **Surface Entry** jumps to Acorn Town and **Underground** jumps to West Arcade when the selected service serves that stop. Metro EMU3000 has a teal and silver livery and a top speed of 65 km/h.

In **Free Run**, **POINTS** (F) changes the next available facing turnout. A turnout stays locked while the train occupies it. From Acorn Town, select Kiln West Cut at West Point, then Underground Line at Kiln West to enter the tunnel. At a standstill, use **Switch Ends** or **V** to swap the leading end. F1–F8 drive toward the selected leading end, and R1–R3 provide slow movement in the other direction.

**Underground Shuttle** serves all six underground stops. **Cross-Vale Shuttle** stops at Acorn Town, all six underground stations and Seagull Cape. **Surface Shuttle** runs between those terminals via Apple Mill, Bubble Brook and Woolly Meadow. Each shuttle sets its points, limits start choices to its own stations and stops the train at its terminals. Use **Switch Ends** at either terminal, then use F1–F8 for the return trip. Only passengers with destinations on that shuttle board.

Tap or drag **Throttle** to choose a notch. W or Up adds a notch, S or Down subtracts one, X selects 0, and Space holds **BRAKE**. Stop the leading end near the white line. Within 12 m, the HUD shows how far to move toward or away from F1. The same platform serves both directions. At a standstill, tap the door icon or press **O**. Arriving passengers leave first and waiting passengers board if the coach door aligns with the amber queue line. Opening a door selects 0. Close the door and select a new notch to depart.

Passengers have 150 seconds from completed boarding. A passenger pays $1 after stepping off at their destination on time. Late passengers leave at the next legal door opening for $0. Each platform refills one passenger every 20 seconds while its door is closed.

Tap the minimap or press **M** to open the full network map. The dashed line marks the tunnel. Shuttle routes and terminals are highlighted, and the numbered legend names all 18 stations in English and Traditional Chinese. Tap **Close** or press **M** or **Esc** to return to the controls.

**C** switches between Chase and the leading-end view. Chase automatically switches to the leading end for the tunnel and returns after the train clears. Zoom Chase with **−** / **+**, pinch, the mouse wheel or **-** / **=**. Tilt the tablet to look, or use **A / D** and **I / K**. **T** centres the view and **H / B** sounds the horn. **P / Esc** pauses. **R** resets the selected service at its starting station.

### Road driving

Choose a vehicle in the Garage, press **Free Drive**, then pick a map. **Pause → Change Map** lets you start a drive somewhere else with the same vehicle. The map arrow follows your heading and the odometer shows how far you have driven since your last restart.

From **Rally Pickup**, tap the left arrow on **Car** once to select **Offroad Pickup**. It starts in olive with a grey replacement door. **Paint** changes the painted panels while the primer door, scratches and dried mud keep their colours.

- **Port Alder** has a town, an orchard and a working airfield. From Market Street's first major junction, turn left to cross the orchard hill or right for Cannery Row's dry creek bed. Follow the southern coast road to a fork where a paved switchback and a steeper gravel climb meet at the lookout.
- **Copper Basin** has terraced quarry roads. Follow the haul road around the pit or take the cross-link through the workings.
- **Pine Pass** has a mountain road through evergreen forest. Follow the pass or turn onto the meadow trail to cut across the loop.
- **Sunlit Room** is a giant-scale indoor bedroom with five zones (Block Canyon, Carpet Meadow, Book Mountain Ruins, Under-Desk Valley and Sunlit Windowsill), ten golden relics, climbable wooden ruler ramps, and a panoramic windowsill lookout.
- **Metro City** spans 2.0 × 2.0 km. Roads connect the original city districts to West End, East Shore, Northgate and Southbank. Drive through a one-way roundabout, along diagonal avenues and the curved waterfront promenade, or through park roads and lantern-lit alleys. Watch for traffic signals, moving traffic, pedestrians and parked cars. **Panorama** at Metro Plaza opens Photo Mode.
  - Drive **Metro Bus** or **City Bus** to run one of three routes (M1–M3) across eight stops. Follow the road arrows into the yellow bay on your right and stop facing the direction of travel. Passengers get off before the waiting queue boards. Each passenger delivered to their stop pays $1.
  - Drive **Metro Taxi** and slow down in a roadside hailer’s pickup circle. Slow down again at the marked drop-off to collect a short, cross-city or VIP fare, with tips for fast, smooth trips. Old Town alleys offer shortcuts.
  - The Garage marks **Metro Duty** and **Coast Duty** beside the vehicle picker. Choose a **Metro Duty** vehicle and enter Metro City to receive a work order. Follow Route Assist and use the work button above **GO** at the marked site. After a short wait, dispatch sends another order while you stay in the same vehicle and city.
  - With the **Patrol Car**, stop in the marked response bay and choose **Deploy Officers**. Wait for the witness to board, then drive to the police station and choose **Hand Off Witness** in the marked bay.
  - **Route Assist** shows road arrows, a minimap path and turn prompts. Press **N** or tap **GPS** to toggle it. Press **L** or tap the button below GPS to cycle the bus route, choose a waiting taxi fare or select a landmark in another vehicle.
  - At 30% damage or more, choose **Repair GPS** or press **J** for directions to a reachable shop. You can also drive directly to Midtown Repair or West End Repair with lighter damage. Stop with the whole vehicle in the marked bay and choose **Repair** or press **F**. Press it again to cancel a repair in progress.
  - At 70% damage or more, choose **Call Crane** or press **K** to have your vehicle carried to a repair bay. The crane can pick up a vehicle with a disabled engine. Choose **Repair** after unloading to continue the same drive.
  - Park in the **Metro Driver Entry** bay at Central Terminal and choose **Drive Metro** or press **F**. Serve five elevated stations from West End to East Shore. Use **Switch Ends** at a terminus to drive back. **Pause → Return to Road** brings you back to the parked car while the train resumes automatic service.
- **Alder Vale Railway** starts on Orchard Lane. Follow the road over Orchard Gully Bridge and through Apple Mill Tunnel to the Sunbrook Road crossing. At either crossing, wait behind the stop line while the lights flash or the gates are down. Use **Pause → Restart** to return to Orchard Lane with the same vehicle.

Choose **Ridge Ascent** or **Meadow Run** from the Free Drive map picker to take the Rally Pickup through timed gates. Park the whole pickup inside the finish lines to set a time. In desktop Port Alder Free Drive, a standard controller uses the left stick to steer, the right trigger for throttle and the left trigger to brake.

In Port Alder, pause and choose **Photo Mode** to compose a shot around your vehicle. Drag to orbit, then pinch or use the mouse wheel to zoom. **Show HUD** toggles the instruments. **Back** returns to the pause menu.

On Port Alder, aircraft start on the runway. Use the pedals and steering to taxi south into town. The **Alder Vale Locomotive** and road vehicles start on Market Street. On Copper Basin and Pine Pass, all vehicles start at the trailhead. Use **Garage → Railway** to choose a train, service, starting station and direction.

All 803 loose objects on Port Alder can move or break. A light tap can tip a folding sign or roll a tire. A harder hit folds a cone flat, breaks the sign apart, tears the tire, scatters the fruit and slats of a crate, or crushes a drum. A heavier vehicle delivers a stronger hit at the same closing speed.

Trees in all three Free Drive maps topple in the direction of a hard hit. Try a row of fruit trees in Port Alder, tall spruces in Pine Pass or saguaros in Copper Basin. Larger trees take more force. Fallen trunks stay where they land and can still block your wheels.

Buildings crack where you hit them. Harder impacts can bring down part of a wall or collapse the building and leave a passage through the rubble. Try the sage-green farmhouse northeast of the Alder Orchards barn. Approach its front door from the west at about 65 km/h. A Family Sedan cracks the wall and stops. A Concrete Mixer can break through. The ruins and fallen trees stay in place for the rest of the drive.

At low speed, a fruit crate knocks, an oil drum rings and the two faces of a folding sign clap together. Breaking them makes a different sound. A solid trunk gives a dull thud. A collapsing building ends with a tumble of rubble.

Passing the Market Square direction sign in Port Alder plays the Alder Market Radio jingle and shows a lost-and-found notice once per drive. The notice also appears with audio muted.

Hard impacts crumple your vehicle and reduce acceleration in both gears. The dashboard shows damage below the odometer. At full damage the engine stops and the brakes bring the wreck to rest. The camera pulls back over about two and a half seconds to show the buckled bodywork and stays there until you leave or restart. **Pause → Restart** repairs the vehicle, restores the current map and returns to your selected driving view. To change cars, open **Pause → Garage**, pick a car and tap **Explore**. **Events** returns to the racing garage.

In Port Alder, stop a damaged Family Sedan fully inside the painted **Repair Bay** by Market Square. Press **F** or tap **Repair** to fix partial damage in three seconds. **Pause** holds the repair and **Cancel** lets you continue driving. Repairs keep the current map and odometer.

For a tight turn, slow to about 10 km/h and apply full steering. The pickup follows a 7.85 m diameter circle at its body centre. The fire engine needs 11.44 m. The same maneuver works in reverse. From 12.6 to 36 km/h each car blends into its normal road steering. [Five-car turning measurements](docs/port-alder.html#steering)

Select any of the 20 working vehicles in the Garage. **Take Call** starts an emergency assignment. **Take Job** starts work such as a bus route, a dock delivery, a crane lift or a broadcast link. Follow the diamond on the map and use the work button above GO for the action shown. The Duty Log records work completed, elapsed time and the job's quality measure. Lower penalties win, with elapsed time breaking ties. **Retry** starts the same assignment and **Change Event** returns to the Garage. [Vehicle and assignment guide](docs/FLEET.md)

Choose **Dispatch Shift** under **Event** for any working vehicle and press **Start Shift**. Work orders vary the stops, cargo or equipment called for by the selected vehicle. Finish an order and keep driving while dispatch prepares the next one. Each shift keeps the same vehicle and map. Choose **Pause → Change Event** to leave the shift.

With **Flatbed Tow** selected, advance **Event** from **Roadside Recovery** to **Metro Roadside Tow** and choose **Take Job**. Back up to the disabled coupe, stop and use **Winch** to pull it onto the flatbed. Follow Route Assist through Midtown Repair's entrance to the unload bay. Leave room behind the truck for the coupe, then choose **Unload**.

With **Excavator** selected, choose **Midtown Drain Work** from **Event**. Park between the alignment marks facing each blockage, dig and tip the scoop into its yellow hopper. Use **Stow** and **Hand Over** after both blockages are cleared.

With **Parade Tank** selected, choose **North Ring Range** from **Event**. Aim at the two marked empty practice buildings and use **Fire** or press **F**. Land two hits on each building, then park in the marked bay and use **Hand Over**.

With **Fire Engine** selected, choose **Alley Fires** from **Event**. Stop in either marked Market Passage bay, aim the engine toward its fire and toggle the pump with **F**. Water drains while the pump runs. Refill if needed at Passage Refill, then hand over after both fires are out.

With **Ambulance** selected, choose **Old Town Transfer** from **Event**. Pull up in the marked area beside the patient tent and use **Pick Up**. Drive after the stretcher is aboard. Take the short route through Market Passage or the wider route via Arts Diagonal and Foundry Street. Stop in the marked area at Metro Hospital and use **Hand Off** to roll the stretcher to the clinic. The Duty Log ranks smoother rides first and uses time to break ties.

With **Street Sweeper** selected, choose **Market Cleanup** from **Event**. Lower the right brush with **F** and follow both marked curb strips. Raise the brush and wait at **Pause Work** while pedestrians cross. Return along the marked streets to finish any litter left behind before handing over.

With **Refuse Truck** selected, choose **Night Market Collection** from **Event**. Stop aligned at each marked bin and use the work button to load it. The truck holds two bins. Unload at the transfer station before collecting the third, then return to unload it and complete the job.

With **Bucket Truck** selected, choose **Evening Light Repair** from **Event**. Park in each marked bay and deploy the bucket. Use **GO** to raise it and **BRAKE** to lower it. Match the indicated height, use **Repair**, and stow the bucket before moving on.

With **Forklift** selected, choose **Harbor Pallet Storage** from **Event**. Align the forks with each pallet and pick it up. Place it in its marked low or high rack space, then back out until the forks clear the rack. A misplaced pallet can be picked up again.

With **Mobile Crane** selected, choose **Terminal Equipment Swap** from **Event**. Line up with the bay’s center marks and stop at its line before deploying the supports. Use **GO** and **BRAKE** to slew, then use **Work** to lift or release the equipment when aligned. Move the old unit to recycling before seating its replacement, keep the passenger lane clear, and stow the supports to finish.

With **Box Truck** selected, choose **Exhibition Deliveries** from **Event**. Pull up beside the cargo platform in Harbor Freight Yard and stop. Choose **Load Cargo** to bring all three crates aboard. At each of the three off-street receiving bays, stop beside the platform and use **Deliver Cargo** to unload its crate. Deliver the artifacts to the Arts District, the display stands to Financial Core and the packing material to Transit Quarter in that order. The Duty Log records cargo damage from impacts during the delivery.

| Dispatch | Assignment |
| --- | --- |
| Patrol Car · Parade Escort | Lead the fish float through three junctions. Slow below 18 km/h at each line and wait for the float. Driving more than 27 m ahead accrues convoy delay. |
| Fire Engine · Dock Fire | Stop inside each of two marked bays, point the cab at the burning cargo and switch the pump on. An active pump locks the truck. Switch it off to realign. Spray that misses the fire adds waste time. |
| Ambulance · Smooth Transfer | Stop at the medical tent to pick up the patient, drive through both guide markers, then stop at Bayside Clinic and hand off. A hard brake or a side impact with the patient on board adds a rough event. |

For a circuit drive, choose a course and vehicle, select **Time Trial** or **Stamp Run** under **Event**, and press **Drive**. The Passenger Van, Family SUV, City Hatch and Family Sedan also offer road trials for parking, crest and hairpin driving, a tight U-turn or measured braking.

Use **Rivals** to add up to three computer cars and **Pace** to select Club or Expert. **Time Trial** runs one lap and **3-Lap Time Trial** runs three. **Reverse Time Trial** runs Breakwater Bay in the opposite direction. In a stock solo Time Trial, the ghost selector cycles through **Off**, **Previous** and **Best**. **Replay Best Lap** on the result lets you pause or scrub the saved lap.

**Coast & Canyon Cup** runs Breakwater Bay followed by Red Mesa and saves your progress when you continue to the second stage. **Hot Seat** gives each player a timed lap with the same setup. On desktop, select **Local Private Race** with the Rally Pickup at Breakwater Bay to host or join a two-player race from two copies running on the same computer.

With the Rally Pickup at Breakwater Bay, use **Event** to find **Drift Challenge**, **Pier Jump**, **Rail Crossing**, **Coastal Time Trial** and **Seeded Postcard**. In a debug build, **Postcard Editor** lets you place three gates, save a draft and try it on the circuit. The Rally Pickup also offers **First Driving Lesson**. Choose the Comet GT for **Flag Return** or the City Hatch for **Signal Crossing**.

Switch **Items** on for a Tailwind race. Drive through a gold gate to collect a ticket, then tap the button above GO or press **F**. Forward drive increases by 35% for two seconds. Braking ends it early. Every racer can collect one ticket per gate and hold one at a time. Records distinguish the course, vehicle, item rules, rival count and pace.

| Selection | Options |
| --- | --- |
| Course | Breakwater Bay · 1,102 m coastal circuit. Red Mesa · 974 m canyon circuit. |
| Vehicle | 20 work vehicles, four civilian road cars, Rally Pickup, Offroad Pickup, Comet GT, Alder Vale Locomotive and four aircraft. |
| Event | Time Trial records the driving time. Stamp Run adds five seconds for each of three missed gates. |

Each course, car and event combination keeps its own local best. In Stamp Run the official time includes penalties. Subsequently crossing a sector displays its driving-time difference against the corresponding sector of the stored best. The old rolling-lap record remains in its original `circuit_01` section. The new standing-start sessions use separate entries.

| Action | iPad | Desktop |
| --- | --- | --- |
| Steer | Rotate the tablet | A/D or left/right arrows |
| Drive at normal speed | Hold the right GO pedal | W / Up |
| Drive faster or at full speed | Slide up a little for FAST, farther for MAX | Hold 2 or 3 |
| Reverse | Slide down on GO and hold | S / Down |
| Brake | Left BRAKE pedal | Space |
| Change camera | Top camera button | C |
| Pause / resume | Pause / Resume | P / Esc |
| Restart | Pause → Restart | R |
| Center the wheel | Pause → Calibrate | T |
| Inspect the parked vehicle | Inspect in the Garage, then drag horizontally. Reset View restores the opening angle | Drag with the left mouse button |
| Change paint or fit a body kit | Paint or Body Kit in the Garage or pause menu | Same controls |
| Toggle emergency siren | Siren | H |
| Operate equipment, hand off cargo or use a Tailwind ticket | Context button above GO | F |
| Horn | Horn icon beside BRAKE | B |
| Toggle Metro City GPS | GPS button | N |
| Cycle bus route / taxi fare / landmark | Button below GPS | L |
| Siren level / mute | Pause → Siren Volume / Mute Siren | Same pause controls |
| Reduce camera motion | Settings → Comfort | M or Settings → Comfort |
| Simulate device roll | Uses gravity | Hold Q/E |

Open **Settings** from the Garage or pause menu. **Controls** previews steering sensitivity, dead zone, pedal height, size and opacity. **Comfort** adjusts camera motion, field of view, visual effects, HUD size and audio. Under **Language**, choose Auto, Traditional Chinese or English. **Audio volume** controls the whole game. **Music volume** adjusts the soundtrack independently. Turn **Dynamic music** on to bring in a rhythm part as you gain speed. **Apply** saves your choices for the next launch. **Defaults** restores the standard values in the preview.

In a debug build, select the Rally Pickup and open **Inspect → Paint Pack → Choose JSON**. Try [the example paint pack](tools/examples/paint-pack.json) to preview the paint and view its author, source and license. **Enable** applies it to the pickup for the current session. **Disable** restores the saved paint. Version 1 accepts the `rally_pickup_v1` vehicle and six hexadecimal color digits.

The horn sounds different for passenger cars, light utility vehicles, heavy work vehicles, aircraft and the locomotive. It also works during vehicle flight. On the railway, **HORN** sits above **BRAKE**, and both **B** and **H** sound it.

Tab moves between menu buttons. Enter activates the focused choice. The left and right arrows cycle a focused selector. To drift on the road, build up speed, steer into the turn, then tap and release the brake while holding the accelerator. Counter-steer as the rear steps out and return the wheel toward centre as the tires regain grip. Holding the brake stops the car even with the accelerator pressed. Paint and body kit choices are saved per vehicle and carry into races, Free Drive and flight. Sirens start on emergency dispatch, stop during work or handoff, and can be switched on manually while test-driving a responder.

## Gravity alignment

On mobile, holding the screen face up within 20° of horizontal for one second pauses the game and shows **抬頭玩** on black, including during flight. Raise the screen to 30° or more to return to the previous screen. A manual pause stays in effect. Playing with the screen facing down does not trigger the reminder.

Start in landscape with the Home button on the right. Rotate either way. At 90° and exactly 120°, the current long edge stays the bottom. Beyond 120°, the HUD, pedals and steering reference switch to the opposite edge. When turning back, that edge stays selected through 60° from the original starting position. Below 60°, the original edge becomes the bottom again. A held pedal stays active until its finger lifts. In flight, centring the controls with the screen nearly flat holds that landscape edge for the camera and HUD.

On the road and railway, the scene's downward direction continuously follows Earth's gravity projected onto the display, including during an edge change. Steering is centered on the selected landscape orientation. At the default 100% sensitivity and 0° dead zone, small turns register immediately and the steering reaches full lock at 60° to either side. Calibrate adjusts the steering trim independently. To reduce hand tremor, increase the dead zone in **Settings → Controls**. Saved values remain in use. With the tablet flat, the last valid orientation is held until gravity projects onto the display again. Desktop Q/E simulates rotation and the same edge switches. A/D steers independently.

On the road, hold GO and slide down to back up. The vehicle slows before changing direction. Slide back to the starting position to drive forward, or lift to coast. On rail, choose an R notch to reverse; releasing the throttle keeps that notch.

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

For a development-signed **Release** installation with the optimized Godot engine and Xcode Release configuration, run `python3 tools/build_ios.py --release --sign --team-id YOUR_TEAM_ID`. Its device product is `build/ios-release/DerivedData/Build/Products/Release-iphoneos/WhatTheFunCar.app`. The default command builds Debug.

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
godot --headless --fixed-fps 60 --path . --script res://tests/dispatch_shift_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/haul_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/civic_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/works_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/road_trial_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/opponent_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/tailwind_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/reverse_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/port_alder_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/port_alder_terrain_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/free_drive_maps_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/crashable_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/driving_audio_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/scenery_destruction_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/wreck_view_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/turning_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/railway_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/alder_rail_road_traffic_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/alder_rail_bridge_tunnel_smoke.gd
godot --headless --path . --script res://tests/rail_service_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_city_rail_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_repair_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_crane_recovery_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_tow_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_excavator_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_tank_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_fire_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_ambulance_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_sweeper_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_refuse_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_bucket_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_forklift_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_mobile_crane_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_box_truck_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_railway_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/flight_cycle_smoke.gd
```

Run the Port Alder check again with graphics enabled to verify that each batched model follows its moving physics body and returns to its starting pose.

```bash
godot --fixed-fps 60 --path . --script res://tests/port_alder_smoke.gd
```

To capture the driver's view at both ends of the orchard road and at the summit, run the terrain check with graphics enabled.

```bash
godot --fixed-fps 60 --path . --script res://tests/port_alder_terrain_smoke.gd -- --route=orchard --pictures="$PWD/build/orchard"
```

Normal play saves `circuit_record.cfg` under Godot’s per-application user-data directory. The runtime checks and capture tool write separate records under `build/`.

The race smoke checks complete sessions, penalty scoring, ordered sector progression, pause momentum and a fresh reload of the isolated records. The dispatch smoke drives three calls and checks early actions, reversing, siren and pump state, retries and quality-ranked records. `tools/capture_preview.gd` uses the same driving inputs to capture both courses under `build/postcard-preview/`.

### Motion traces

Run the motion smoke in record mode on a device with a gravity sensor. Rotate or lay the device flat during the five-second capture. Press Space or Enter to calibrate.

```bash
godot --path . --script res://tests/motion_smoke.gd -- --record-motion motion.jsonl
godot --headless --path . --script res://tests/motion_smoke.gd -- --replay-motion motion.jsonl
```

The local JSONL file starts with `{"version": 1}`. Each line after that records elapsed microseconds, the gravity vector and its coordinate basis, a calibration flag, and the expected roll in radians, steering and bottom edge. Replay reports the first invalid or mismatched sample and exits with status 1. The default motion smoke also replays the fixed flip and calibration fixture under `tests/fixtures/`.

## Project files

| Path | Contents |
| :--- | :--- |
| `scripts/` | Vehicle, track, motion input, cameras/race state, HUD and audio |
| `assets/` | Vehicle models and bodywork, textures, fonts and audio |
| `docs/` | Requirements, source research and illustrated release report |
| `tests/` | Direct runtime verification |
| `tools/` | iOS build and preview capture |
| `third_party/` | Original license notices |

The extension blueprint records 36 directions, including more vehicles and maps, AI, optional items, working-vehicle missions, rally/off-road, free driving, ghosts, replays, multiplayer, editors and mods. The ticket tree shows each selected feature or experiment, its prerequisites and how to verify it. [Design catalogue](docs/ROADMAP.md) · [Ticket tree](docs/TICKETS.md)

Source code is MIT. Included third-party material retains its own license. [Asset credits](ASSET_CREDITS.md)
