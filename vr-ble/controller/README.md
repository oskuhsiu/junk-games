# VR Controller for Android

This standalone Kotlin app launches as **VR Controller** and installs under `org.vrble.controller`. It connects to games that implement the [VR BLE protocol](../protocol/README.md).

Build the APK and run the JVM tests with JDK 17 or later and Android SDK 36 installed.

```sh
./gradlew :app:testDebugUnitTest :app:assembleDebug
```

The debug APK is at `app/build/outputs/apk/debug/app-debug.apk`. It runs on Android 8 and later.

Allow nearby device access, then select the four-digit code shown by the headset. The app remembers the last connected headset and can reconnect by its installation code if its Bluetooth address changes. Use **Change device** to scan for another. **Center VR** and **Pause / Resume** work while the controller is connected.

Hold the phone in landscape in your usual grip when it connects. Tilt left or right to steer, and tilt the top edge toward you to climb. Tap **Zero tilt** to use the current grip as the new neutral position. **Reverse pitch** changes the climb and descent directions. **Dim screen** lowers the controller window’s brightness.

With a headset that supports state and commands, select **Parent mode** to adjust optics, choose a flyer or flight mode, and start, centre, pause, or resume VR. Use **Hold to return to selection** to go back to the headset’s VR selection screen. Select **Flight controls** again while holding the controller in your usual grip to recalibrate tilt.
