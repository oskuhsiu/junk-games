# VR Controller for Android

This standalone Kotlin app launches as **VR Controller** and installs under `org.vrble.controller`. It connects to games that implement the [VR BLE protocol](../protocol/README.md).

Build the APK and run the JVM tests with JDK 17 or later and Android SDK 36 installed.

```sh
./gradlew :app:testDebugUnitTest :app:assembleDebug
```

The debug APK is at `app/build/outputs/apk/debug/app-debug.apk`. It runs on Android 8 and later.

VR Controller opens full screen and hides the system bars again when you return to the app. To show them briefly, swipe inward from the edge where the navigation bar normally appears.

In **What the Fun Car**, open **VR / BLE** on iPad or **VR** on Android in the Garage. iPad starts in **Single View**. The game remembers your last display choice.

Turn on Bluetooth on both devices. Allow nearby device access on the Android phone, then select the four characters that match the game’s pairing code. The controller remembers the last connected game and reconnects by code if its Bluetooth address changes. Open **Settings** and tap **Change device** to scan for another.

Wait for the left and right controls to appear. If the controller reports **No response** after repeated attempts, turn the controller phone’s Bluetooth off and back on. Leave the game on its VR selection screen while the controller reconnects.

While the game shows the selection screen, open **Parent mode** on your phone. Choose **Single View** for a TV or **Stereo VR** for a headset. You can also use the display buttons on the game screen after automatic reconnection. During play, use **Hold to return to selection** before changing the display.

Switching apps releases the pedals and steering. The controller sends one neutral input, then keeps the Bluetooth link open for game updates. Return with the phone in your usual grip to resume in the same mode. If the link drops, the controller waits until you return to reconnect.

Hold the controller with either long edge down, even with portrait lock on. Turn past 120° in either direction to switch edges. Turn back to less than 60° from the original position to switch back. The controls keep their last orientation when the phone lies flat. A held pedal stays with the same finger until you lift it.

The Android controls work the same way in both displays. On the selection screen, the left pad selects **Drive** and the right pad selects **Flight**. Swipe left or right on either pad to cycle through the vehicles or aircraft shown in the game. Tap the selected pad to start.

Hold the phone in landscape like a steering wheel. Turn the phone left or right to steer. In remote flight, tilt the top edge toward you to climb. In VR driving, hold the right half of the screen to accelerate and the left half to brake. Each finger keeps its original pedal until lifted. Braking takes priority when both pedals are held.

The right pad follows the selected vehicle’s gearbox. On five-speed vehicles, press for **D1** and slide up through **D2**, **D3**, **D4** and **D5**. Three-speed vehicles and older games use **Accelerate**, **FAST** and **MAX**. Slide back toward the starting point to downshift, or below it to reverse.

On the Patrol Car, Fire Engine and Ambulance, hold the left brake pad alone for five seconds to toggle the siren and lights. Release it before toggling again.

In Single View, a fully damaged road vehicle is automatically towed and repaired. Release the pedals and press again to resume driving. Stereo VR vehicles stay undamaged.

To reset the grip and centre the camera during play, lift both thumbs, press both sides together within 0.2 seconds and hold for five seconds. Release both thumbs before resuming control.

In **Free Drive** on a flight-capable vehicle in Metro City, keep holding the right half when **TAKE OFF** lights up and tap the left half. To land, fly low over clear ground. When **LANDING** lights up, hold the left half and tap the right half. For either manoeuvre, hold the first side for more than 0.2 seconds before tapping the other. The left pedal brakes only on the ground. Release the right side before accelerating again after touchdown.

For a stationary job, brake to a stop in the marked bay. When the work prompt appears, lift your thumbs and tap **Operate** on the right or **Cancel** on the left. With a tool active, tap right for the displayed action or hold either side to move the tool. The pads are inactive during countdown, pause and busy work phases.

Open **Settings** for **Pause / Resume**, **Reverse pitch** and **Dim screen**. **Reset camera** restores the follow camera in Single View. **Center VR** recentres the headset in Stereo VR. Tap **Zero tilt** to return to the controls and use your current grip as neutral.

Open **Parent mode** to choose a vehicle, start, pause or resume play. Choose **Car** on the selection screen for remote driving, or select an aircraft and a flight mode. Stereo VR also offers head steering, interpupillary distance and lens distortion settings. Use **Hold to return to selection** before switching between driving and flying.

Both **Settings** and **Parent mode** release the pedals and stop sending steering and pitch. Select **Controls** while holding the phone in your usual grip to recalibrate and resume control.
