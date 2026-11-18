# Version 0.1 verification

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
