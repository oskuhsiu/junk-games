# What the Fun Car handoff

This handoff records the earlier 0.1 planning and Simulator session. Current ticket status, feature design and open prerequisites are in the ticket tree. [Ticket tree](docs/TICKETS.md) · [Game guide](README.md) · [Postcard Rally report](docs/postcard-rally.html)

Updated 2026-11-18. The first-playable/Simulator work from the AFK phase is complete within its reported boundary. The latest user request is broad extension planning: record plausible ideas even when implementation is undecided, and allow distant details to remain unspecified. Physical iPad testing is still explicitly a later session. This planning round changes documentation and local aye records only.

## Read first

- [SPEC](docs/SPEC.md): authoritative product scope and acceptance layers.
- [ROADMAP](docs/ROADMAP.md): 36 future directions, stable idea IDs, design depth and branch goals.
- [PLAN](docs/PLAN.md): nine near-term work packages, all direction-to-aye mappings and actual dependencies.
- [README](README.md): actual run/build controls and commands.
- [Verification](docs/verification.md): observed results and limits.

## Checkout and tracking

Package: `/Users/apple/Projects/games/junk-game/what-the-fun-car`.
Git/aye root: `/Users/apple/Projects/games/junk-game`.
The game is recorded on `master` in four grouped commits: prototype, build/verification, source research, and product/extension design. Read `git log` for their IDs. General `doc/` research remains untracked. Preserve it; do not clean, discard or create a nested repository/aye store. Aye is local/offline, without a remote. No source publication or remote task synchronization occurred. Generated builds, caches and local export credentials remain ignored.

Desktop baseline, Simulator build `t-6866eeb8c6814bc597df`, audio investigation `t-27401edc0370d92e3d0e` and native-interaction prerequisite `t-074b23d289a083e22415` are closed(done). The prerequisite closed only after primary accepted independent native DRIVE/GO/BRAKE evidence and both final target builds.

Full native QA `t-6941ce1ab7239d9b764a` is closed(done), claim null, after primary accepted 14/14 required native checks from independent actor `wtfc-sim-qa`. Thirteen additional native XCTest methods and reused accepted core traces have screenshot/behavior evidence. Final report: `build/qa/simulator-acceptance/report.md`; cases: `results.json`; 59 screenshot mappings: `screenshot-index.json`. No acceptance bypass was used, and no current execution claim remains.

Physical QA `t-253642ea0dd807d0428d` remains manually blocked on the later connected/unlocked intended iPad/session; its native-QA prerequisite is satisfied. Version 0.1 acceptance `t-4bfde58017f45bc8d9ec` remains dependent on physical QA. Do not silently mark either complete or substitute an iPhone. The full specification parent remains dependent on expanded acceptance.

## Current source and builds

Godot 4.7, Xcode 26.5, x86_64 Mac. Revalidate live environment before reuse. Simulator: iPad (A16), iOS 26.5, UDID `314C0B96-587F-4542-BEEA-0FD34FC5A9BE`. Bundle `com.changyow.whatthefuncar`, version 0.1.0(1), iPad family [2].

Both final unsigned Debug builds passed:

- `python3 tools/build_ios.py --simulator`: `build/ios-simulator/DerivedData/Build/Products/Debug-iphonesimulator/WhatTheFunCar.app`, x86_64/iPhoneSimulator.
- `python3 tools/build_ios.py`: `build/ios/DerivedData/Build/Products/Debug-iphoneos/WhatTheFunCar.app`, arm64/iPhoneOS.

Xcode logs remain in each output folder. `build/final-build-evidence.json` records final source/binary/platform/PCK identities. Both current PCKs have SHA256 `6fed992a753c3a6b3802ba5540e045daf38c30adfc0e525468ba633c4ca72f75`.

The only retained rendering correction is `rendering/scaling_3d/scale.simulator=0.125` in `project.godot`. This uses Godot's built-in Simulator feature, preserves native 2D HUD geometry, and leaves physical/desktop default 3D scale unchanged. Original sky/game code is restored: `scripts/game.gd` SHA256 `15200ecaf7f7cb975d51a8fb1dd16e8251af8c0294da905c8694dd9c0e323bca`. Current project config SHA256 `16d008cf9aad639395210850123d5b9a73a6bedb9e6598ad52b8496d59b22a83`.

## Native verification boundary

Do not repeat CUA binding to Simulator: it stalled despite its requested timeout and was interrupted. App-anchored XCTest accessibility snapshots also took 23–40 seconds. Current native tests use guarded XCTest event-record/synthesizer APIs, with screen screenshots/OCR and no game AX queries or Godot input injection. All private test code is confined to ignored build directories.

An isolated UIKit counter recorded actual touch locations and validated the coordinate boundary. For this target's 1180x820-point interface LandscapeRight (3), convert game `(x,y)` to native portrait `(820-y,x)`; event record is `UIInterfaceOrientationLandscapeRight`, device is `UIDeviceOrientationLandscapeLeft`. The iPad-specific artifact orientation differs from the generic plist orientation. Do not infer it from the test runner. Native screen ID 1 versus default event display 0 was not the observed problem. Details: `build/qa/uikit-input-validation/REPORT.md` and copied state JSONs.

Independent prerequisite evidence: `build/qa/simulator-resolution-retest/report.md` and `results.json`. True-ready DRIVE required an actual DRIVE/zero-clock screenshot before a single native tap and observed running HUD afterward. GO showed 9/28/46 km/h while held and 54 after release; BRAKE showed 33 then zero; later settled captures show release. These are actual behavior results, beyond successful callbacks.

The original-resolution 15-second pedal case failed: clock advanced only 0.14 seconds over 34.157 wall seconds, speed stayed zero. The identical Simulator-scale case advanced 3.86 clock seconds over 34.133 wall seconds and showed real movement/control response. These are clock observations, not FPS. Simulator rendering remains coarse and slow; use hardware for real-time handling/frame timing.

Failed sky, coordinate and readiness experiments remain preserved under `build/qa/simulator`, `simulator-render-fix`, `simulator-native-hid`, `simulator-closeout`, `simulator-final` and `simulator-corrected-input`. The sky-only change did not resolve acceptance and was reverted. Early splash/cached-counter captures were not treated as ready-game evidence. Official Godot 4.7 docs limit iOS Simulator to Compatibility; Metal was not adopted.

## Final native acceptance and retained state

Both views, pause at rest and while moving, resume momentum, moved-car restart, paint, calibration feedback, simultaneous pedals and independent release in both directions passed. Moving pause held clock 0:18.80 and visible pose; resume without GO restored 21 km/h from 22. Paint visibly changed gold to teal. Both pedals stopped the car; releasing BRAKE while retaining GO reaccelerated to 13 km/h. The opposite release direction also passed. Layout and bounded health passed with the known startup diagnostic explicitly retained. Sensor calibration response and physical thumb reach were not claimed.

The tester left the app paused and all touch paths/runners stopped. After primary acceptance and aye closure, primary intentionally terminated only the game to avoid continuing software-render CPU use while the user is AFK. Its installed app and data remain. The temporary UIKit counter app was uninstalled after its source/state/evidence were retained; other apps and the booted Simulator were preserved. The as-tested paused report/capture predates this cleanup.

To reopen the installed current Simulator build:

```bash
xcrun simctl launch 314C0B96-587F-4542-BEEA-0FD34FC5A9BE com.changyow.whatthefuncar
```

## Extension planning and next work

Extension planning `t-8bc09e9ca9a6a7cc0361` is closed(done), claim null. Completion means the design catalogue and task map are recorded: 36 directions, 193 candidate ideas, nine near-term work packages, four new scoped tasks and 28 incomplete concept placeholders. The plan preserves the finite core acceptance chain and adds a session/record-identity prerequisite to expanded integration; future concepts do not all become prerequisites of that acceptance. New concept tickets are explicitly blocked on missing detailed design, carry `roadmap-placeholder` and `needs-design`, and have no `ready-for-agent` label. Their detailed acceptance is intentionally unspecified.

Planning checks passed for 63 local links/anchors, all 36 direction mappings, the task-state/real-dependency boundaries, the seven-section/69-story specification and 44 unchanged runtime/build-source identities. Evidence: `build/planning/verification.json`, `review.md`, `documentation.diff`, `publish-receipt.json` and `close-receipt.json`. No execution claim remains from this round.

Near-term additions cover saved control/pedal preferences, the complete session and classified-record loop, event feedback/comfort settings, and a physical content/performance budget. Existing vehicle, map, AI, item and asset tasks are reused. More distant directions include driving schools, challenges/cups, weather, rally/off-road, free-driving traffic, stunts, working-vehicle missions, optional pursuit/combat/maintenance, multiplayer, replays, editors, mods and procedural content. Their authoritative scope and returned task IDs are in PLAN/ROADMAP.

The current request authorizes design, not implementation of every recorded idea. A later selected slice must acquire finite acceptance and actual task ownership before production edits. No new source build or runtime check is implied by this documentation work.

Current first-playable/Simulator work is complete. Keep future implementation queued. The later physical session must verify diagonal/90-degree/inverted gravity alignment against a physical reference, flat recovery, independent steering calibration, two-handed reach, multitouch, drift/collisions, a valid lap and measured frame timing. Recompute the physical iPad's actual geometry/orientation instead of reusing A16 Simulator coordinates. Signed installation is separate from the current unsigned build. Preparation and exact observations were added to the physical aye task; do not start that session merely because another device becomes available while the user is AFK.

Native full-lap/record persistence was not added to the Simulator task acceptance and was not tested natively. Engine circuit/record checks passed; physical driving and a valid lap remain explicit hardware acceptance. The source and final build evidence are ready for that continuation.

## Known diagnostic limits

Native startup reproduced `mouse_get_position(): Mouse is not supported by this display server`. No crash or causal connection to the interaction delay was established; no new errors appeared during the bounded pedal case. Do not suppress a desktop emulation setting as an unproven fix: Godot 4.7 Button handles native touch and iOS reports a touchscreen. Retain this log observation for hardware follow-up.

Accelerated headless audio cleanup warnings have a game-free looping-WAV reproduction. Real-time capped execution and a 200 ms teardown-settling variant were clean; the exact engine/backend mechanism is not proven. No continuing game failure was reproduced, and no production fix was made. Evidence: `build/qa/audio-warning/REPORT.md`.

## Suggested skills

- `aye`: exact task claims, full packets, distinct retained actors, evidence and correct closure/release.
- `diagnosing-bugs`: new measurements or changed conditions before retrying a failure.
- `handoff`: refresh this continuation document without duplicating the spec.
- `visual-first-ui` in implement-only mode: preserve the approved side-middle thumb controls.
