extends SceneTree

const SCENE := preload("res://scenes/main.tscn")
const Course := preload("res://scripts/world/course.gd")
const ROCK_LIMITS := [
	Vector2i(2, 2),
	Vector2i(5, 9),
	Vector2i(5, 9),
	Vector2i(5, 9),
	Vector2i(11, 16),
	Vector2i(11, 16),
	Vector2i(11, 16),
	Vector2i(18, 25),
	Vector2i(18, 25),
	Vector2i(18, 25),
]
const REQUIRED_STATE := ["stage", "stage_count", "stage_elapsed_s", "launch_rock_hits", "last_respawn_stage", "phase", "speed_kmh", "altitude_m", "lateral_m", "fov_deg", "airborne_s"]

var _game: Node3D
var _failures := PackedStringArray()
var _step_s := 1.0 / 120.0
var _follow_integral := 0.0
var _follow_station := -INF
var _follow_stage := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_step_s = 1.0 / Engine.physics_ticks_per_second
	_check(Engine.physics_ticks_per_second == 120, "Campaign runner requires 120 Hz physics")
	_check_course_data()
	if OS.get_cmdline_user_args().has("--metadata"):
		for failure in _failures:
			printerr("CAMPAIGN_FAIL ", failure)
		quit(0 if _failures.is_empty() else 1)
		return
	_game = SCENE.instantiate()
	root.add_child(_game)
	current_scene = _game
	await physics_frame
	var rocks_only := OS.get_cmdline_user_args().has("--rocks-only")
	var graze_only := OS.get_cmdline_user_args().has("--graze-only")
	if not rocks_only and not graze_only:
		await _check_controls()
	var controls_only := OS.get_cmdline_user_args().has("--controls-only")
	if graze_only:
		await _check_rock_graze()
	elif not controls_only:
		await _check_rock_contact()
		await _check_rock_dodge()
		await _check_rock_graze()
		if not rocks_only:
			await _check_fall(3, 2)
			await _check_fall(1, 1)
			await _check_gates()
		await _check_riding_times()
	var streams: Array[WeakRef] = []
	for player: AudioStreamPlayer in _game.get_node(^"RideAudio").get_children():
		streams.append(weakref(player.stream))
	_game.queue_free()
	await process_frame
	var deadline := Time.get_ticks_msec() + 1000
	while streams.any(func(stream: WeakRef) -> bool: return stream.get_ref() != null):
		if Time.get_ticks_msec() >= deadline:
			_check(false, "Audio streams released during scene shutdown")
			break
		await process_frame
	if _failures.is_empty():
		print("CAMPAIGN_OK")
		quit(0)
	else:
		for failure in _failures:
			printerr("CAMPAIGN_FAIL ", failure)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _check_course_data() -> void:
	var previous_width := INF
	var previous_count := 0
	for stage_num in range(1, 11):
		var course := Course.new()
		course.build(stage_num)
		var info: Dictionary = course.get_stage_info()
		var rocks: Array = info["rocks"]
		var length_m: float = info["course_length_m"]
		var start := course.frame_at(0.0)
		var end := course.frame_at(length_m)
		var drop_m := start.origin.y - end.origin.y
		var ridge_m := (float(info["ridge_start_m"]) + float(info["ridge_end_m"])) * 0.5
		var width_m := course.half_width_at(ridge_m) * 2.0
		var expected_s: float = info["estimated_completion_s"]
		_check(info["stage"] == stage_num and info["stage_count"] == 10, "Stage %d identity" % stage_num)
		_check(length_m >= 1200.0 and length_m <= 1450.0, "Stage %d length %.2fm" % [stage_num, length_m])
		_check(drop_m >= 320.0 and drop_m <= 450.0, "Stage %d drop %.2fm" % [stage_num, drop_m])
		_check(expected_s >= 25.0 and expected_s <= 35.0, "Stage %d estimated time %.2fs" % [stage_num, expected_s])
		_check(width_m < previous_width, "Stage %d ridge width %.3fm must narrow" % [stage_num, width_m])
		var limits: Vector2i = ROCK_LIMITS[stage_num - 1]
		_check(rocks.size() >= limits.x and rocks.size() <= limits.y and rocks.size() > previous_count, "Stage %d rock count %d" % [stage_num, rocks.size()])
		_check(not (info["crest_distances_m"] as PackedFloat32Array).is_empty(), "Stage %d crest stations" % stage_num)
		var previous_distance := -INF
		for rock: Dictionary in rocks:
			var distance_m: float = rock["distance_m"]
			var lateral_m: float = rock["lateral_m"]
			var half_width_m: float = rock["half_width_m"]
			var road_width := course.half_width_at(distance_m)
			var escape_width := maxf(road_width + lateral_m - half_width_m, road_width - lateral_m - half_width_m)
			_check(distance_m > previous_distance and distance_m > 0.0 and distance_m < length_m, "Stage %d sorted rock station %.2fm" % [stage_num, distance_m])
			_check(absf(lateral_m) + half_width_m < road_width, "Stage %d rock sits on asphalt %.2fm" % [stage_num, distance_m])
			_check(escape_width >= 1.0, "Stage %d clean passage %.2fm at %.2fm" % [stage_num, escape_width, distance_m])
			previous_distance = distance_m
		for station in range(0, ceili(length_m), 8):
			var frame := course.frame_at(station)
			_check(frame.origin.is_finite() and frame.basis.is_finite(), "Stage %d finite frame %d" % [stage_num, station])
			_check(frame.basis.z.y > 0.02, "Stage %d downhill grade %d" % [stage_num, station])
		previous_width = width_m
		previous_count = rocks.size()
		print("STAGE_DATA %d length=%.2f drop=%.2f ridge_width=%.3f rocks=%d estimated_s=%.2f" % [stage_num, length_m, drop_m, width_m, rocks.size(), expected_s])
		course.free()

func _tick() -> Dictionary:
	await physics_frame
	return _game.get_run_state()

func _follow(target: float = 0.0, target_velocity: float = 0.0) -> void:
	var state: Dictionary = _game.get_run_state()
	var station: float = state["distance_m"]
	if int(state["stage"]) != _follow_stage or absf(station - _follow_station) > 5.0:
		_follow_integral = 0.0
	_follow_stage = int(state["stage"])
	_follow_station = station
	var error := target - float(state["lateral_m"])
	var frame: Transform3D = _game.course.frame_at(station)
	var lateral_velocity := (state["velocity"] as Vector3).dot(frame.basis.x)
	var steer := error * 2.2 + _follow_integral * 0.9
	steer += target_velocity / 5.0 - (lateral_velocity - target_velocity) * 0.18
	if absf(steer) < 1.0:
		_follow_integral = clampf(_follow_integral + error * _step_s, -0.6, 0.6)
	_game.set_input_override(steer, 1.0, 0.0)

func _check_controls() -> void:
	_game.load_stage(4, 90.0, 150.0)
	var state: Dictionary = _game.get_run_state()
	for key in REQUIRED_STATE:
		_check(state.has(key), "Run state field %s" % key)
	_check(state["stage"] == 4 and absf(float(state["distance_m"]) - 90.0) < 0.01, "load_stage places at requested station")
	_game.set_camera_mode(1)
	_check(_game.get_run_state()["camera_mode"] == 1, "set_camera_mode selects Chase")
	_game.set_camera_mode(0)
	_game.set_paused(true)
	var paused_distance: float = _game.get_run_state()["distance_m"]
	var paused_elapsed: float = _game.get_run_state()["stage_elapsed_s"]
	for _frame in 4:
		await process_frame
	_check(is_equal_approx(_game.get_run_state()["distance_m"], paused_distance), "set_paused freezes physics")
	_check(is_equal_approx(_game.get_run_state()["stage_elapsed_s"], paused_elapsed), "set_paused freezes stage timer")
	_game.set_paused(false)
	_game.set_input_override(0.8, 0.0, 0.0)
	await _tick()
	await _tick()
	_check(_game.get_run_state()["steer"] > 0.0, "set_input_override drives physics")
	_game.clear_input_override()
	for _frame in 60:
		await _tick()
	_check(absf(_game.get_run_state()["steer"]) < 0.01, "clear_input_override returns to idle keys")
	_check(float(_game.get_run_state()["stage_elapsed_s"]) > 0.4, "Stage timer advances while riding")
	_game.reset_run()
	state = _game.get_run_state()
	_check(state["stage"] == 4 and is_zero_approx(state["distance_m"]), "reset_run restarts current stage")
	_check(is_zero_approx(state["stage_elapsed_s"]), "reset_run clears stage timer")
	await _press_restart(false)
	state = _game.get_run_state()
	_check(state["stage"] == 4 and float(state["distance_m"]) < 1.0, "R restarts current stage")
	await _press_restart(true)
	state = _game.get_run_state()
	_check(state["stage"] == 1 and float(state["distance_m"]) < 1.0, "Shift+R restarts Stage 1")
	print("CONTROLS_OK")

func _press_restart(from_first_stage: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.keycode = KEY_R
	event.shift_pressed = from_first_stage
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame

func _check_rock_contact() -> void:
	_game.load_stage(1)
	var rocks: Array = _game.get_stage_info()["rocks"]
	var rock: Dictionary = rocks[0]
	_game.load_stage(1, float(rock["distance_m"]) - 60.0, 165.0)
	var launched := false
	var landed := false
	var upward_velocity := -INF
	var peak_clearance := 0.0
	var airborne_s := 0.0
	for _frame in 720:
		_follow(float(rock["lateral_m"]))
		var state := await _tick()
		if state["launch_rock_hits"] > 0:
			if not launched:
				launched = true
				upward_velocity = (state["velocity"] as Vector3).y
				_check(state["phase"] == &"airtime", "Rock contact enters airtime")
				_check(float(state["speed_kmh"]) > 140.0, "Rock contact preserves high forward speed")
			if state["phase"] == &"airtime":
				airborne_s += _step_s
				var road: Transform3D = _game.course.frame_at(state["distance_m"])
				peak_clearance = maxf(peak_clearance, float(state["altitude_m"]) - road.origin.y)
			elif state["phase"] == &"riding":
				landed = true
				break
		if state["phase"] == &"freefall":
			break
	_check(launched and upward_velocity > 0.0, "Road rock gives positive upward velocity %.3fm/s" % upward_velocity)
	_check(landed and peak_clearance > 0.7 and airborne_s > 0.2, "Rock vault lands on road, peak %.3fm duration %.3fs" % [peak_clearance, airborne_s])
	print("ROCK_VAULT upward=%.3f peak_m=%.3f airborne_s=%.3f landed=%s" % [upward_velocity, peak_clearance, airborne_s, landed])

func _check_rock_dodge() -> void:
	_game.load_stage(1)
	var rocks: Array = _game.get_stage_info()["rocks"]
	var rock: Dictionary = rocks[0]
	var target := -1.15 if float(rock["lateral_m"]) >= 0.0 else 1.15
	_game.load_stage(1, float(rock["distance_m"]) - 65.0, 165.0)
	var passed := false
	for _frame in 420:
		_follow(target)
		var state := await _tick()
		if state["phase"] == &"freefall":
			break
		if float(state["distance_m"]) > float(rock["distance_m"]) + 8.0:
			passed = true
			_check(state["launch_rock_hits"] == 0, "Dodge line misses rock")
			break
	_check(passed, "Dodge line stays on ridge and passes rock")
	print("ROCK_DODGE passed=%s" % passed)

func _check_rock_graze() -> void:
	_game.load_stage(4)
	var rocks: Array = _game.get_stage_info()["rocks"]
	var rock: Dictionary = rocks[1]
	var side := signf(float(rock["lateral_m"]))
	var collision_width := float(rock["half_width_m"]) + 0.17
	var target := float(rock["lateral_m"]) + side * collision_width * 0.68
	_game.load_stage(4, float(rock["distance_m"]) - 75.0, 170.0)
	var launched := false
	var fell := false
	var impact_ratio := 0.0
	var hit_count := 0
	var launch_station := 0.0
	var departure_station := 0.0
	var approach_steer := 0.0
	var release_s := 0.0
	var closest_distance := INF
	var closest := {}
	for _frame in 720:
		if launched:
			_game.set_input_override(side * 0.45 if release_s < 0.25 else 0.0)
			release_s += _step_s
		elif float(rock["distance_m"]) - float(_game.get_run_state()["distance_m"]) < 3.0:
			_game.set_input_override(side * 0.45, 1.0, 0.0)
		else:
			_follow(target)
		var state := await _tick()
		var separation := absf(float(state["distance_m"]) - float(rock["distance_m"]))
		if separation < closest_distance:
			closest_distance = separation
			closest = state.duplicate()
		hit_count = int(state["launch_rock_hits"])
		if not launched and hit_count > 0:
			launched = state["phase"] == &"airtime"
			impact_ratio = (float(state["lateral_m"]) - float(rock["lateral_m"])) / collision_width
			launch_station = float(state["distance_m"])
			approach_steer = float(state["steer"])
		if state["phase"] == &"freefall":
			fell = true
			departure_station = float(state["distance_m"])
			break
		if launched and state["phase"] == &"riding":
			break
	_check(launched and absf(impact_ratio) >= 0.45 and absf(impact_ratio) <= 1.0, "Outside rock graze enters airtime, impact ratio %.3f" % impact_ratio)
	_check(fell and hit_count == 1, "Outside rock graze causes one-hit cliff departure after release")
	if not launched:
		print("GRAZE_APPROACH phase=%s distance=%.3f lateral=%.3f target=%.3f velocity=%s" % [closest["phase"], closest["distance_m"], closest["lateral_m"], target, closest["velocity"]])
	print("ROCK_GRAZE stage=4 rock=1 impact_ratio=%.3f steer=%.3f hits=%d launched=%s fell=%s launch_m=%.3f departure_m=%.3f" % [impact_ratio, approach_steer, hit_count, launched, fell, launch_station, departure_station])

func _check_fall(from_stage: int, to_stage: int) -> void:
	_game.load_stage(from_stage)
	var info: Dictionary = _game.get_stage_info()
	var start := lerpf(float(info["ridge_start_m"]), float(info["ridge_end_m"]), 0.58)
	_game.load_stage(from_stage, start, 170.0)
	var entered := false
	for _frame in 720:
		_game.set_input_override(-1.0, 0.0, 0.0)
		var state := await _tick()
		if state["phase"] == &"freefall":
			entered = true
			break
	_check(entered, "Stage %d steering off cliff enters freefall" % from_stage)
	if not entered:
		return
	_game.set_input_override()
	var elapsed := float(_game.get_run_state()["fall_time_s"])
	var returned := false
	var last_fall_time := elapsed
	for _frame in 480:
		var state := await _tick()
		elapsed += _step_s
		if state["phase"] != &"freefall":
			returned = true
			_check(state["stage"] == to_stage and state["last_respawn_stage"] == to_stage, "Fall Stage %d respawns at Stage %d" % [from_stage, to_stage])
			_check(float(state["distance_m"]) <= 1.0, "Fall respawns at stage start")
			break
		last_fall_time = float(state["fall_time_s"])
	_check(returned and elapsed >= 3.2 - _step_s and elapsed < 3.2 + _step_s * 3.0, "Full 3.2s fall, measured %.4fs last sample %.4fs" % [elapsed, last_fall_time])
	print("FALL %d->%d duration_s=%.4f last_sample_s=%.4f returned=%s" % [from_stage, to_stage, elapsed, last_fall_time, returned])

func _check_gates() -> void:
	for stage_num in range(1, 11):
		_game.load_stage(stage_num)
		await physics_frame
		await physics_frame
		_check_pavement_clearance()
		var info: Dictionary = _game.get_stage_info()
		_game.load_stage(stage_num, float(info["course_length_m"]) - 8.0, 170.0)
		var advanced := false
		for _frame in 240:
			_follow()
			var state := await _tick()
			if stage_num < 10 and state["stage"] == stage_num + 1:
				advanced = true
				_check(float(state["distance_m"]) < 2.0, "Stage %d gate places next stage at start" % stage_num)
				break
			if stage_num == 10 and state["phase"] == &"finish":
				advanced = true
		if stage_num == 10:
			var state: Dictionary = _game.get_run_state()
			_check(state["stage"] == 10 and state["phase"] == &"finish", "Final stage finish holds")
		_check(advanced, "Stage %d gate reached correct destination" % stage_num)
	print("GATES_OK")

func _check_pavement_clearance() -> void:
	var course: Course = _game.course
	var terrain: Node3D = _game.rider.landscape
	var space := _game.get_world_3d().direct_space_state
	for distance in range(0, ceili(course.length + Course.RUNOUT), 4):
		var frame := course.frame_at(distance)
		var shoulder := course.half_width_at(distance) * 0.88
		for lateral: float in [-shoulder, 0.0, shoulder]:
			var pavement := frame * Vector3(lateral, 0.0, 0.0)
			var ground: float = terrain._ground_surface_at(pavement.x, pavement.z)
			var ray := PhysicsRayQueryParameters3D.create(pavement + Vector3.UP * 2.2, pavement + Vector3.UP * 0.07, terrain.RIM_COLLISION_MASK)
			ray.hit_back_faces = true
			var hit := space.intersect_ray(ray)
			if ground > pavement.y + 0.04 or not hit.is_empty():
				var obstacle: String = str(hit.collider.get_path()) if not hit.is_empty() else "terrain grid"
				_check(false, "Stage %d has %s above the driving surface at %dm, lateral %.3fm" % [course.stage, obstacle, distance, lateral])
				return

func _check_riding_times() -> void:
	for stage_num in range(1, 11):
		_game.load_stage(stage_num, 0.0, 65.0)
		var info: Dictionary = _game.get_stage_info()
		var rocks: Array = info["rocks"]
		var line: Array[Vector2] = [Vector2.ZERO]
		var previous_lane := 0.0
		for index in rocks.size():
			var rock: Dictionary = rocks[index]
			var lateral: float = rock["lateral_m"]
			var clearance := float(rock["half_width_m"]) + 0.57
			var station: float = rock["distance_m"]
			var limit: float = _game.course.half_width_at(station) - 0.22
			var best_lane := 0.0
			var best_cost := INF
			for candidate: float in [previous_lane, 0.0, lateral - clearance, lateral + clearance]:
				if absf(candidate) > limit or absf(candidate - lateral) < clearance - 0.001:
					continue
				var cost := absf(candidate - previous_lane) + absf(candidate) * 0.16
				for following in range(index + 1, mini(index + 3, rocks.size())):
					var next: Dictionary = rocks[following]
					if float(next["distance_m"]) - station < 90.0 and absf(candidate - float(next["lateral_m"])) < float(next["half_width_m"]) + 0.57:
						cost += 0.6
				if cost < best_cost:
					best_cost = cost
					best_lane = candidate
			_check(is_finite(best_cost), "Stage %d rock %d has a carvable passing lane" % [stage_num, index])
			line.append(Vector2(station - 3.0, best_lane))
			line.append(Vector2(station + 3.0, best_lane))
			previous_lane = best_lane
		line.append(Vector2(float(info["course_length_m"]), 0.0))
		var elapsed := 0.0
		var completed := false
		var fell := false
		var hit_count := 0
		var cursor := 0
		for _frame in 4800:
			var state: Dictionary = _game.get_run_state()
			var distance_m: float = state["distance_m"]
			var query := distance_m + 2.0
			while cursor < line.size() - 2 and line[cursor + 1].x < query:
				cursor += 1
			var previous := line[cursor]
			var next := line[cursor + 1]
			var amount := clampf(inverse_lerp(previous.x, next.x, query), 0.0, 1.0)
			var target := lerpf(previous.y, next.y, amount)
			var target_velocity := (next.y - previous.y) / (next.x - previous.x) * float(state["speed_kmh"]) / 3.6
			_follow(target, target_velocity)
			state = await _tick()
			elapsed += _step_s
			if int(state["stage"]) == stage_num and int(state["launch_rock_hits"]) > hit_count:
				hit_count = int(state["launch_rock_hits"])
				print("ROUTE_HIT stage=%d station=%.3f lateral=%.3f target=%.3f hits=%d" % [stage_num, state["distance_m"], state["lateral_m"], target, hit_count])
			if state["phase"] == &"freefall":
				fell = true
				break
			if state["stage"] != stage_num or state["phase"] == &"finish":
				completed = true
				break
		_check(completed and not fell, "Stage %d completes scripted fast line at %.2fs" % [stage_num, elapsed])
		_check(elapsed >= 25.0 and elapsed <= 35.0, "Stage %d actual fast time %.2fs" % [stage_num, elapsed])
		_check(hit_count == 0, "Stage %d has a rock-free fast line, actual hits %d" % [stage_num, hit_count])
		print("STAGE_RIDE %d elapsed_s=%.3f hits=%d completed=%s fell=%s" % [stage_num, elapsed, hit_count, completed, fell])
