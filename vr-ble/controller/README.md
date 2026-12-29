# VR Controller for Android

This standalone Kotlin app launches as **VR Controller** and installs under `org.vrble.controller`. It connects to games that implement the [VR BLE protocol](../protocol/README.md).

Build the APK and run the JVM tests with JDK 17 or later and Android SDK 36 installed.

```sh
./gradlew :app:testDebugUnitTest :app:assembleDebug
```

The debug APK is at `app/build/outputs/apk/debug/app-debug.apk`. It runs on Android 8 and later.

Allow nearby device access, then select the four-digit code shown by the headset. The app remembers the last connected headset and can reconnect by its installation code if its Bluetooth address changes. Open **Settings** and tap **Change device** to scan for another.

In the headset’s VR selection screen, the left pad selects **Drive** and the right pad selects **Flight**. Swipe left or right on either pad to cycle through the vehicles or aircraft shown in the headset. Tap the selected pad to start.

Hold the phone in landscape like a steering wheel. Turn the phone left or right to steer. In remote flight, tilt the top edge toward you to climb. In VR driving, hold the right half of the screen to accelerate and the left half to brake. Slide the right thumb up from its starting point for **FAST** and **MAX**, or down for reverse. Each finger keeps its original pedal until lifted. Braking takes priority when both pedals are held.

To reset the grip and centre VR during play, lift both thumbs, press both sides together within 0.2 seconds and hold for five seconds. Release both thumbs before resuming control.

In **Free Drive** on a flight-capable vehicle in Metro City, keep holding the right half when **TAKE OFF** lights up and tap the left half. To land, fly low over clear ground. When **LANDING** lights up, hold the left half and tap the right half. For either manoeuvre, hold the first side for more than 0.2 seconds before tapping the other. The left pedal brakes only on the ground. Release the right side before accelerating again after touchdown.

For a stationary job, brake to a stop in the marked bay. When the work prompt appears, lift your thumbs and tap **Operate** on the right or **Cancel** on the left. With a tool active, tap right for the displayed action or hold either side to move the tool. The pads are inactive during countdown, pause and busy work phases.

Open **Settings** for **Center VR**, **Pause / Resume**, **Reverse pitch** and **Dim screen**. Tap **Zero tilt** to return to the controls and use your current grip as neutral.

With a headset that supports state and commands, open **Parent mode** to adjust optics, choose a vehicle, start, pause or resume VR. Choose **Car** on the headset’s VR selection screen for remote driving, or select an aircraft and a flight mode. Use **Hold to return to selection** before switching between driving and flying.

Both **Settings** and **Parent mode** release the pedals and stop sending steering and pitch. Select **Controls** while holding the phone in your usual grip to recalibrate and resume control.
