# What the Fun Car — Product Specification

This specification defines the product and its acceptance criteria. The local aye tracker records each ticket’s status. [Ticket tree](TICKETS.md) · [Work packages](PLAN.md) · [Design catalogue](ROADMAP.md)

## Problem Statement

The player wants to hold an iPad as a steering wheel and drive an entertaining, fast-feeling racing game. Device rotation must turn the car while the rendered scene stays aligned with Earth's gravity. Accelerator and brake controls must remain reachable without changing the two-handed grip. The game should grow from a controlled closed-circuit prototype into varied vehicles, maps, computer opponents and optional item racing.

The project is independent of good-driver. Its track and scrolling gameplay are not a baseline to preserve. Development needs one shared specification, observable acceptance criteria and claimable tasks so agents can continue without reconstructing the conversation.

## Solution

Build a fully open-source Godot game named **What the Fun Car**, initially targeting native iPad. The first milestone is one car on a closed circuit, with tilt steering, right accelerator, left brake, controlled sliding, multiple camera views, physical obstacles, event feedback and a complete timed-lap loop.

Validation proceeds through engine runtime, iPad Simulator and physical iPad. Simulator results establish native iOS startup, rendering and interaction where actually exercised; they do not establish physical gravity sensing or handheld comfort.

The first expansion adds vehicle classes and simple appearance changes, multiple circuits, AI racers and switchable item racing. A broader portfolio records 36 directions across deeper competition, working vehicles, varied worlds, creative tools, multiplayer, accessibility and open-source engineering. Near-term slices have defined work packages; later ideas may retain unspecified details. Recording an idea does not commit to implementing it.

## User Stories

### Alder Vale passenger railway

The Garage's **Alder Vale Railway** action boards diesel No. 27 with one observation coach. Six segments and four spring turnouts form continuous routes across the coastal plain. **Points** works the nearest available facing turnout in the direction of travel. Both vehicles follow the committed path until the whole train clears. At the two diamond crossings each line keeps its own alignment. The board, map and trackside indicator show the selected route.

Select a persistent throttle notch from R3 through 0 to F8 using the right lever, or W/Up, S/Down and X. Speed smoothly approaches the selected target, with an exact stop before changing direction. Space or BRAKE overrides traction. Stop within 12 m of a platform marker and tap the door icon below BRAKE or press O. The icon shows the panels together when closed and apart when open. Bring the coach threshold within 8.5 m of the queue, let passengers alight before boarding, then close the doors and reselect traction. Six seats carry passengers with fixed destinations and 150 seconds of patience; opening at their destination before expiry locks a $1 fare, credited at completed alighting. Late passengers remain aboard until another legal opening and earn $0. Queues refill every 20 seconds, deferred at the open station. The service HUD shows next station or signed stopping error, door status, destination counts, late counts and session income. Pause, focus loss and background freeze the entire operation until Resume; Restart and reboarding reset it. Tilting and the gyroscope control looking; Chase follows above the trailing end in both directions with zoom controls (−/+, pinch, wheel, -/=) to show the stop and queue lines. Cab and reverse Observation views remain available. Returning to Garage restores the selected road event. [Railway atlas, driving controls and evidence](alder-vale-railway.html)

### Free driving

The Garage's **Free Drive** action offers Port Alder, Copper Basin, Pine Pass, Sunlit Room and Metro City. Copper Basin connects a quarry-rim haul road to a route across the pit. Pine Pass connects a forested mountain loop and a meadow trail. **Pause → Change Map** opens the destination picker during a drive.

On Port Alder, all four aircraft start on the 512 m runway at Alder Airfield and can taxi south into town. The locomotive and road vehicles start on Market Street. Two-way streets connect the town centre, the eastern cannery and the western orchards. The orchard road rises over a hill. Cannery Row has a dry gully with two entrances, and the southern coastal road branches into a paved hairpin and a shorter gravel climb. The street edges open directly onto drivable land. Houses and sheds have physical walls. Groups of cones, crates, oil drums, folding signs and spare tires occupy alternating lanes and some open yards. In a fresh session all 17 streets offer these encounters, with gaps up to 40 metres. The water tower has an open passage between its supporting legs.

Metro City's 1.0 × 1.0 km road network covers Midtown Strip, Financial Core, Civic Circle, Uptown Park, Old Town Alleys, Transit Quarter, Arts District and Harborfront. It includes a counterclockwise roundabout, two diagonal avenues, a curved waterfront promenade, a park loop and narrow Old Town alleys. Traffic lights, moving traffic, pedestrians and the elevated train run during the drive.

**Bus Transit** starts when Metro Bus or City Bus enters Metro City. The three routes are M1 City Loop, M2 Diagonal Express and M3 Harbor Ring. Stop in a marked yellow bay to let passengers off first and then board the waiting queue, up to 12 riders. Each completed drop-off earns $1. Precise stops speed up transfers. The HUD shows the route, onboard count, destinations and earnings. The eight stops refill over time and occasionally receive a rush-hour queue.

**Taxi Service** starts with Metro Taxi. Slow inside a hailer’s roadside circle to pick them up, then slow at the marked drop-off. Short, cross-city and VIP trips pay base fares of $3, $5 and $8. On-time trips can add speed and smoothness tips and a streak bonus. Overtime trips pay $2. Old Town alleys are available as taxi shortcuts and excluded from bus guidance.

**Route Assist** starts enabled and shows road arrows, a minimap path, the next maneuver and distance. Press **N** or the **GPS** button to toggle guidance. Press **L** or the button below GPS to switch bus routes, choose a waiting hailer when the taxi is empty, or cycle eight landmarks in other vehicles. An occupied taxi guides you to the drop-off. Pause holds service timers, and Restart resets passengers, earnings and the route selection. **Settings → Comfort → Language** switches between Traditional Chinese and English.

All vehicles retain steering, both cameras, brakes and reverse. Emergency vehicles retain their sirens. The HUD shows the current district, trip distance, speed and heading on the street map. Restart restores the road objects and the selected vehicle’s starting position. [Street map and driving examples](port-alder.html)

At parking speeds each vehicle has its own steering curvature in Drive and Reverse. Full low-speed lock is available through 12.6 km/h, with a smooth transition to normal road steering by 36 km/h. The iPad reaches full steering input at 38 degrees of tilt. [Measured turning circles](port-alder.html#steering)

### Flying over Port Alder

**Fly** opens a choice of the current vehicle, a seagull, a pigeon or an eagle. Tilting from the starting grip controls pitch and bank. Birds flap through a climb and spread their wings to glide in level flight or a descent. The chase camera frames the full wingspan. Pausing holds the current wing pose. Vehicles retain their paint and fitted exterior. Translucent clouds and navigation balloons mark the route and let players pass through. An impact with the island or sea returns the same bird or vehicle to level flight after the crash effect.

The Garage offers a single-engine airplane, a biplane with stacked wings and struts, a high-wing twin turboprop and a swept-wing jet airliner. Each uses the same airframe and landing gear for flight and taxiing. The single-engine airplane, biplane and turboprop have animated propellers.

Stories 1–33 capture the confirmed baseline and core direction. Stories 34–69 reserve extension design space and map to E01–E36 in ROADMAP. Stories 70–72 specify the vehicle fleet planned after Postcard Rally. The selected slice and its acceptance determine implementation scope.

1. As an iPad player, I want to steer by rotating the tablet like a wheel, so that driving uses the device I am holding.
2. As an iPad player, I want the scene's bottom to point toward Earth, so that turning the tablet does not tilt the game world with its frame.
3. As an iPad player, I want continuous visual compensation at diagonal, portrait and inverted device angles, so that there are no orientation snaps at quarter turns or 180 degrees.
4. As an iPad player, I want to calibrate a comfortable neutral grip, so that straight steering does not require an awkward pose.
5. As an iPad player, I want calibration to leave gravity alignment unchanged, so that centering the wheel does not rotate the scene.
6. As an iPad player, I want a stable result when the display is temporarily flat, so that the scene does not jump when there is no unique downward edge.
7. As a two-handed player, I want pedals at the side-middle thumb positions, so that I can press them while keeping a secure grip.
8. As a player, I want the right pedal to accelerate and the left pedal to brake, so that the two controls have distinct roles.
9. As a player, I want simultaneous touches and independent finger release, so that releasing one pedal does not cancel or latch the other.
10. As a player, I want held braking to stop the car even with accelerator input, so that the car remains controllable.
11. As a player, I want acceleration and speed to be perceptible through motion and sound, so that driving feels energetic.
12. As a player, I want to initiate and recover from a controlled drift, so that cornering involves more than lateral movement.
13. As a player, I want tire feedback to grow with sliding and stop with recovered grip, so that I can perceive traction.
14. As a player, I want impacts to react to direction and strength, so that small objects and strong collisions feel different.
15. As a player, I want road and collision feedback without losing gravity alignment, so that effects do not defeat the main camera requirement.
16. As a player, I want an unobstructed first-person view, so that I can focus on the road.
17. As a player, I want to switch to a view showing the car, so that I can see sliding and appearance without resetting the race.
18. As a player, I want a closed first test circuit with varied corners and a straight, so that the same handling situations can be repeated.
19. As a player, I want real road barriers and obstacles, so that contact changes driving instead of passing through scenery.
20. As a player, I want valid ordered checkpoints and full-lap timing, so that shortcuts or a shortened first lap do not create false records.
21. As a player, I want local best-lap persistence, so that I can compare later attempts after restarting the game.
22. As a player, I want pause and resume to preserve driving state and momentum, so that pausing does not stop or reset the car.
23. As a player, I want a deliberate restart action, so that I can recover and repeat a test lap.
24. As a player, I want to change car color and simple exterior parts, so that vehicles can have a personal appearance.
25. As a player, I want ordinary, public-service, utility, construction, public-transport and tank vehicles, so that unexpected vehicles can share the racing game.
26. As a player, I want meaningful handling differences between vehicle classes, so that choosing a vehicle changes the experience.
27. As a player, I want multiple maps, so that I can race different routes rather than only change a background color.
28. As a player, I want computer opponents, so that I can race without requiring other people.
29. As a player, I want to turn item mode off, so that I can run a pure race.
30. As a player, I want an item-racing mode, so that optional race events can add variety.
31. As a maintainer, I want the complete project and usable asset sources to remain open and redistributable, so that the project can be shared and modified without a closed-source requirement.
32. As a maintainer, I want Simulator validation before physical testing, so that iOS launch and interface problems can be found without waiting for a device.
33. As a working agent, I want explicit acceptance, dependency and handoff records, so that I can claim bounded work and report only verified results.
34. As a player, I want saved steering and pedal settings, so that the game fits my grip and range of movement. (E01)
35. As a player, I want meaningful weight, grip, suspension and surface responses, so that different driving situations require different decisions. (E02)
36. As a player, I want more everyday, specialist and unusual vehicle variants, so that choosing a vehicle can create a different kind of fun. (E03)
37. As a player, I want a garage with appearance presets, parts and liveries, so that I can keep and compare my own vehicle designs. (E04)
38. As a player, I want a complete selection, start, race, result and retry flow with optional race formats, so that each session has a clear goal and outcome. (E05)
39. As a player, I want distinctive circuit themes and route variants, so that learning another map involves new corners and choices. (E06)
40. As a player, I want computer drivers with different skills and roles, so that competition, training and missions can work without another person. (E07)
41. As a player, I want optional item sets and unusual rules with readable counterplay, so that a fun race can vary while pure racing remains available. (E08)
42. As a player, I want distinct speed, traction, road and impact feedback with adjustable views, so that I can understand the car through sound and motion. (E09)
43. As a player, I want comparable records, sector times and ghosts, so that I can see where I improve under the same conditions. (E10)
44. As a new player, I want short lessons, demonstrations and optional driving aids, so that I can learn the handheld controls at my own pace. (E11)
45. As a player, I want drift, precision, obstacle and short timed challenges, so that I can enjoy focused sessions without entering a full race. (E12)
46. As a player, I want cups, challenge collections and optional progression, so that several sessions can form a longer goal. (E13)
47. As a player, I want day, night, weather and road-condition variations, so that familiar routes can provide different driving situations. (E14)
48. As a player, I want readable moving hazards and interactive objects, so that I can react to events along the route. (E15)
49. As a player, I want point-to-point, hill-climb and rally stages, so that a run can lead to a destination rather than repeat a loop. (E16)
50. As a player, I want off-road routes and terrain challenges, so that vehicle choice and route finding matter outside paved circuits. (E17)
51. As a player, I want practice areas and free-driving regions with optional traffic, so that I can explore or choose an activity without immediately racing. (E18)
52. As a player, I want stunt courses and toy-like playgrounds, so that unusual vehicles can perform playful challenges. (E19)
53. As a player, I want delivery, passenger, rescue and construction tasks, so that working vehicles have goals related to their jobs. (E20)
54. As a player, I want optional pursuit, arena and tank-action branches, so that vehicle confrontation can have its own rules and controls. (E21)
55. As a player, I want optional damage, energy and repair rules, so that protecting and managing a vehicle can become part of a chosen mode. (E22)
56. As a player, I want specialist mechanisms such as trailers, articulated bodies and loading equipment, so that special vehicles can do more than change shape. (E23)
57. As a player with friends nearby, I want turn-taking, shared challenges and local multiplayer options, so that we can play with the devices and inputs we have. (E24)
58. As a remote player, I want optional private races and cooperative sessions, so that I can play with friends elsewhere. (E25)
59. As a player, I want replays, photography, spectating and file sharing, so that I can review and preserve interesting driving. (E26)
60. As a creator, I want track and challenge editing, so that I can build and test my own playable routes. (E27)
61. As a creator, I want documented content packs and imports, so that vehicles, maps and other contributions can be added coherently. (E28)
62. As a player, I want reproducible seeded routes and event combinations, so that new challenges can also be shared and repeated. (E29)
63. As a player, I want a coherent visual, musical and humorous identity, so that varied content still feels like What the Fun Car. (E30)
64. As a player with different movement or sensory needs, I want adjustable presentation and alternative interaction, so that the game can fit my needs. (E31)
65. As a player, I want reliable local profiles, settings and interruption handling, so that returning to the game preserves clear progress and state. (E32)
66. As an iPad player, I want measured quality and content choices, so that added vehicles and effects remain within the device's tested limits. (E33)
67. As a player on other hardware, I want platform, controller and feedback options explored, so that the core driving idea can reach devices that support it. (E34)
68. As a contributor, I want traceable assets, import examples and reproducible builds, so that I can build and extend the complete open-source project. (E35)
69. As a maintainer, I want repeatable driving scenarios and focused diagnostic tools, so that new handling, AI and content problems can be reproduced and assessed. (E36)
70. As a player, I want twenty duty vehicles with twenty different short jobs, so that choosing a bus, a freight truck, a road roller or a crane changes what I do and how my result is judged. (E03, E20, E23)
71. As a player, I want a patrol car, a fire engine and an ambulance to have distinct sirens, a visible on/off state and a mute control, so that I can recognize the vehicle by ear and control its sound throughout a callout. (E03, E09, E31)
72. As a player, I want a passenger van, an SUV, a city hatchback and a four-door sedan alongside the two existing racers, so that I can drive everyday vehicles with different handling in the existing events. (E02, E03, E05)

## Implementation Decisions

- Use Godot 4.7 and GDScript for the current prototype. Keep game-specific source, assets, export settings, documentation and generated outputs together in the dedicated project folder.
- Use the English name What the Fun Car without inventing a Chinese title. The current project is for open-source personal use; commercial closed-source compatibility is not a selection gate.
- Keep motion input, arcade vehicle physics, track geometry, race orchestration, HUD and audio as the existing module boundaries. Reuse them before adding another abstraction or dependency.
- Steering uses a calibrated relative angle. Visual compensation uses the absolute projection of gravity onto the display plane. Steering dead zones and maximum steering angles must not limit visual compensation.
- On the Godot 4.7 iPad export, the measured gravity vector uses the device’s portrait axes. At the iPad input boundary convert (x, y, z) to (−y, x, z) for the fixed Home-right landscape interface. The camera, steering and bottom-edge selection all consume this screen-space vector. Other platforms use their existing screen-space input.
- Keep iPadOS in a fixed landscape coordinate system. The game starts with the long edge below the screen when the Home button is on the right. When the angle between the current bottom and projected gravity exceeds 120° in either direction, turn the HUD and pedal hit regions 180° and measure steering around the new bottom. Exactly 120° retains the current bottom. After a switch at 121°, returning through 60° retains the opposite edge and returning below 60° restores the original. The world camera stays continuously gravity-aligned.
- Pedal centers initially sit at about 55% of display height, with generous touch targets. Simulator verifies layout and event behavior; actual thumb reach remains a physical-iPad acceptance item.
- A completely horizontal display has no unique edge closest to Earth. Hold the last valid scene direction through this posture and reconnect continuously when the projected gravity direction is meaningful.
- Use a compact arcade vehicle with real collisions and controllable lateral grip. A brake tap or lift-off during a sufficiently fast turn may initiate a slide; counter-steer and throttle can recover. Holding brake has priority over propulsion.
- Express weight transfer, sliding and impacts with vehicle animation, camera translation, sound and effects. Decorative camera roll must not override gravity alignment.
- First-person and chase views share vehicle state, race progress and gravity compensation. A detailed cockpit is not required for the first milestone.
- Use actual static closed-circuit geometry and collision surfaces. The initial circuit supports straight-line acceleration, sweepers, tight corners and S bends.
- Start timing from the start/finish position and require ordered checkpoints. Save only valid complete laps. Restart clears the active attempt; pause retains pose, linear/angular motion and clock state.
- All vehicles expose Drive and Reverse on the ground. Shifting requires a stop and a stowed fire pump. The accelerator drives in the selected direction, the brake stops either direction, and race progress requires forward gear.
- Keep local lap persistence at the existing race boundary. Test runs use isolated records and must not populate normal personal-best storage.
- iPad body haptics are unavailable. Audio, camera translation, brake lights, vehicle motion and effects provide the first implementation of feedback. Physical vibration on another supported device or accessory is a separate future integration, not an iPad promise.
- Use the existing Compatibility renderer for Simulator support. Simulator builds must select the simulator SDK and an architecture runnable on the current host rather than reuse the physical-iPad binary.
- Simulator functional checks use reduced 3D render scale with native-resolution HUD and unchanged device/desktop quality. Real-time handling and frame timing remain physical-iPad acceptance items.
- Keep physical-device and Simulator build outputs distinct, reproducible from the public export example, and unsigned by default. No App Store release or automatic physical-device installation is required.
- Later vehicle definitions retain the same player-control semantics. A tank is initially a drivable vehicle; weapons, combat and track-differential controls have not been requested as requirements.
- Later pure racing and item racing share the race foundation. Disabling items must disable their pickups, effects and damage rules, rather than leave hidden item behavior active.
- Additional map types and the first item set still require concrete gameplay decisions before implementation. Do not silently interpret those as an open world, combat mode or a specific commercial game's rules.
- Preserve original third-party licenses and sources. GPL, AGPL, LGPL, MPL, CC0 and appropriate shareable content licenses can be considered. A free download that prohibits source-asset redistribution is not automatically suitable for the complete public project.
- Use aye as the current project issue tracker. Agents claim tasks with distinct actors, record actual evidence and blockers, and keep implementation, acceptance and publication states separate.
- Keep a broad design catalogue with stable E01–E36 direction IDs. Development horizons and design depth are separate; distant detail may remain unspecified. Candidate ideas retain a place even when no implementation is selected.
- The first expansion defines a complete finite session flow and stable identities for vehicles, map/route versions, modes and result-affecting rules. Records from different combinations must not overwrite each other.
- Reuse existing game, input, vehicle, track, HUD, audio and local-storage boundaries for near-term slices. File ownership and any additional modules are decided by the selected implementation task.
- Keep future branches independent unless they have a real prerequisite. Networking architecture, world streaming, replay representation and content-pack execution remain undecided until a bounded design or experiment selects them.
- The E01–E36 catalogue keeps stable direction IDs. Selected slices have their own scope, acceptance criteria and prerequisite tickets. Each experiment has an observable decision about proceeding. Further candidates stay in their direction until selected.

## Testing Decisions

- Test observable driving and race behavior through the existing game/input boundary. Prefer full-loop runtime checks over tests that repeat private calculations.
- Retain the existing gravity-projection, physical-vehicle and full-lap checks as prior art. They already cover injected rotation, brake priority, drift/recovery, actual collisions, ordered checkpoints and isolated persistence.
- Keep three evidence layers separate: engine-event/runtime validation, native iPad Simulator validation, and physical-iPad validation. Passing one layer does not close another layer's task.
- Simulator acceptance includes a simulator-target build, installation and native launch on an identified iPad device/runtime, actual rendered screenshots, pedal interaction, view switching, pause/resume momentum, restart and local record behavior where exercised.
- Record whether Simulator input came through native touch/automation or injected engine events. If native event delivery is unavailable, report that limitation rather than label native interaction passed.
- Check handheld layout at landscape tablet aspect ratios. Both side-middle pedals must remain visible and independently operable without covering primary race information.
- Physical acceptance includes a real iPad rotating through diagonal, 90-degree and inverted poses, calibration in a tilted grip, simultaneous pedal use, flat-posture recovery, comfort and measured frame timing.
- A screen recording alone cannot prove gravity alignment relative to Earth. Use a physical reference with the tablet in view or equivalent device-angle evidence for that requirement.
- Observe audio/visual responses during drift, light contact, a strong impact and braking. No test may claim iPad vibration or listening evidence it did not actually obtain.
- Maintain independent review and targeted retesting for changed runtime behavior. Existing pause-momentum and first-lap corrections remain regression acceptance cases.
- Keep known accelerated-headless audio shutdown warnings visible until their scope is resolved. Native rendered runs previously exited cleanly; this does not prove every audio backend is clean.
- A complete milestone requires its actual acceptance evidence. Missing device checks stay open or blocked; they are not silently waived because an agent or user is AFK.
- Validate planning through direction coverage, player-flow walkthroughs, consistent task scope/dependencies and working document references. This is evidence of a usable plan, not evidence of implemented gameplay.
- When extending records or sessions, directly exercise different car/map/rule combinations, valid and invalid completion, pause momentum, retry and isolated persistence through the race boundary.
- Before selecting a distant idea for implementation, add the finite player loop, target boundary, failure conditions and observable acceptance needed for that slice. Hardware and service capabilities remain research questions until verified.

## Out of Scope

Postcard Rally 0.2 implements a finite solo session, two cars, two courses and optional stamp gates. The broader catalogue, physical hardware checks and external publication have separate acceptance criteria.

Coast Dispatch 0.3 adds three playable emergency vehicles, three scored standalone calls on Breakwater Bay, and their sirens. All five vehicles can enter the existing races. See the [gameplay report](coast-dispatch.html) and [verification](verification.md).

- App Store publication, monetization, accounts, cloud services and online multiplayer in the current milestone.
- A full realistic tire, drivetrain or gearbox simulator as a prerequisite for the first playable.
- Android delivery or Android device testing in the current milestone.
- Detailed cockpits for every vehicle, tank combat, destructible worlds or a complete open world without a later gameplay decision.
- iPad body vibration and unverified accessory-haptics integration.
- Implementing every vehicle, map, AI and item feature before finishing the first playable's acceptance.

## Further Notes

Postcard Rally includes the Rally Pickup, Comet GT, Breakwater Bay and Red Mesa. Both cars support both views, paint, tilt steering, physical obstacles and drift. Time Trial and Stamp Run have separate official records. Engine-driven laps and native interaction results are in the [illustrated report](postcard-rally.html).

The vehicle expansion has one implementation ticket per new vehicle. Each duty vehicle has a job, a success condition, an invalid attempt, handling cues and sound. The twenty duty vehicles, four civilian additions and three emergency sirens have a separate fleet acceptance milestone. [Fleet plan](FLEET.md)

Current build and runtime results are maintained in [verification](verification.md), with task state and continuation details in [PLAN](PLAN.md) and the project handoff. The handheld and fleet tickets include the player’s observations on build 14. Waived hardware checks retain their original acceptance notes.

The finite core sequence remains first-playable acceptance → vehicle/map/AI/item expansion with session and record identity → expanded integration validation. ROADMAP adds parallel branches for competition depth, new worlds and working-vehicle modes, creative tools, multiplayer and platform experiments. The roadmap index links all 36 directions to their scoped work or accepted deliverables. The ticket tree identifies the dependencies and outstanding hardware work.
