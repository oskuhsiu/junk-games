# What the Fun Car

**What the Fun Car** is a Godot 4.7 game for iPad and desktop. Fly over Port Alder, explore its streets by car, operate a passenger train, race at Atlas Circuit in F1 or take a work order in Metro City. [Railway atlas and illustrated report](docs/alder-vale-railway.html) · [Port Alder island map](docs/port-alder.html) · [Metro City assignments](#metro-city-assignments)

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

Line up with the Alder Airfield runway in a plane, or look for clear, level ground in a car. Fly low enough for **LANDING** to appear by the right pedal position. Tap it on iPad or press **F** on desktop to start the assisted descent. The button disappears when you fly out of range. Keep steering toward open ground, or climb to cancel the approach. After touchdown, use **GO**, **BRAKE** and tilt steering on iPad. On desktop, use **W / ↑** to drive, the [number keys](#driving-controls) for higher gears, **S / ↓** to reverse and **Space** to brake.

Accelerate on the ground and shift up as needed until **TAKE OFF** or **BOOST TAKE OFF** becomes available in the same spot as the attack button, below the horn icon. Press **F** on desktop or tap the button with a second finger while holding **GO** on iPad. You can brake to cancel before liftoff or continue driving as long as you like. Release and press the desktop accelerator again to climb after liftoff. Impact damage stays with the vehicle through landing and takeoff. A severe impact or a crash into the sea sends the same vehicle back into the air repaired. **Pause → Restart** also restores it.

On desktop, **W / S** or **↑ / ↓** control climb and dive. **A / D** or **← / →** turn. **Pause → Centre Controls** sets a new neutral grip. **Pause → Garage** returns to vehicle selection.

### VR driving and flight

In the Garage, open **VR / BLE** on iPad or **VR** on Android. Allow Bluetooth access and open [VR Controller](../vr-ble/controller/README.md) on an Android phone. Select the four characters that match the game’s code. Hold the controller in landscape like a steering wheel during the three-second countdown.

Choose **Single View** for a TV, tablet or monitor, or **Stereo VR** for a headset. On the vehicle or aircraft selection screen, use the display buttons in the game or open **Parent mode** on the connected phone. The game remembers your choice. iPad defaults to Single View. To change the display after starting, hold **Return to selection** in **Parent mode**.

Hold the game device with either long edge down on the selection screen. Turn past 120° to flip the display and back within 60° to restore it. The countdown locks the chosen orientation for play and pause. Return to selection to change it.

**Single View** follows the vehicle automatically. The camera rises when reverse engages and reframes the vehicle during tool work. In flight it follows behind with a level horizon. Use **Reset camera** on the controller to restore the follow view. Prop the iPad upright in landscape. Holding it face up triggers the posture reminder.

**Stereo VR** uses two eye views. Look straight ahead during the countdown to centre the view. Head steering, interpupillary distance and lens distortion are available only in Stereo VR.

After connecting, use **Controls** on the phone. Tap the **left half** for driving or the **right half** for flight. Swipe horizontally on either half to change the vehicle or flyer shown in the game. Tap the selected side to start.

**VR Drive** takes place in Metro City. Turn the controller to steer, hold the right half to accelerate and hold the left half to brake. Slide up on the right to shift through the [available gears](#driving-controls). On five-speed vehicles the phone shows **D1** through **D5** while you hold the pedal. Slide down past your starting point to reverse, then slide back to drive forward. The vehicle slows before reversing. Looking around does not steer the car. Switching to Settings or Parent mode, disconnecting or losing input for over 300 ms brakes the vehicle on the ground.

In **Single View**, collisions can damage your vehicle. Smoke, sparks and debris appear in smaller amounts. The damage percentage appears beside the speedometer. At 100% damage on the road, a crane automatically takes your vehicle to a repair bay. Repairs take three seconds. Release the pedals and press again to continue the same job. **Stereo VR** keeps the vehicle free of damage. Aircraft and crashes in the air still use the airfield restart.

In either display, hold the brake alone for five seconds to switch the siren and lights on or off in the Patrol Car, Fire Engine or Ambulance. Release the brake before the next hold.

The first vehicle is the **Baggage Tug**. Follow the arrows straight ahead into the gold cart bay and brake to a stop. Release the pedals when the green work prompt appears. Tap right to couple or left to reposition. Collect the blue cart and uncouple at baggage claim. Dispatch sends the next order after handover.

Work vehicles start their primary Metro assignment. When using equipment, tap right for the displayed action or hold either side to move the tool in the indicated direction. Release both sides before driving away. Mail delivery and work along marked road strips run automatically as you pass. Taxi and bus passengers board and exit at their designated stops.

In **Free Drive** with an aircraft, Passenger Van, Family SUV, City Hatch or Family Sedan, you can take off at the airfield. Shift up to reach takeoff speed. When **TAKE OFF** lights up, keep the right side held and tap the left. Fly low and level over clear ground until **LANDING** lights up, then hold the left side and tap the right to start the assisted descent. Hold the first side for more than 0.2 seconds in each case. The left pedal brakes only on the ground. Release the right pedal before pressing it again after touchdown.

**VR Flight** starts in the air over Port Alder. Choose the **Biplane**, **Seagull**, **Pigeon**, or **Eagle**. In **Sightseeing**, the flight follows a route while you look around. In **Head Steering**, look left or right to turn, up to climb, and down to descend. **Remote Control** is selected on connection unless you already chose a mode. Turn to steer and tilt the top edge toward you to climb. Hold the right side for a temporary speed boost. It returns to level flight when control packets stop.

To centre the steering wheel and camera while driving or flying, release both thumbs, face forward and press both sides within 0.2 seconds of each other. Hold for five seconds until **Calibrated** appears, then release both sides.

On desktop, use the arrow keys or drag with the right mouse button to look around in the side-by-side preview. Press **T** to centre the view. With no controller connected, **W** accelerates in first gear, the number keys select higher gears, **A / D** steer and **Space** brakes in VR Drive. Click **Pause** or press **P / Esc** to adjust interpupillary distance (IPD) and lens distortion in the live preview, then resume or return to the Garage. Optics settings carry over for the current game session.

To use an Android controller with the game running on a Mac, enable Bluetooth and run these commands from the game directory with Godot 4.7 and the Xcode command line tools installed. Allow Bluetooth access when entering VR. Returning to the Garage stops the helper.

```sh
./macos-plugins/wtfc-ble-host/build.sh
godot --path . -- --vr-ble
```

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

On Android, **Low**, **Standard** and **High** render the main 3D view at 40%, 50% and 75% of the screen width and height. The HUD stays at native resolution. All three settings disable 3D multisampling. Low also disables sun shadows. VR renders each eye separately at up to 384 × 432, 480 × 540 or 576 × 640 pixels respectively.

Put the Android SDK’s `platform-tools` directory on your `PATH`, then connect an Android handset with USB debugging enabled. List the available serials and replace `SERIAL` with the handset’s serial.

```sh
adb devices
adb -s SERIAL install -r build/android/WhatTheFunCar.apk
```

Open **What the Fun Car** on the handset, then choose **VR** in the Garage. On phones with BLE advertising, allow nearby access if prompted and select the displayed code in the standalone [VR Controller](../vr-ble/controller/README.md).

### Railway

Press **Railway** in the Garage. Pick a train, service, starting station and direction, then press **Drive**. The unified network has 12 surface stations and six underground stations along the tunnel. In order from west to east, they are West Arcade, Library Square, Central Market, Lantern Walk, Garden Court and East Arcade. **Surface Entry** jumps to Acorn Town and **Underground** jumps to West Arcade when the selected service serves that stop. Metro EMU3000 has a teal and silver livery and a top speed of 65 km/h.

In **Free Run**, **POINTS** (F) changes the next available facing turnout. A turnout stays locked while the train occupies it. From Acorn Town, select Kiln West Cut at West Point, then Underground Line at Kiln West to enter the tunnel. At a standstill, use **Switch Ends** or **V** to swap the leading end. F1–F8 drive toward the selected leading end, and R1–R3 provide slow movement in the other direction.

**Underground Shuttle** serves all six underground stops. **Cross-Vale Shuttle** stops at Acorn Town, all six underground stations and Seagull Cape. **Surface Shuttle** runs between those terminals via Apple Mill, Bubble Brook and Woolly Meadow. Each shuttle sets its points, limits start choices to its own stations and stops the train at its terminals. Use **Switch Ends** at either terminal, then use F1–F8 for the return trip. Only passengers with destinations on that shuttle board.

Tap or drag **Throttle** to choose a notch. W or Up adds a notch, S or Down subtracts one, X selects 0, and Space holds **BRAKE**. Stop the leading end near the white line. Within 12 m, the HUD shows how far to move toward or away from F1. The same platform serves both directions. At a standstill, tap the door icon or press **O**. Arriving passengers leave first and waiting passengers board if the coach door aligns with the amber queue line. Opening a door selects 0. Close the door and select a new notch to depart.

Passengers have 150 seconds from completed boarding. A passenger pays $1 after stepping off at their destination on time. Late passengers leave at the next legal door opening for $0. Each platform refills one passenger every 20 seconds while its door is closed.

Tap the minimap or press **M** to open the full network map. The dashed line marks the tunnel. Shuttle routes and terminals are highlighted, and the numbered legend names all 18 stations in English and Traditional Chinese. Tap **Close** or press **M** or **Esc** to return to the controls.

**C** switches between Chase and the leading-end view. Chase automatically switches to the leading end for the tunnel and returns after the train clears. Zoom Chase with **−** / **+**, pinch, the mouse wheel or **-** / **=**. Tilt the tablet to look, or use **A / D** and **I / K**. **T** centres the view and **H / B** sounds the horn. **P / Esc** pauses. **R** resets the selected service at its starting station.

### Road driving

Choose a vehicle in the Garage. Press **Drive** to explore the displayed map or **Change Map** to pick a different one. **Pause → Change Map** lets you start a drive somewhere else with the same vehicle. The map arrow follows your heading and the odometer shows how far you have driven since your last restart.

From **Rally Pickup**, tap the left arrow on **Car** three times to select **Offroad Pickup**. It starts in olive with a grey replacement door. **Paint** changes the painted panels while the primer door, scratches and dried mud keep their colours.

- **Port Alder** has a town, an orchard and a working airfield. From Market Street's first major junction, turn left to cross the orchard hill or right for Cannery Row's dry creek bed. Follow the southern coast road to a fork where a paved switchback and a steeper gravel climb meet at the lookout.
- **Copper Basin** has terraced quarry roads. Follow the haul road around the pit or take the cross-link through the workings.
- **Pine Pass** has a mountain road through evergreen forest. Follow the pass or turn onto the meadow trail to cut across the loop.
- **Sunlit Room** is a giant-scale indoor bedroom with five zones (Block Canyon, Carpet Meadow, Book Mountain Ruins, Under-Desk Valley and Sunlit Windowsill), ten golden relics, climbable wooden ruler ramps, and a panoramic windowsill lookout.
- **Metro City** spans 2.28 × 2.28 km. Cross the 12 m rise on Skyline Drive in North Heights, follow the mills on Foundry Row, pass the container cranes at Quayside or take the curved South Gardens parkway. **Panorama** at Metro Plaza opens Photo Mode.
  - Approach Harbor Pier within 90 m to see the regatta. Come within 82 m of Civic Circle for the lantern festival. Drive at least 20 m beyond the trigger area to see the event again on your next visit.
  - Select **Metro Taxi** in the Garage and tap **Switch to Block Taxi** to drive the same boxy cab seen in city traffic. Tap **Switch to Classic Taxi** to change back. Both styles can collect passengers within 5.5 m and drop them off within 6.5 m.
  - Turn on [Metro City rules](#metro-city-rules) in **Settings → Controls** to earn money, wait at red lights and see police and cranes respond to crashes.
  - Drive **Metro Bus** or **City Bus** to run one of three routes (M1–M3) across eight stops. Follow the road arrows into the yellow bay on your right and stop facing the direction of travel. Passengers get off before the waiting queue boards. Each passenger delivered to their stop pays $1.
  - Drive **Metro Taxi** and slow down in a roadside hailer’s pickup circle. Slow down again at the marked drop-off to collect a short, cross-city or VIP fare, with tips for fast, smooth trips. Old Town alleys offer shortcuts.
  - Choose a vehicle marked **Metro Duty** and tap its job title in the Garage to start a continuous shift with a random first order. Work vehicles also receive orders when entering Metro City through **Drive** or **Change Map**.
  - **Balloon Cannon Parade** and **Boulevard Light Show** start only from their Garage buttons. Choose **Drive** to explore freely with those vehicles. In free drive the **Parade Tank** can fire at breakable scenery with **Fire** or **F**. Restart to restore the city.
  - Cars without a job start without a destination. **Route Assist** shows road arrows, a minimap path and turn prompts when you select one. Press **N** or tap **GPS** to toggle it. Press **L** or tap the button below GPS to cycle the bus route, choose a waiting taxi fare or select a landmark in another vehicle. Cycle past the final landmark to clear it.
  - At 30% damage or more, choose **Repair GPS** or press **J** for directions to a reachable shop. Dispatch keeps your next stop on file until you finish the repair or cancel the detour. You can also drive directly to Midtown Repair or West End Repair with lighter damage. Stop with the whole vehicle in the marked bay and choose **Repair** or press **F**. Press it again to cancel a repair in progress.
  - At 70% damage or more, choose **Call Crane** or press **K** to have your vehicle carried to a repair bay. The crane can pick up a vehicle with a disabled engine. Choose **Repair** after unloading to continue the same drive.
  - Park in the **Metro Driver Entry** bay at Central Terminal and choose **Drive Metro** or press **F**. Serve five elevated stations from West End to East Shore. Use **Switch Ends** at a terminus to drive back. **Pause → Return to Road** brings you back to the parked car while the train resumes automatic service.
- **Alder Vale Railway** starts on Orchard Lane. Follow the road over Orchard Gully Bridge and through Apple Mill Tunnel to the Sunbrook Road crossing. At either crossing, wait behind the stop line while the lights flash or the gates are down. Use **Pause → Restart** to return to Orchard Lane with the same vehicle.
- **Zhushan Streets** (竹山街景) starts on Zhushan Road. Explore the market near Lianxing Temple, follow Route 3 or cross the bridges. Look for the row houses and covered parking on Jiazheng Lane 2 (加正二巷). The HUD shows local street names. Black-and-yellow barriers mark the edge of the map. **Pause → Photo Mode** opens the orbit camera.

Choose **Ridge Ascent** or **Meadow Run** from the Free Drive map picker to take the Rally Pickup through timed gates. Park the whole pickup inside the finish lines to set a time. In desktop Port Alder Free Drive, a standard controller uses the left stick to steer, the right trigger for throttle and the left trigger to brake.

In Port Alder, pause and choose **Photo Mode** to compose a shot around your vehicle. Drag to orbit, then pinch or use the mouse wheel to zoom. **Show HUD** toggles the instruments. **Back** returns to the pause menu.

On Port Alder, aircraft start on the runway. Use the pedals and steering to taxi south into town. The **Alder Vale Locomotive** and road vehicles start on Market Street. On Copper Basin and Pine Pass, all vehicles start at the trailhead. Use **Garage → Railway** to choose a train, service, starting station and direction.

All 803 loose objects on Port Alder can move or break. A light tap can tip a folding sign or roll a tire. A harder hit folds a cone flat, breaks the sign apart, tears the tire, scatters the fruit and slats of a crate, or crushes a drum. A heavier vehicle delivers a stronger hit at the same closing speed.

Trees in Port Alder, Copper Basin and Pine Pass topple in the direction of a hard hit. Try a row of fruit trees in Port Alder, tall spruces in Pine Pass or saguaros in Copper Basin. Larger trees take more force. Fallen trunks stay where they land and can still block your wheels.

Buildings crack where you hit them. Harder impacts can bring down part of a wall or collapse the building and leave a passage through the rubble. Try the sage-green farmhouse northeast of the Alder Orchards barn. Approach its front door from the west at about 65 km/h. A Family Sedan cracks the wall and stops. A Concrete Mixer can break through. The ruins and fallen trees stay in place for the rest of the drive.

At low speed, a fruit crate knocks, an oil drum rings and the two faces of a folding sign clap together. Breaking them makes a different sound. A solid trunk gives a dull thud. A collapsing building ends with a tumble of rubble.

Passing the Market Square direction sign in Port Alder plays the Alder Market Radio jingle and shows a lost-and-found notice once per drive. The notice also appears with audio muted.

Hard impacts crumple your vehicle and reduce acceleration in forward and reverse. The dashboard shows damage below the odometer. At full damage the engine stops and the brakes bring the wreck to rest. The camera pulls back over about two and a half seconds to show the buckled bodywork and stays there until you leave or restart. **Pause → Restart** repairs the vehicle, restores the current map and returns to your selected driving view. To change cars, open **Pause → Garage**, pick a car and tap **Drive**.

In Port Alder, stop a damaged Family Sedan fully inside the painted **Repair Bay** by Market Square. Press **F** or tap **Repair** to fix partial damage in three seconds. **Pause** holds the repair and **Cancel** lets you continue driving. Repairs keep the current map and odometer.

For a tight turn, slow to about 10 km/h and apply full steering. The pickup follows a 7.85 m diameter circle at its body centre. The fire engine needs 11.44 m. The same maneuver works in reverse. From 12.6 to 36 km/h each car blends into its normal road steering. [Five-car turning measurements](docs/port-alder.html#steering)

### Metro City rules

Choose **Settings → Controls → Metro City rules → On** and tap **Apply**. The option starts off. Changes take effect on your next drive, including **Restart**. It applies to road driving in Metro City. Your local wallet and crash points carry across vehicles and sessions. Switch the option off to keep them unchanged while you explore.

Each completed assignment or Garage challenge pays **$8**. Bus passengers pay **$1** each when they get off. Taxi fares include tips. **Pause → Metro Statement** shows pending tickets, your last ten transactions and the distance to your next point reduction. If a fine exceeds your balance, up to **$4** stays due and comes out of future earnings.

- **Red lights.** Watch the countdown even with GPS off. Stop behind the white line. If you roll up to 2 m over it, wait for green before moving on. Entering on green or amber is allowed. A red-light violation costs **$2**. An officer hands you a ticket or a camera sends one after 20 seconds of active driving. Leaving the drive settles pending tickets. The Patrol Car, Ambulance and Fire Engine can cross on red with the siren switched on (**H**), even when its sound is muted. Crash rules still apply.
- **Crashes.** Police and a crane clear the lane. An at-fault crash costs **$3** for the incident. Each vehicle you directly hit adds one point. After the crews arrive, tap **Skip** or press **F** to see the result. At 70% damage you can choose **Continue** or **Tow to Repair** (**K**). A disabled road vehicle goes straight to repair. Restart a disabled aircraft.
- **Police station.** Drive 500 m without another at-fault crash to remove a point. At three points the police take you to the station, ending unfinished work and charging another **$3**. Completed earnings stay in the wallet. Points clear and you can choose **Drive Again** or **Back to Garage**.

### Metro City assignments

Use the work button above **GO** or press **F**. After handover, your results stay on the HUD for 3–6 seconds while you can keep driving. Dispatch picks a new order in the same city and vehicle, cycling through each variation in random order before repeating one. Finish without penalties to build a **Clean** streak. A penalty resets it. Restart the shift or return to the Garage to clear the count.

Choose **Crash Rescue** in the Garage with the **Patrol Car**, **Mobile Crane** or **Ambulance**. Follow GPS to the marked crash site and stop inside the 11 m wide bay. In the patrol car, deploy the officers and take the driver to the police station. In the crane, park ahead of the wreck, lift it and unload it inside the repair shop. In the ambulance, pick up the injured driver and hand them over at Metro Hospital.

With **Patrol Car** selected, choose **Metro Witness Escort**. Stop in the marked response bay and choose **Deploy Officers**. Once the witness is aboard, follow the traffic lights on the way to the police station. Crossing on red with the siren off adds one penalty. Pull into the 11 × 17 m forecourt under the police badge and choose **Hand Off Witness**.

With **Flatbed Tow** selected, choose **Metro Roadside Tow**. Back up to the disabled coupe, stop and use **Winch** to pull it onto the flatbed. Follow Route Assist to the assigned repair shop’s unload bay. Leave room behind the truck for the coupe, then choose **Unload**.

With **Excavator** selected, choose **Midtown Drain Work**. Park facing the arrows and choose **Dig**. Hold **GO** to swing right at A or **Brake** to swing left at B. The bucket holds over the yellow hopper. Choose **Tip** to empty it. If you spill, dig again at the same spot. Finish with **Stow** and **Hand Over**.

With **Fire Engine** selected, choose **Alley Fires**. Face the arrows in either bay, release the pedals and start the pump. At A the hose aims at the crates. At B tap **Brake** for the left cart and **GO** for the right, in either order. The stream holds its aim and pauses between carts. Shut off the pump to reposition if you miss. Refill at Passage Refill if needed, then hand over at the last bay.

With **Ambulance** selected, choose **Patient Transfer** in the Garage. Pull up in the marked area beside the patient tent and use **Pick Up**. Drive after the stretcher is aboard. For the Old Town pickup, choose the short route through Market Passage or the wider route via Arts Diagonal and Foundry Street. Stop in the marked area at Metro Hospital and use **Hand Off** to roll the stretcher to the clinic.

With **Street Sweeper** selected, choose **Market Cleanup**. When the right brush lines up with the curb strip, lower it with **F**. Follow the strip and raise the brush between curbs. Running it off the strip adds empty brush time. Raise it and wait at **Pause Work** while pedestrians cross. Return for any litter left behind.

With **Refuse Truck** selected, choose **Night Market Collection**. Park facing the arrows at each stop. Collect the three bins in any order. Unload one or two bins at a time at the transfer station. The truck accelerates more slowly when loaded. Tap **Next Stop** below GPS or press **L** to choose a bin or head to the station early. You can also work at any remaining bin without switching GPS.

With **Bucket Truck** selected, choose **Evening Light Repair**. Park in each marked bay and deploy the bucket. Hold **GO** to raise it or **Brake** to lower it. The basket stops at lamp height. Release and press again to adjust, or choose **Repair** and stow the bucket before moving on.

With **Forklift** selected, choose **Harbor Pallet Storage**. Stop near the arrow facing the pallet and choose **Fork Pallet**. At the marked rack, stop and choose **Control Forks**. The forklift lines up automatically within 1.5 m of the mark on each axis. Hold **GO** to raise the forks to the assigned shelf. Release and press again to adjust, or use **Brake** to lower them. Choose **Set Down** when ready, then reverse until the forks are clear. A drop within 1 m of the assigned height on the correct rack counts. You can pick up a misplaced pallet again. After both deliveries, park in the handover bay and choose **Hand Over**.

With **Mobile Crane** selected, choose **Crane Rescue** or **Equipment Lift** to keep receiving that type of job. Entering Metro City through **Drive** or **Change Map** starts with a rescue and alternates between the two jobs.

- **Crane Rescue** directs you to a disabled coupe. Stop in the marked area with the coupe behind the crane and choose **Lift Car**. Follow the repair route. Park far enough inside the marked bay for both vehicles to fit and choose **Unload**.
- **Equipment Lift** starts at Central Terminal. Stop in the marked bay facing the arrows and deploy the supports. Hold the indicated pedal to swing. The arm adjusts its reach and stops on the target. Follow the markers to recycle the old unit, install the replacement or do both. Stow the supports to finish.

With **Box Truck** selected, choose **Exhibition Deliveries**. Choose **Load Cargo** at the assigned freight yard. Deliver the one to three crates to the marked docks in any order. Tap **Next Stop** or press **L** to change the route. At any pending dock, stop beside the platform and choose **Deliver Cargo**. Each delivery lightens the truck. The HUD tracks cargo damage from impacts.

#### Deliveries and live events

Approach these bays from any direction. The vehicle centre can be at least 6 m off the GPS marker on either axis. The tug, mixer and broadcast truck can start work at up to 15 km/h.

| Vehicle and job | How to play |
| --- | --- |
| Mail Van · **Postcard Express** | Press **Post Card** while passing each of three mailboxes. Deliver in any order. A raised flag confirms delivery. **L** changes the GPS target. |
| Baggage Tug · **Terminal Baggage Train** | Couple the gold and blue carts in turn. Tow the train to baggage claim and uncouple. Only the tug needs to enter the bay. |
| Concrete Mixer · **Cast the Curbs** | Start each pour and watch the fill level. Choose **Stop Pour** when the numbers turn green. An automatic stop finishes the mold if you miss the cue. |
| Broadcast Truck · **Metro Live** | Raise the dish at both venues. Hold the indicated pedal until the signal locks, then let go to finish recording. |

#### Work on the move

Use **F** to switch tools on or off. Cross the marked strips in either direction, up to 4.5 m to either side of centre. GPS points to unfinished sections.

- **Road Roller · Rainbow Raceway** reveals a rainbow track. Roll at 35 km/h or less to add white dashes.
- **Snowplow · Snow Shuttle** pushes snow to the sides. Choose **Lift / Test** to send a shuttle through the cleared lane.
- **Farm Tractor · Bloom Festival** plants two flower beds in Uptown Park. Lift the drill to switch flower colours.

#### Garage challenges

- **Parade Tank · Balloon Cannon Parade** has three groups of balloons. Fire anywhere inside the yellow zone for automatic aim. Fire when all three bunch together to pop them in one shot, or fire twice.
- **Boulevard Light Show** lights up each numbered gate you pass, even in reverse. For gold lights, drive the **Rally Pickup**, **Offroad Pickup** or **Comet GT** through at 25 km/h or more. In the **Alder Vale Locomotive**, choose **Signal** within 40 m before each gate. In any **aircraft**, taxi through at 45 km/h or less.

### Driving controls

The Rally Pickup, Offroad Pickup, Comet GT, Patrol Car, Ambulance, Passenger Van, Family SUV, City Hatch, Family Sedan, Mail Van and Metro Taxi have five forward gears. Press **GO** for **D1**. Slide up through **D2** to **D5**, then slide back toward the starting point to downshift. On a gamepad, squeeze the right trigger farther to shift up. Other road vehicles use **GO**, **FAST** and **MAX**.

| Action | iPad | Desktop |
| --- | --- | --- |
| Steer | Rotate the tablet | A/D or left/right arrows |
| Drive in first gear | Hold the right GO pedal | W / Up |
| Shift up | Slide up on GO | Hold the gear number (2–3 or 2–5) |
| Reverse | Slide down on GO and hold | S / Down |
| Brake | Left BRAKE pedal | Space |
| Change camera | Top camera button | C |
| Pause / resume | Pause / Resume | P / Esc |
| Restart | Pause → Restart | R |
| Center the wheel | Pause → Calibrate | T |
| Inspect the parked vehicle | Inspect in the Garage, then drag horizontally. Reset View restores the opening angle | Drag with the left mouse button |
| Change paint or fit a body kit | Paint or Body Kit in the Garage or pause menu | Same controls |
| Toggle emergency siren | Tap Siren or hold BRAKE alone for five seconds | H or hold Space alone for five seconds |
| Operate equipment or hand off cargo | Context button above GO | F |
| Horn | Horn icon beside BRAKE | B |
| Toggle Metro City GPS | GPS button | N |
| Cycle work stop / bus route / taxi fare / landmark | Button below GPS | L |
| Siren level / mute | Pause → Siren Volume / Mute Siren | Same pause controls |
| Reduce camera motion | Settings → Comfort | M or Settings → Comfort |
| Simulate device roll | Uses gravity | Hold Q/E |

Open **Settings** from the Garage or pause menu. **Controls** previews steering sensitivity, dead zone, pedal height, size and opacity. **Comfort** adjusts camera motion, field of view, HUD size and audio. Under **Language**, choose Auto, Traditional Chinese or English. **Audio volume** controls the whole game. **Music volume** adjusts the soundtrack independently. The Garage plays *Pier Lights*. On the road, *Open Coast* blends in. **Dynamic music** deepens the bass as you gain speed while the beat stays steady.

In **Graphics**, use **−** and **+** to switch visual effects off or on, adjust their strength, choose Low, Standard or High quality and set the frame rate limit to 30, 45 or 60 FPS or Uncapped. Turning effects off hides impact flashes, sparks and smoke while collisions and damage still work. **Apply** saves your choices for the next launch. **Cancel** discards edits. **Defaults** restores the standard values in the preview.

In a debug build, select the Rally Pickup and open **Inspect → Paint Pack → Choose JSON**. Try [the example paint pack](tools/examples/paint-pack.json) to preview the paint and view its author, source and license. **Enable** applies it to the pickup for the current session. **Disable** restores the saved paint. Version 1 accepts the `rally_pickup_v1` vehicle and six hexadecimal color digits.

The horn sounds different for passenger cars, light utility vehicles, heavy work vehicles, aircraft and the locomotive. It also works during vehicle flight. On the railway, **HORN** sits above **BRAKE**, and both **B** and **H** sound it.

Tab moves between menu buttons. Enter activates the focused choice. The left and right arrows cycle a focused selector. To drift on the road, build up speed, steer into the turn, then tap and release the brake while holding the accelerator. Counter-steer as the rear steps out and return the wheel toward centre as the tires regain grip. Holding the brake stops the car even with the accelerator pressed. Paint and body kit choices are saved per vehicle and carry into Metro duties, Free Drive and flight. Sirens start on emergency dispatch, stop during work or handoff, and can be switched on manually while test-driving a responder.

## Updating Zhushan Streets

The game loads `assets/zhushan.scn` offline. The scene contains compressed geometry, collision and the street network for the minimap. Windows, awnings, gates, shops, roofs, stalls and parked vehicles are modelled in 3D. Generated graphics supply lettering, surface grain, drain grates and barrier stripes. The district has soft daylight and a cloudy sky. Local X points east and Z points south, in metres. The playable area covers a 1,050 m radius around Lianxing Temple and extends east around Yanhe Junior High School (延和國中). From Dazhi Road, follow Lushan Road past the school, turn right into Lane 56 and cross the stream to Heyu Lane 1.

### Rebuild the scene

Set `ZHUSHAN_SOURCE` to the absolute path of the external Zhushan data directory containing `buildings_ext.geojson`, `streetview_nodes.csv`, `streetview_nodes_ext.csv` and the `streetview/` JPEGs. Place the two local extracts below in its **parent directory**.

To prepare the extracts from the extended data pack, preserve the GeoJSON feature order and properties. Set `origin` to `{"name":"竹山連興宮","lat":23.7563266,"lon":120.6852747}` and `axes` to `x_east_m, y_north_m` in both files. For each point, store east and north in metres as `[(lon - 120.6852747) * 101942.447, (lat - 23.7563266) * 110754.714]`, rounded to two decimal places.

- `roads_local_m_ext.json` contains a `roads` array. Store each line from `roads_ext.geojson` in `polyline_xy_m`.
- `buildings_local_m_ext.json` contains a `buildings` array. Store each outer ring from `buildings_ext.geojson` in `polygon_xy_m` and the remaining rings in `holes_xy_m`. Match `id` to `building_id` in `building_texture_index_ext.csv`. Copy `texture_node_road`, `texture_file` and `texture_grade`. Use integers for `texture_node` (from `texture_node_1based`) and `texture_heading_deg`, and a boolean for `is_new_ext`.

Run these commands from the imported game directory with Python 3, `zstd` and Godot 4.7 on your path. The builder replaces `assets/zhushan.scn`. The final command checks Free Drive, including selected routes through Zhushan.

```sh
work_dir="$(mktemp -d)"
python3 -m venv "$work_dir/venv"
. "$work_dir/venv/bin/activate"
python3 -m pip install numpy Pillow 'shapely>=2' mapbox-earcut
godot --headless --path . --script res://tools/build_zhushan.gd -- "$ZHUSHAN_SOURCE"
godot --headless --fixed-fps 60 --path . --script res://tests/free_drive_maps_smoke.gd
```

### Edit the streets and buildings

The minimap shows motor roads. Walking and cycling paths appear in the scenery. The builder clips footprints against streets and neighbouring parcels, retaining pieces of at least 4 m². It adjusts selected outlines and storey counts to match visible rooflines, yards and open spaces. Road widths, setbacks and building heights are estimates. Where a house is obscured or outside the available views, the model uses nearby buildings and the street layout as guides.

- `tools/zhushan_frontages.tsv` places extra buildings by reference node and heading. `tools/zhushan_arcades.tsv` and `tools/zhushan_infill.tsv` use a street name and architectural style. All three specify the front centre in game metres, inward azimuth, width, depth, storeys and use. The builder checks for intersections with other footprints, roads and paths.
- `tools/zhushan_facades.tsv` describes entrances, upper floors, wall colours, awnings and fixtures. `tools/zhushan_sections.tsv` marks opening widths, lintels and pavement edges on a 256 × 144 preview. `tools/zhushan_facades.py` matches views to walls by location, street, camera angle and sight line. It samples colours from the supplied photos.
- `tools/zhushan_front_details.tsv` assigns individual designs by `building` and zero-based `bay`. A `-side-<edge>` suffix selects a side wall. A positive `node` and its `heading` identify a supplied view. Use `node` 0 for designs based on separate visual checks or neighbourhood estimates. A bay can contain several openings. For example, `hall+roller` in `ground` pairs a recessed entrance with a roller shutter.
- `tools/zhushan_elevations.py` models doors, grilles, recessed arcades, balconies and bay fixtures. `tools/zhushan_shop_signs.py` draws signs for selected shops using the bundled fonts.
- `tools/zhushan_survey.tsv` describes road markings, verges and lights. Left and right follow the recorded bearing. `tools/zhushan_verges.tsv` places vehicles, plants and fences. `tools/zhushan_overhead.tsv` lists utility poles in connection order. Both placement tables use metres right and forward from the recorded viewpoint.
- `tools/zhushan_yards.py` and `tools/zhushan_corridors.py` model market displays, carports, gardens, overhead lines and the fuel station on Jishan Road. `tools/zhushan_fields.py` places vegetable plots, orchards, groves and grassland around the built-up areas.
- `tools/zhushan_landmarks.py` models temples, gateways, footbridges and the bamboo sculpture. `tools/zhushan_neighborhoods.py` adds school grounds, the fire station, workshops and farmland. Lianxing Temple includes a lantern court, paired galleries, a brick incense furnace and an adjoining arched arcade. The park includes two slides and a suspended bridge.
- `tools/zhushan_yanhe.py` models the school, track, creek, bridge, workshops and homes along Lushan Road (鹿山路), Heyu Lane (和育巷) and Heyu Lane 1 (和育一巷). The side streets use local X and Z coordinates in metres. Storeys, façades and setbacks are estimated from visible buildings.
- `tools/zhushan_bridge.py` models Zhaode Bridge (昭德橋) across Dakeng Creek (大坑溪), the nearby yards, parking area and bamboo. The road remains level across the span.

[Street scene credits](ASSET_CREDITS.md)

## Gravity alignment

On mobile, holding the screen face up within 25° of horizontal for one second pauses the game and shows **抬頭玩** on black, including during flight. Raise the screen to 35° or more to return to the previous screen. A manual pause stays in effect. Playing with the screen facing down does not trigger the reminder.

Start in landscape with the Home button on the right. Rotate either way. At 90° and exactly 120°, the current long edge stays the bottom. Beyond 120°, the HUD, pedals and steering reference switch to the opposite edge. When turning back, that edge stays selected through 60° from the original starting position. Below 60°, the original edge becomes the bottom again. A held pedal stays active until its finger lifts. In flight, centring the controls with the screen nearly flat holds that landscape edge for the camera and HUD.

On the road and railway, the scene's downward direction continuously follows Earth's gravity projected onto the display, including during an edge change. Steering is centered on the selected landscape orientation. At the default 100% sensitivity and 0° dead zone, small turns register immediately and the steering reaches full lock at 60° to either side. Calibrate adjusts the steering trim independently. To reduce hand tremor, increase the dead zone in **Settings → Controls**. Saved values remain in use. With the tablet flat, the last valid orientation is held until gravity projects onto the display again. Desktop Q/E simulates rotation and the same edge switches. A/D steers independently.

On the road, hold GO and slide down to back up. The vehicle slows before changing direction. Slide back to the starting position to drive forward, or lift to coast. On rail, choose an R notch to reverse; releasing the throttle keeps that notch.

iPad body vibration is unavailable. This version uses audio, directional camera impulses, road vibration on screen, body lean, brake lights and tire smoke. The Home-right sensor reading and rendered horizon have been cross-checked on the physical Pp iPad. See [verification](docs/verification.md).

## iOS build

Requires macOS, Xcode and the matching Godot 4.7 iOS export template. Follow the [iPad controller setup](docs/ios-controller.md) to prepare Godot 4.7 source headers and SCons for the Bluetooth plugin before the first build.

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

At Standard quality the Simulator uses 12.5% 3D render scale while keeping the HUD at native resolution. Physical iPads and desktop builds use the default 3D scale. Native acceleration and braking have been verified on the Intel Simulator. Its slow software rendering limits timing and handling assessment. Current native coverage and pending checks are recorded in [verification](docs/verification.md). The Pp iPad gravity samples and before/after screenshots are recorded there alongside the remaining physical-device checks.

## Verification

```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/motion_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/car_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/game_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/dispatch_shift_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_fleet_duties_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_wallet_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_traffic_rules_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_police_response_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_road_crash_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_accident_response_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_police_station_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_rules_playtest.gd
godot --headless --fixed-fps 30 --path . --script res://tests/metro_rules_playtest.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_rules_vehicles.gd
godot --headless --fixed-fps 30 --path . --script res://tests/metro_rules_vehicles.gd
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
godot --headless --fixed-fps 60 --path . --script res://tests/metro_city_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_transit_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_crane_recovery_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_crane_tow_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_crash_rescue_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_tow_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_excavator_duty_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/metro_tank_free_drive_smoke.gd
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
godot --headless --fixed-fps 60 --path . --script res://tests/vr_head_tracking_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/vr_ble_protocol_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/vr_ble_command_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/vr_metro_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/remote_single_smoke.gd
godot --headless --fixed-fps 60 --path . --script res://tests/remote_recovery_smoke.gd
```

Run the Port Alder check again with graphics enabled to verify that each batched model follows its moving physics body and returns to its starting pose.

```bash
godot --fixed-fps 60 --path . --script res://tests/port_alder_smoke.gd
```

To capture the driver's view at both ends of the orchard road and at the summit, run the terrain check with graphics enabled.

```bash
godot --fixed-fps 60 --path . --script res://tests/port_alder_terrain_smoke.gd -- --route=orchard --pictures="$PWD/build/orchard"
```

Normal play saves `circuit_record.cfg` under Godot’s per-application user-data directory. The runtime checks use isolated records.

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
