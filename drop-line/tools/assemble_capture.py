import hashlib
import json
import math
import re
import shlex
import subprocess
import sys
from itertools import groupby
from pathlib import Path


FFMPEG = "/usr/local/bin/ffmpeg"
FFPROBE = "/usr/local/bin/ffprobe"
MEDIA_COMMANDS = []
WIDTH, HEIGHT, FPS = 1280, 720, 30
FRAME_BYTES = WIDTH * HEIGHT * 3
RAW_INPUT = [
    "-f", "rawvideo", "-pixel_format", "rgb24",
    "-video_size", f"{WIDTH}x{HEIGHT}", "-framerate", str(FPS),
]
BEATS = {
    "A": "Right-hand sweep from the summit",
    "B": "Left-hand sweep across the ridge",
    "C": "Launch-rock dodge, vault and recovery",
    "D": "Blind crest plunge and landing",
    "E": "Needle Bend cliff freefall and drop back to Twin Valleys",
    "F": "Rolling checkpoint from Stage 2 into Stage 3",
    "G": "Coastal finish approach and final stop",
}
STATE_FIELDS = (
    "distance_m", "course_distance_m", "speed_kmh", "altitude_m", "fov_deg", "lateral_m",
    "airtime_s", "airborne_s", "fall_time_s", "roll_deg", "pitch_deg",
)
STATE_HEADER = " | ".join((
    "stage", "phase", *STATE_FIELDS, "rock_hits", "respawns", "last_respawn_stage",
))


def require(condition, message):
    if not condition:
        raise ValueError(message)


def run_ffmpeg(*args, **options):
    command = [FFMPEG, "-hide_banner", "-loglevel", "error", "-nostdin", *args]
    MEDIA_COMMANDS.append(shlex.join(command))
    return subprocess.run(command, check=True, **options)


def probe(path):
    command = [
        FFPROBE, "-v", "error", "-count_frames", "-show_entries",
        "format=duration:stream=codec_name,codec_type,width,height,pix_fmt,"
        "avg_frame_rate,r_frame_rate,nb_read_frames",
        "-of", "json", str(path),
    ]
    MEDIA_COMMANDS.append(shlex.join(command))
    result = subprocess.run(command, check=True, capture_output=True, text=True)
    return json.loads(result.stdout)


def verify_video(path, count, parked_index):
    metadata = probe(path)
    streams = metadata["streams"]
    require(len(streams) == 1 and streams[0]["codec_type"] == "video", "Expected silent video")
    stream = streams[0]
    require(
        (stream["codec_name"], stream["pix_fmt"], stream["width"], stream["height"])
        == ("h264", "yuv420p", WIDTH, HEIGHT),
        "MP4 format did not match the capture target",
    )
    duration = float(metadata["format"]["duration"])
    require(
        stream["r_frame_rate"] == stream["avg_frame_rate"] == f"{FPS}/1"
        and int(stream["nb_read_frames"]) == count
        and abs(duration - count / FPS) <= 0.001
        and 24 <= duration <= 32,
        "Unexpected MP4 frame rate, count or duration",
    )
    decoded = run_ffmpeg(
        "-loglevel", "info", "-xerror", "-i", str(path),
        "-vf", "blackdetect=d=0:pix_th=0.08:pic_th=0.98",
        "-f", "framehash", "-hash", "sha256", "pipe:1",
        capture_output=True, text=True,
    )
    hashes = [
        [field.strip() for field in line.split(",")]
        for line in decoded.stdout.splitlines()
        if line and not line.startswith("#")
    ]
    require([int(row[2]) for row in hashes] == list(range(count)), "Nonconsecutive decoded PTS")
    require(
        all(hashes[i - 1][-1] != hashes[i][-1] for i in range(1, parked_index)),
        "Consecutive duplicate frames before the final stop",
    )
    require("black_start:" not in decoded.stderr, "Encoded video has near-black frames")
    return (
        f"{path.name} | H.264 yuv420p | {WIDTH}x{HEIGHT} | {FPS}/1 CFR | "
        f"{count} frames | {duration:.3f} s | silent | {path.stat().st_size:,} bytes",
        "FFmpeg decoded every frame with consecutive PTS, no consecutive identical frame "
        "hashes before the final stop, and no near-black frames (98% area threshold).",
    )


def extract_png(source, indices, path, grid=(1, 1)):
    pixels = []
    for index in indices:
        source.seek(index * FRAME_BYTES)
        frame = source.read(FRAME_BYTES)
        require(len(frame) == FRAME_BYTES, f"Short raw frame at index {index}")
        pixels.append(frame)
    filters = []
    if grid == (3, 2):
        filters = ["-vf", "scale=640:360:flags=lanczos,tile=3x2:nb_frames=6"]
    run_ffmpeg(
        *RAW_INPUT, "-i", "pipe:0", *filters,
        "-frames:v", "1", "-update", "1", str(path), input=b"".join(pixels),
    )


def verify_png(path, expected, grid):
    streams = probe(path)["streams"]
    require(len(streams) == 1, f"Expected one PNG stream in {path.name}")
    stream = streams[0]
    require(
        stream["codec_name"] == "png"
        and (stream["width"], stream["height"]) == expected
        and stream["nb_read_frames"] == "1",
        f"Invalid PNG dimensions or frame count in {path.name}",
    )
    pixels = run_ffmpeg(
        "-xerror", "-i", str(path), "-vf", "scale=96:54:flags=area",
        "-frames:v", "1", "-pix_fmt", "rgb24", "-f", "rawvideo", "pipe:1",
        stdout=subprocess.PIPE,
    ).stdout
    require(len(pixels) == 96 * 54 * 3, f"Could not decode {path.name}")
    columns, rows = grid
    tile_width, tile_height = 96 // columns, 54 // rows
    for row in range(rows):
        for column in range(columns):
            positions = (
                (y * 96 + x) * 3
                for y in range(row * tile_height, (row + 1) * tile_height)
                for x in range(column * tile_width, (column + 1) * tile_width)
            )
            require(
                len({pixels[i : i + 3] for i in positions}) > 32,
                f"Blank tile or frame in {path.name}",
            )
    return (
        f"{path.name} | PNG {stream['pix_fmt']} {expected[0]}x{expected[1]} | 1 image | full decode and "
        f"nonblank check passed | {path.stat().st_size:,} bytes"
    )


def state_text(row):
    return " | ".join([
        f"S{row['stage']}/{row['stage_count']}", row["phase"],
        *(f"{row[field]:.3f}" for field in STATE_FIELDS),
        str(row["launch_rock_hits"]), str(row["respawns"]), str(row["last_respawn_stage"]),
    ])


def read_telemetry(work, physics_hz):
    rows = [json.loads(line) for line in (work / "telemetry.jsonl").read_text().splitlines()]
    setups = {r["beat"]: r for r in rows if r["kind"] == "setup"}
    frames = {beat: [] for beat in BEATS}
    ticks = {beat: [] for beat in BEATS}
    for row in rows:
        if row["kind"] == "frame":
            frames[row["beat"]].append(row)
        elif row["kind"] == "physics":
            ticks[row["beat"]].append(row)

    count = 0
    offsets = {}
    require(physics_hz % FPS == 0, "Physics rate must be a multiple of capture FPS")
    ticks_per_frame = physics_hz // FPS
    for beat, samples in frames.items():
        expected = setups[beat]["frames"]
        require(
            [r["frame"] for r in samples] == list(range(expected)),
            f"Missing or misordered frames in beat {beat}",
        )
        first = samples[0]["tick"]
        last = samples[-1]["tick"]
        require(
            [r["tick"] for r in samples] == list(range(first, last + 1, ticks_per_frame)),
            f"Uneven physics cadence in beat {beat}",
        )
        ticks[beat] = [r for r in ticks[beat] if first <= r["tick"] < last] + [samples[-1]]
        require(
            [r["tick"] for r in ticks[beat]] == list(range(first, last + 1)),
            f"Missing physics samples in beat {beat}",
        )
        require(
            all(r["stage_count"] == 10 and not r["paused"] for r in samples + ticks[beat]),
            f"Expected an unpaused ten-stage campaign in beat {beat}",
        )
        offsets[beat] = count
        count += len(samples)
    return setups, frames, ticks, offsets, count


def verify_gameplay(setups, ticks, physics_hz):
    expected_phases = {
        "A": [(1, "riding")],
        "B": [(1, "riding")],
        "C": [(4, "riding"), (4, "airtime"), (4, "riding")],
        "D": [(1, "riding"), (1, "airtime"), (1, "riding")],
        "E": [(3, "riding"), (3, "freefall"), (2, "riding")],
        "F": [(2, "riding"), (3, "riding")],
        "G": [(10, "riding"), (10, "finish")],
    }
    runs = {}
    for beat, samples in ticks.items():
        runs[beat] = [
            (key, list(group)) for key, group in groupby(samples, key=lambda r: (r["stage"], r["phase"]))
        ]
        require(
            [key for key, _ in runs[beat]] == expected_phases[beat],
            f"Unexpected stage or phase sequence in beat {beat}: {[key for key, _ in runs[beat]]}",
        )

    road_margins = {
        beat: min(r["half_width_m"] - abs(r["lateral_m"]) for r in samples)
        for beat, samples in ticks.items() if beat != "E"
    }
    require(all(margin > 0 for margin in road_margins.values()), "A showcase run left the asphalt")
    for beat in "AB":
        samples = ticks[beat]
        require(
            min(r["steer"] for r in samples) < -0.4 and max(r["steer"] for r in samples) > 0.4,
            f"Beat {beat} did not use both directions of carve",
        )
    right_turn = max(ticks["A"], key=lambda r: r["road_turn_deg"])
    left_turn = min(ticks["B"], key=lambda r: r["road_turn_deg"])
    require(
        right_turn["road_turn_deg"] > 1.6 and left_turn["road_turn_deg"] < -1.6,
        "The summit and ridge takes did not include opposing road curves",
    )
    ridge = setups["B"]["info"]
    require(
        ridge["ridge_start_m"] <= ticks["B"][0]["distance_m"]
        and ticks["B"][-1]["distance_m"] <= ridge["ridge_end_m"]
        and min(r["speed_kmh"] for r in ticks["B"]) >= 170,
        "Beat B did not stay at speed within the measured ridge interval",
    )

    dodge_rock, vault_rock = setups["C"]["info"]["rocks"][:2]
    approach, vault, recovery = (group for _, group in runs["C"])
    dodge = min(approach, key=lambda r: abs(r["distance_m"] - dodge_rock["distance_m"]))
    dodge_margin = abs(dodge["lateral_m"] - dodge_rock["lateral_m"]) - dodge_rock["half_width_m"] - 0.17
    rock_takeoff, rock_land = vault[0], recovery[0]
    rock_peak = max(vault, key=lambda r: r["pavement_clearance_m"])
    rock_rise = max(r["altitude_m"] for r in vault) - approach[-1]["altitude_m"]
    require(
        dodge_margin > 0.3 and abs(dodge["distance_m"] - dodge_rock["distance_m"]) < 0.5
        and all(r["launch_rock_hits"] == 0 for r in approach),
        "Beat C did not pass the first rock on the road without a hit",
    )
    require(
        abs(rock_takeoff["distance_m"] - vault_rock["distance_m"]) < vault_rock["half_length_m"] + 0.9
        and all(r["rock_airborne"] for r in vault)
        and all(r["launch_rock_hits"] == 1 for r in vault + recovery)
        and rock_takeoff["velocity"][1] > 0
        and rock_peak["pavement_clearance_m"] > 1.0
        and rock_land["airtime_s"] > 0.25,
        "Beat C did not complete one launch-rock vault and landing",
    )

    crest = runs["D"][1][1]
    crest_takeoff, crest_land = crest[0], runs["D"][2][1][0]
    crest_peak = max(crest, key=lambda r: r["pavement_clearance_m"])
    require(
        all(r["launch_rock_hits"] == 0 for r in ticks["D"])
        and abs(crest_takeoff["distance_m"] - setups["D"]["info"]["crest_distances_m"][0]) < 24
        and crest_takeoff["speed_kmh"] > 160
        and crest_land["airtime_s"] > 0.5,
        "Beat D did not complete a high-speed blind-crest takeoff and landing",
    )

    before_fall, fall, after_fall = (group for _, group in runs["E"])
    launch, last_airborne, respawn = fall[0], fall[-1], after_fall[0]
    step = 1 / physics_hz
    fall_duration = (respawn["tick"] - launch["tick"] + 1) / physics_hz
    fall_drop = before_fall[-1]["altitude_m"] - last_airborne["altitude_m"]
    require(
        math.isclose(fall_duration, 3.2)
        and math.isclose(launch["fall_time_s"], step)
        and math.isclose(last_airborne["fall_time_s"] + step, fall_duration)
        and fall_drop > 0
        and launch["fall_side"] == -1
        and all(r["launch_rock_hits"] == 0 for r in ticks["E"])
        and respawn["last_respawn_stage"] == 2
        and respawn["respawns"] == 1
        and respawn["distance_m"] == 0,
        "Beat E did not complete the full Stage 3 cliff fall and Stage 2 start-line respawn",
    )
    velocity_error = max(
        math.dist((a["velocity"][0], a["velocity"][1] - 9.81 * step, a["velocity"][2]), b["velocity"])
        for a, b in zip(fall, fall[1:])
    )
    position_error = max(
        math.dist((
            a["position"][0] + a["velocity"][0] * step,
            a["position"][1] + a["velocity"][1] * step - 0.5 * 9.81 * step**2,
            a["position"][2] + a["velocity"][2] * step,
        ), b["position"])
        for a, b in zip(fall, fall[1:])
    )
    terrain_clearance = min(r["terrain_clearance_m"] for r in fall)
    require(
        terrain_clearance > 0 and velocity_error < 0.001 and position_error < 0.001,
        "Beat E freefall departed from the unobstructed trajectory",
    )

    gate, advance = runs["F"][0][1][-1], runs["F"][1][1][0]
    gate_station = setups["F"]["info"]["gate_distance_m"]
    seam_step = advance["course_distance_m"] - gate["course_distance_m"]
    seam_motion = math.dist(gate["position"], advance["position"])
    require(
        gate["course_distance_m"] < gate_station <= advance["course_distance_m"]
        and 0 <= advance["distance_m"] < 0.6
        and 0 < seam_step < 0.6 and seam_motion < 0.6
        and abs(advance["speed_kmh"] - gate["speed_kmh"]) < 0.5
        and min(gate["tuck"], advance["tuck"]) > 0.95
        and abs(advance["lateral_m"] - gate["lateral_m"]) < 0.10
        and {2, 3}.issubset(gate["loaded_stages"])
        and {2, 3}.issubset(advance["loaded_stages"])
        and all(r["speed_kmh"] > 170 for r in ticks["F"])
        and all(r["respawns"] == 0 for r in ticks["F"]),
        "Beat F did not roll across the mounted checkpoint seam at speed",
    )

    coast_gate = runs["G"][1][1][0]
    coast_stop = next((r for r in runs["G"][1][1] if r["speed_kmh"] <= 0.1), None)
    require(
        0 <= coast_gate["course_distance_m"] - setups["G"]["info"]["gate_distance_m"] < 0.6
        and coast_gate["speed_kmh"] > 170 and coast_stop is not None
        and coast_stop["course_distance_m"] > coast_gate["course_distance_m"]
        and ticks["G"][-1]["speed_kmh"] <= 0.1
        and all(r["respawns"] == 0 for r in ticks["G"]),
        "Beat G did not cross the coastal finish and come to rest in Stage 10",
    )

    events = [
        ("A strongest right turn", right_turn), ("B strongest left turn", left_turn),
        ("C first rock passed", dodge), ("C second rock hit", rock_takeoff),
        ("C maximum pavement gap", rock_peak), ("C landing", rock_land),
        ("D crest takeoff", crest_takeoff), ("D maximum pavement gap", crest_peak),
        ("D landing", crest_land), ("E cliff departure", launch),
        ("E last airborne tick", last_airborne), ("E respawn at Stage 2 start", respawn),
        ("F last Stage 2 sample", gate), ("F checkpoint crossed into Stage 3", advance),
        ("G coastal finish crossed", coast_gate), ("G parked at coast", coast_stop),
    ]
    findings = [
        f"The road swept {right_turn['road_turn_deg']:.3f}° right and "
        f"{abs(left_turn['road_turn_deg']):.3f}° left over 16 m at the sharpest points of the two takes.",
        f"B covered {ticks['B'][0]['distance_m']:.3f}–{ticks['B'][-1]['distance_m']:.3f} m "
        f"inside the {ridge['ridge_start_m']:.3f}–{ridge['ridge_end_m']:.3f} m ridge interval. "
        f"Minimum lateral distance to the asphalt edge was {road_margins['B']:.3f} m across "
        f"{len(ticks['B'])} physics samples.",
        f"C dodged a {dodge_rock['height_m']:.3f} m rock at {dodge_rock['distance_m']:.3f} m "
        f"with {dodge_margin:.3f} m of lateral clearance beyond its contact radius at the closest sampled station.",
        f"C hit the {vault_rock['height_m']:.3f} m rock at station {vault_rock['distance_m']:.3f} m. "
        f"Upward speed on the first airborne tick was {rock_takeoff['velocity'][1]:.3f} m/s. "
        f"The rider rose {rock_rise:.3f} m from the last grounded altitude, reached "
        f"{rock_peak['pavement_clearance_m']:.3f} m of vertical pavement clearance, and landed "
        f"after {rock_land['airtime_s']:.3f} s of airtime.",
        f"D took off at {crest_takeoff['speed_kmh']:.3f} km/h and reached "
        f"{crest_peak['pavement_clearance_m']:.3f} m above the pavement before landing "
        f"after {crest_land['airtime_s']:.3f} s of airtime.",
        f"E freefall lasted {fall_duration:.3f} s ({round(fall_duration * physics_hz)} ticks, "
        f"including the tick that triggers the respawn). Altitude dropped {fall_drop:.3f} m "
        f"from edge departure to the last airborne sample at {last_airborne['fall_time_s']:.3f} s.",
        f"E minimum sampled terrain clearance was {terrain_clearance:.3f} m. The largest one-tick "
        f"deviation from ballistic motion was {position_error:.6f} m in position and "
        f"{velocity_error:.6f} m/s in velocity.",
        f"E respawned once from S3/10 at {launch['distance_m']:.3f} m to S2/10 at "
        f"{respawn['distance_m']:.3f} m and {respawn['speed_kmh']:.3f} km/h.",
        f"F moved {seam_motion:.3f} m in one tick across the checkpoint, "
        f"from {gate['speed_kmh']:.3f} to {advance['speed_kmh']:.3f} km/h. "
        "Stages 2 and 3 were both mounted and the rider stayed tucked.",
        f"G crossed the final gate at {coast_gate['speed_kmh']:.3f} km/h and "
        f"parked after {(coast_stop['tick'] - coast_gate['tick']) / physics_hz:.3f} s.",
    ]
    return events, findings


def main(work, output):
    stdout = (work / "godot.stdout").read_text().strip()
    stderr = (work / "godot.stderr").read_text().strip()
    status = int((work / "godot.status").read_text())
    require(
        status == 0 and not stderr and not re.search(r"(?im)\b(?:ERROR|WARNING)\b|ObjectDB.*leak", stdout),
        "Godot reported an error or warning",
    )
    renderer = re.search(r"(?m)^Capture display=(?!headless)\S+ GPU=(.+) API=.+ physics=(\d+) Hz$", stdout)
    require(
        renderer is not None and not re.search(r"software|llvmpipe|swiftshader", renderer[1], re.I),
        "Missing hardware GPU renderer verification",
    )
    physics_hz = int(renderer[2])
    game_manifest = (work / "game.before").read_bytes()
    require(game_manifest == (work / "game.after").read_bytes(), "Files under game/ changed")
    setups, frames, ticks, offsets, count = read_telemetry(work, physics_hz)
    require(f"CAPTURE_OK frames={count}" in stdout, "Godot did not finish recording")
    raw = work / "frames.rgb"
    require(raw.stat().st_size == count * FRAME_BYTES, "Invalid number of raw viewport pixels")
    events, findings = verify_gameplay(setups, ticks, physics_hz)

    crest_frame = max(
        (r for r in frames["D"] if r["phase"] == "airtime"),
        key=lambda r: r["pavement_clearance_m"],
    )["frame"]
    rock_frame = next(r["frame"] for r in frames["C"] if r["rock_airborne"])
    fall_frame = next(r["frame"] for r in frames["E"] if r["phase"] == "freefall")
    respawn_frame = next(r["frame"] for r in frames["E"] if r["stage"] == 2)
    right_frame = max(frames["A"], key=lambda r: r["road_turn_deg"])["frame"]
    left_frame = min(frames["B"], key=lambda r: r["road_turn_deg"])["frame"]
    seam_frame = next(r["frame"] for r in frames["F"] if r["stage"] == 3)
    coast_gate_frame = next(r["frame"] for r in frames["G"] if r["phase"] == "finish")
    coast_stop_frame = next(r["frame"] for r in frames["G"] if r["speed_kmh"] <= 0.1)
    keyframes = [
        ("01_summit_cliff_shadows.png", "A", 60),
        ("02_cliff_edge_carve.png", "A", 108),
        ("03_dual_valley_ridge_a.png", "B", 39),
        ("04_dual_valley_ridge_b.png", "B", 151),
        ("05_blind_crest_airtime.png", "D", crest_frame),
        ("06_cliff_launch.png", "E", fall_frame),
        ("07_deep_freefall.png", "E", fall_frame + 64),
        ("08_coastal_finish_gate.png", "G", coast_gate_frame - 6),
        ("09_rock_vault_airtime.png", "C", rock_frame + 1),
        ("10_right_turn.png", "A", right_frame),
        ("11_left_turn.png", "B", left_frame),
        ("12_checkpoint_approach.png", "F", seam_frame - 6),
        ("13_checkpoint_exit.png", "F", seam_frame + 3),
        ("14_coastal_finish_stop.png", "G", coast_stop_frame + 4),
    ]
    strips = [
        ("strip_speed_ridge.png", "B", [16, 43, 70, 97, 124, 151]),
        ("strip_freefall_drop.png", "E", [
            fall_frame, fall_frame + 12, fall_frame + 35,
            fall_frame + 65, respawn_frame - 1, respawn_frame + 6,
        ]),
    ]

    video = work / "drop_line_gameplay.mp4"
    run_ffmpeg(
        *RAW_INPUT, "-i", str(raw), "-an",
        "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
        "-c:v", "libx264", "-preset", "fast", "-crf", "16", "-pix_fmt", "yuv420p",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-color_range", "tv", "-movflags", "+faststart", str(video),
    )
    checks = list(verify_video(video, count, offsets["G"] + coast_stop_frame))
    with raw.open("rb") as source:
        for name, beat, frame in keyframes:
            path = work / name
            extract_png(source, [offsets[beat] + frame], path)
            checks.append(verify_png(path, (WIDTH, HEIGHT), (1, 1)))
        for name, beat, indices in strips:
            path = work / name
            extract_png(source, [offsets[beat] + i for i in indices], path, (3, 2))
            checks.append(verify_png(path, (1920, 720), (3, 2)))

    def time_in_video(row):
        beat = row["beat"]
        return offsets[beat] / FPS + (row["tick"] - frames[beat][0]["tick"]) / physics_hz

    report = [
        "Drop Line continuous descent gameplay capture",
        "",
        checks[0],
        f"Godot exit code {status}. There were zero script, shader or ObjectDB leak warnings.",
        f"All {len(game_manifest.splitlines())} files under the original game/ matched their pre-capture SHA-256 hashes.",
        f"SHA-256 of the sorted game/ manifest before and after capture | {hashlib.sha256(game_manifest).hexdigest()}",
        "",
        "Capture and pacing",
        f"The stock main scene ran on {renderer[1]}. Stage selection ran during a scene update using load_stage "
        "and get_stage_info. The rider used set_input_override throughout.",
        f"Each image was read from the {WIDTH}x{HEIGHT} viewport after an explicit Godot render. "
        f"At {physics_hz} Hz physics and {FPS} fps there were {physics_hz // FPS} physics ticks per picture. "
        "Playback preserves elapsed simulation time at 1x.",
        "The six cuts occur at beat boundaries. The cliff respawn, checkpoint and coastal finish occur inside their takes. "
        "The rock take uses the stock Chase camera. The other takes use Thrill Cam.",
        "",
        "Beat telemetry",
        "Times are MP4 seconds. Clip ranges end at the next frame boundary. FOV is the horizontal lens setting. "
        "Positive lateral offset is right. Airtime retains the last jump duration after landing. "
        "Fall time is -1 outside freefall.",
        f"sample | MP4 time_s | {STATE_HEADER}",
    ]
    for beat, samples in frames.items():
        setup = setups[beat]
        info = setup["info"]
        duration = len(samples) / FPS
        start = offsets[beat] / FPS
        report.extend([
            "",
            f"{beat}  {BEATS[beat]}  {start:.3f}–{start + duration:.3f} s ({len(samples)} frames)",
            f"Staged on S{info['stage']}/{info['stage_count']} {info['name']} at {setup['start_m']:.3f} m "
            f"and {setup['start_speed_kmh']:.1f} km/h.",
        ])
        for label, row in (("first", samples[0]), ("fastest", max(samples, key=lambda r: r["speed_kmh"])), ("last", samples[-1])):
            report.append(f"{label} | {time_in_video(row):.3f} | {state_text(row)}")
        ranges = ("distance_m", "speed_kmh", "altitude_m", "fov_deg", "airtime_s")
        report.append("ranges | " + " | ".join(
            f"{key} {min(r[key] for r in ticks[beat]):.3f} to {max(r[key] for r in ticks[beat]):.3f}"
            for key in ranges
        ))

    report.extend([
        "",
        f"Transitions and measured trajectory at {physics_hz} Hz. FOV at subframe events is from the last rendered update.",
        f"event | MP4 time_s | {STATE_HEADER}",
        *(f"{label} | {time_in_video(row):.6f} | {state_text(row)}" for label, row in events),
        "",
        *findings,
        "",
        f"Keyframes | MP4 time_s | {STATE_HEADER}",
        *(f"{name} | {time_in_video(frames[beat][frame]):.3f} | {state_text(frames[beat][frame])}"
          for name, beat, frame in keyframes),
        "",
    ])
    for name, beat, indices in strips:
        times = ", ".join(f"{time_in_video(frames[beat][i]):.3f}" for i in indices)
        report.append(f"{name} | MP4 seconds in row order | {times}")
    report.extend([
        "The ridge strip samples the same take at 0.900 s intervals. "
        "The cliff strip shows departure, the open-bay fall, and the S2/10 HUD after respawn.",
        "",
        "Media verification with ffprobe and FFmpeg",
        *checks,
        "",
        "Godot stdout",
        stdout,
        "",
        "Godot stderr",
        stderr or "(empty)",
        "",
        "Capture, source-hash, assembly and media commands executed from drop-line/",
        (work / "commands").read_text().strip(),
        "PNG commands reading pipe:0 received the viewport RGB frames listed above in row order.",
        *MEDIA_COMMANDS,
        "",
    ])
    (work / "report.txt").write_text("\n".join(report), encoding="utf-8")
    artifacts = [video.name, *(row[0] for row in keyframes + strips), "report.txt"]
    for name in artifacts:
        (work / name).replace(output / name)
    print(f"Verified and saved {len(artifacts)} artifacts to {output}")


if __name__ == "__main__":
    main(*(Path(arg) for arg in sys.argv[1:]))
