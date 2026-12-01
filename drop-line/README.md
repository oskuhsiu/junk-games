# Drop Line

Drop Line is a Godot 4.7 downhill longboarding game. Ride ten coastal ridge stages, each about 1.3 km long, from a pine-shaded summit to a sunlit gate above the bay. A fast, tucked run takes about 30 seconds per stage.

## Play

Run `godot --path game` from this directory. On macOS you can also double-click `Play.command`. The game starts rolling at 65 km/h.

| Input | Action |
| --- | --- |
| A / D or Left / Right | Carve |
| W or Up | Aero tuck |
| S, Down, or Space | Powerslide brake |
| R | Restart the current stage |
| Shift+R | Start a new campaign at Stage 1 |
| C | Cycle Thrill Cam, Chase, and Helmet |
| Esc | Pause or resume |

Carve around a launch rock or hit it to vault the board. You can steer in the air to line up a landing. The road narrows from 4.8 m at the first summit to 3.4 m on the final spine. Stage 1 has two rocks and one blind crest. Stage 10 has 25 rocks and four crests.

Cross a finish gate to carry your speed into the next stage. The tenth gate completes the campaign and holds the finish. Leaving an unprotected edge starts a 3.2-second freefall. A fall on Stage 3 sends you to the start of Stage 2. A fall on Stage 1 sends you back to its summit.

## Scripted runs

Instantiate `res://scenes/main.tscn` and add it to the scene tree. Distances are metres along the banked road. Lateral positions are metres from its center, positive to the rider’s right.

| Root method | Behavior |
| --- | --- |
| `load_stage(stage_num, distance_m = 0.0, speed_kmh = 65.0)` | Start a fresh run on the centerline of the requested stage. Stage numbers are clamped to 1–10. |
| `get_stage_info()` | Read the stage number, name, count, course length, vertical drop, estimated time, road widths, ridge interval, crest stations and launch rocks. |
| `reset_run(distance_m = 0.0, speed_kmh = 60.0)` | Reset the current stage attempt and run counters. The input override stays in effect. |
| `set_input_override(steer = 0.0, tuck = 0.0, slide = 0.0)` | Drive the regular physics. Steer ranges from −1 to +1. Tuck and slide range from 0 to 1. |
| `clear_input_override()` | Return control to the keyboard. |
| `set_camera_mode(mode)` | Select Thrill Cam (0), Chase (1), or Helmet (2). |
| `set_paused(paused)` | Pause or resume the simulation. |
| `get_run_state()` | Read stage and rider telemetry, camera mode and field of view. |

For example, this drives into the first rock using the same steering input as a player.

```gdscript
game.load_stage(1)
var rock: Dictionary = game.get_stage_info()["rocks"][0]
game.load_stage(1, rock.distance_m - 60.0, 165.0)
while game.get_run_state()["launch_rock_hits"] == 0:
    var offset: float = game.get_run_state()["lateral_m"]
    game.set_input_override(clampf((rock.lateral_m - offset) * 1.1, -1.0, 1.0), 1.0)
    await get_tree().physics_frame
```

Each rock has `distance_m`, `lateral_m`, `half_width_m`, `half_length_m` and `height_m`. Use `ridge_start_m`, `ridge_end_m` and `crest_distances_m` to stage capture runs.

For GPU captures, select the stage during a scene update and read the viewport texture after `RenderingServer.frame_post_draw`.

Run state includes `stage`, `stage_count`, `stage_elapsed_s`, `launch_rock_hits`, `last_respawn_stage`, `phase`, `speed_kmh`, `altitude_m`, `lateral_m`, `fov_deg` and `airborne_s`. Phase is `riding`, `airtime`, `freefall` or `finish`. Both crests and rocks produce airtime. During a cliff fall, `distance_m` holds at the departure station while `position`, `velocity` and `fall_time_s` continue to change.

The stage timer and rock-hit counter start at zero on each stage entry. `last_respawn_stage` starts at zero for a fresh run and records the stage where the last cliff fall returned the rider.

## Verification

Run the import and the full campaign check from this directory.

```sh
godot --headless --path game --import --quit
godot --headless --path game --fixed-fps 120 --disable-render-loop --audio-driver Dummy --script res://tests/campaign.gd
```

## Art credit

The cliff material uses Greg Zaal and Dario Barresi’s CC0 rock scan. The game texture packs its color and height maps together. [Rock Face on Poly Haven](https://polyhaven.com/a/rock_face)
