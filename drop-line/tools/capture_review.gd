extends SceneTree

const Main := preload("res://scripts/main.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const FRAME_SIZE := Vector2i(1280, 720)
const FPS := 30
const PREROLL_FRAMES := 18
const BEATS := [
	{"id": "A", "stage": 1, "speed": 179.0, "frames": 144, "camera": 0},
	{"id": "B", "stage": 1, "speed": 183.6, "frames": 159, "camera": 0},
	{"id": "C", "stage": 4, "speed": 175.0, "frames": 150, "camera": 1},
	{"id": "D", "stage": 1, "speed": 183.6, "frames": 141, "camera": 0},
	{"id": "E", "stage": 3, "speed": 175.0, "frames": 168, "camera": 0},
	{"id": "F", "stage": 2, "speed": 183.6, "frames": 81, "camera": 0},
	{"id": "G", "stage": 10, "speed": 183.6, "frames": 84, "camera": 0},
]

var _game: Main
var _beat: Dictionary = {}
var _physics_zero: int
var _physics_rate: int
var _telemetry: FileAccess
var _dodge_rock: Dictionary
var _vault_rock: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		push_error("Use a GPU display and pass one existing capture directory after --")
		quit(2)
		return
	var output := args[0]
	_telemetry = FileAccess.open(output.path_join("telemetry.jsonl"), FileAccess.WRITE)
	var video := FileAccess.open(output.path_join("frames.rgb"), FileAccess.WRITE)
	if _telemetry == null or video == null:
		push_error("Unable to open capture files in %s" % output)
		quit(2)
		return

	_game = MAIN_SCENE.instantiate()
	root.add_child(_game)
	current_scene = _game
	_physics_rate = Engine.physics_ticks_per_second
	physics_frame.connect(_drive)
	print("Capture display=%s GPU=%s API=%s physics=%d Hz" % [
		DisplayServer.get_name(), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version(), _physics_rate,
	])
	var recorded := 0
	for beat: Dictionary in BEATS:
		await process_frame
		_beat = beat
		if int(_game.get_stage_info()["stage"]) != beat.stage:
			_game.load_stage(beat.stage)
		var info := _game.get_stage_info()
		var distance := _start_distance(info)
		if int(_game.get_run_state()["camera_mode"]) != beat.camera:
			_game.set_camera_mode(beat.camera)
		_game.load_stage(beat.stage, distance, beat.speed)
		_physics_zero = Engine.get_physics_frames() + roundi(PREROLL_FRAMES * _physics_rate / float(FPS))
		info["crest_distances_m"] = Array(info["crest_distances_m"])
		_telemetry.store_line(JSON.stringify({
			"kind": "setup", "beat": beat.id, "info": info, "start_m": distance,
			"start_speed_kmh": beat.speed, "camera_mode": beat.camera, "frames": beat.frames,
		}))
		print("Beat %s staging S%d %s at %.3f m and %.1f km/h" % [beat.id, beat.stage, info.name, distance, beat.speed])
		var started := Time.get_ticks_usec()
		for _preroll in PREROLL_FRAMES:
			await process_frame
			RenderingServer.force_draw(false, 1.0 / FPS)
		for frame in range(beat.frames):
			await process_frame
			RenderingServer.force_draw(false, 1.0 / FPS)
			var image := root.get_texture().get_image()
			if image == null or image.get_size() != FRAME_SIZE:
				var size := "no image" if image == null else str(image.get_size())
				push_error("Expected a 1280x720 viewport readback, got %s" % size)
				await _release_capture_scene()
				quit(3)
				return
			image.convert(Image.FORMAT_RGB8)
			video.store_buffer(image.get_data())
			_write_sample("frame", _game.get_run_state(), frame)
			recorded += 1
		_beat = {}
		print("Beat %s recorded %d frames in %.2f wall seconds including preroll" % [
			beat.id, beat.frames, (Time.get_ticks_usec() - started) / 1000000.0,
		])
	video.close()
	_telemetry.close()
	if not await _release_capture_scene():
		quit(4)
		return
	print("CAPTURE_OK frames=%d" % recorded)
	quit()


func _start_distance(info: Dictionary) -> float:
	var rocks: Array = info["rocks"]
	match String(_beat.id):
		"A":
			return 15.0
		"B":
			return float(rocks[0]["distance_m"]) + 3.0
		"C":
			_dodge_rock = rocks[0]
			_vault_rock = rocks[1]
			return float(_dodge_rock.distance_m) - 79.0
		"D":
			return float(info["crest_distances_m"][0]) - 100.0
		"E":
			return float(rocks[3]["distance_m"]) + 3.0
		"F":
			return float(info["gate_distance_m"]) - float(info["stage_start_m"]) - 121.0
		"G":
			return float(info["gate_distance_m"]) - float(info["stage_start_m"]) - 78.0
	assert(false, "Missing beat start station")
	return NAN


func _release_capture_scene() -> bool:
	physics_frame.disconnect(_drive)
	var streams: Array[WeakRef] = []
	for player: AudioStreamPlayer in _game.get_node(^"RideAudio").get_children():
		streams.append(weakref(player.stream))
	_game.queue_free()
	await process_frame
	var deadline := Time.get_ticks_msec() + 1000
	while streams.any(func(stream: WeakRef) -> bool: return stream.get_ref() != null):
		if Time.get_ticks_msec() >= deadline:
			push_error("Timed out releasing capture audio streams")
			return false
		await process_frame
	return true


func _drive() -> void:
	if _beat.is_empty():
		return
	var state := _game.get_run_state()
	_write_sample("physics", state.duplicate())
	var phase := String(state["phase"])
	var t := (Engine.get_physics_frames() - _physics_zero) / float(_physics_rate)
	var lateral := float(state["lateral_m"])
	var lateral_speed := (state["velocity"] as Vector3).dot(_game.rider.road_frame.basis.x)
	var target := 0.0
	var target_speed := 0.0
	var tuck := 1.0
	match String(_beat.id):
		"A":
			var wave := TAU * (t + 0.28) / 2.35
			target = -0.24 + 1.48 * sin(wave)
			target_speed = 1.48 * TAU / 2.35 * cos(wave)
		"B":
			var wave := TAU * (t + 0.40) / 2.42
			var amplitude := 0.64 * float(state["half_width_m"])
			target = amplitude * sin(wave)
			target_speed = amplitude * TAU / 2.42 * cos(wave)
		"C":
			var station := float(state["distance_m"])
			var dodge_station := float(_dodge_rock.distance_m)
			var vault_station := float(_vault_rock.distance_m)
			if int(state["launch_rock_hits"]) == 0:
				var dodge := -signf(float(_dodge_rock.lateral_m)) * 0.93
				var into_vault := smoothstep(dodge_station + 2.0, vault_station - 28.0, station)
				target = lerpf(dodge, float(_vault_rock.lateral_m) * 0.89, into_vault)
			else:
				target = float(_vault_rock.lateral_m) * (1.0 - smoothstep(vault_station, vault_station + 20.0, station))
		"E":
			if phase == "freefall":
				_game.set_input_override()
				return
			if int(state["stage"]) == 3 and t >= 0.52:
				_game.set_input_override(-1.0, 1.0)
				return
			if int(state["stage"]) == 2:
				tuck = 0.0
		"F":
			var wave := t * 2.4
			target = 0.42 + 0.24 * sin(wave)
			target_speed = 0.24 * 2.4 * cos(wave)
	var steer := (target - lateral) * 2.2 + target_speed / 5.0 - (lateral_speed - target_speed) * 0.18
	_game.set_input_override(steer, tuck)


func _write_sample(kind: String, state: Dictionary, frame: int = -1) -> void:
	var velocity: Vector3 = state["velocity"]
	var position: Vector3 = state["position"]
	if state["phase"] == "airtime":
		var pavement := _game.rider.road_frame * Vector3(float(state["lateral_m"]), 0.0, 0.0)
		state["pavement_clearance_m"] = position.y - pavement.y
	if state["phase"] == "freefall":
		state["terrain_clearance_m"] = position.y - _game.rider.landscape.height_at(position.x, position.z)
	var basis := root.get_camera_3d().global_basis
	var forward := -basis.z
	var level_right := forward.cross(Vector3.UP).normalized()
	var station: float = state["course_distance_m"]
	var before := _game.course.frame_at(station - 8.0).basis.z
	var after := _game.course.frame_at(station + 8.0).basis.z
	state["road_turn_deg"] = rad_to_deg(atan2(-after.x, after.z) - atan2(-before.x, before.z))
	state["velocity"] = [velocity.x, velocity.y, velocity.z]
	state["position"] = [position.x, position.y, position.z]
	state["roll_deg"] = rad_to_deg(level_right.signed_angle_to(basis.x, forward))
	state["pitch_deg"] = rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
	state["kind"] = kind
	state["beat"] = _beat.id
	state["frame"] = frame
	state["tick"] = Engine.get_physics_frames() - (1 if kind == "physics" else 0)
	_telemetry.store_line(JSON.stringify(state, "", true, true))
