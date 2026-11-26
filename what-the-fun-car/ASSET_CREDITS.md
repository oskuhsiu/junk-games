# Sources and licenses

| Files | Source | License |
| :--- | :--- | :--- |
| `assets/cars/vehicle-truck-yellow.glb`, `assets/cars/Textures/colormap.png`, `assets/cars/smoke.png` | [Kenney Starter Kit Racing](https://github.com/KenneyNL/Starter-Kit-Racing), revision `2f2e5f2646dda89cb21d4e8539bab60c6e955dc8` | CC0, as stated in the source README |
| `assets/cars/offroad/` | The supplied procedural Three.js model in `offroad-pickup/index.html`, adapted for driving with four wheel pivots and baked surface wear. | Model supplied for use in What the Fun Car. |
| `assets/audio/engine.ogg`, `assets/audio/impact.ogg` | Kenney Starter Kit Racing, same revision | CC0 |
| `assets/audio/impacts/` | What the Fun Car contributors. Original synthesized contact, fracture and collapse sounds. | MIT |
| `assets/audio/music/` | What the Fun Car contributors. Original instrumental score, garage and driving arrangements, and synchronized driving percussion. | MIT |
| `assets/audio/world/` | What the Fun Car contributors. Original engine loops and soundscapes for Port Alder, Copper Basin and Pine Pass. | MIT |
| `assets/audio/skid.ogg` | Landeplage, distributed in Kenney Starter Kit Racing | CC0, as stated in the source README |
| `assets/type/BarlowCondensed-BlackItalic.ttf` | [Google Fonts Barlow Condensed](https://github.com/google/fonts/blob/89f5431ff0db41bd2fe3f7ba21a723a01622428b/ofl/barlowcondensed/BarlowCondensed-BlackItalic.ttf) | SIL Open Font License 1.1, see `third_party/BarlowCondensed-OFL.txt` |
| `assets/type/Barlow-SemiBold.ttf` | [Google Fonts Barlow](https://github.com/google/fonts/blob/89f5431ff0db41bd2fe3f7ba21a723a01622428b/ofl/barlow/Barlow-SemiBold.ttf) | SIL Open Font License 1.1, see `third_party/Barlow-OFL.txt` |
| Arcade lateral-grip and drift-control approach in `scripts/arcade_car.gd` | [tomaga-dev/DriftCarG4](https://github.com/tomaga-dev/DriftCarG4), revision `e90c910d264db3b80dca41095a3661cccb04082e` | CC0 |
| Original game code, Comet GT bodywork and rally liveries, crash effect, course geometry and scenery, sky and surface shaders, postal artwork, UI, icon, synthesized race cues and wind audio | What the Fun Car contributors | MIT |
| Airplane, Biplane, Twin Turboprop and Jet Airliner | What the Fun Car contributors. Original procedural models, liveries and propeller animation. [Editable Godot source](scripts/airplane_visual.gd) | MIT |
| Box truck, roller, city bus and tracked exhibition vehicle in `assets/cars/fleet_bodywork.gd`, vehicle body kits, Alder Airfield, flight cloud shader and beacon balloons | What the Fun Car contributors. Original procedural geometry and materials. | MIT |
| `assets/birds/seagull.glb` | Innerscene Corp., [Seagull](https://www.innerscene.com/tools/library/3d-parts/seagull-dc308258). What the Fun Car contributors adapted the perched body for flight and added articulated wings, a wingbeat and a glide pose. | Source model [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Original additions MIT. |
| `assets/birds/pigeon.glb` | dudecon, [Animated Bird, Pigeon](https://sketchfab.com/3d-models/animated-bird-pigeon-797d27b68af3453e865149435df6aa30). Contributors adapted the scale, orientation and plumage colours, widened the lowest downstroke, retimed the wingbeat and held a frame from the authored glide. [Original Blender file](https://peripheralarbor.com/bird.blend) | Listed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The author also dedicates the work to the public domain. |
| `assets/birds/eagle.glb` | Quaternius, eagle from [Animal Pack Vol. 2](https://opengameart.org/node/78596). Contributors adapted the original rig and flying cycle, held an open-wing frame for gliding, and coloured the coverts, primaries and tail. | Source model and animation [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Original additions MIT. |
| Alder Vale Railway trackwork, coastal landscape, diesel No. 27, observation coach, railway controls, synthesized horn, wheel joints, engine and switch sounds | What the Fun Car contributors | MIT |
| `assets/cars/emergency_bodywork.gd` and `scripts/dispatch_scenery.gd` | What the Fun Car contributors. Original procedural bodies, equipment, lamps, parade float, dock fires, pickup tent and clinic. Model geometry is built in metres, with four named wheel pivots. Model +Z is rotated to the vehicle’s −Z driving direction. | MIT, source and exported models may be redistributed with the project notice |
| `assets/audio/siren_patrol.wav`, `siren_fire.wav`, `siren_ambulance.wav`, `fire_pump.wav` | What the Fun Car contributors. Original additive and phase-modulated synthesis. The pump includes seeded noise. Mono 32 kHz 16-bit PCM loops. | MIT, including redistribution of the source WAVs |
| `assets/cars/vehicle_bodywork.gd` | What the Fun Car contributors. Original procedural passenger vehicles, commercial chassis, movable equipment and materials. | MIT |
| `assets/audio/*_motor.wav`, `van_slide_lock.wav`, `suv_rebound.wav`, `sedan_tire.wav` | What the Fun Car contributors. Original harmonic engine loops, synthesized latch and spring transients, and filtered rolling noise. Mono 22.05 kHz 16-bit PCM. | MIT, including redistribution of the source WAVs |
| `docs/coast-dispatch.html` | What the Fun Car contributors. Screenshots of the running Godot project, including a staged fleet portrait. The report embeds the three original sirens. | MIT for original content. Font notices accompany the bundled fonts |
| `scripts/port_alder*.gd` and `docs/port-alder.html` | What the Fun Car contributors. Original island layout, buildings, field and harbour scenery, physical cargo and in-engine photography. The report map uses the game's street and lot coordinates. | MIT for original content. Bundled Barlow fonts retain their OFL notices |
| Fleet work bays, tools, cargo, service scenes, road trials and the Tailwind gate | What the Fun Car contributors. Original procedural scenery and synthesized equipment sounds in the fleet duty scripts. The recovery vehicle carries the game's Comet model. | MIT for original scripts, sounds and geometry. Reused model and font notices appear above. |

Third-party notices are included in `third_party/`. The source templates' maps, vehicle rig and dashboard are not included.

The [fleet plan](docs/FLEET.md) lists the vehicle families and their individual assignments.
