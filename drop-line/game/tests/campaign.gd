extends SceneTree

const SCENE := preload("res://scenes/main.tscn")
const Course := preload("res://scripts/world/course.gd")
const Rider := preload("res://scripts/rider/rider.gd")
const RideAudio := preload("res://scripts/audio/ride_audio.gd")
const Sound := RideAudio.Sound
const REQUIRED_STATE := ["stage", "stage_count", "stage_elapsed_s", "launch_rock_hits", "last_respawn_stage", "phase", "speed_kmh", "altitude_m", "lateral_m", "fov_deg", "airborne_s", "course_distance_m", "loaded_stages"]
const ROAD_SAMPLE_M := 4.0
const CAMERA_ASPECTS := [Vector2i(1280, 720), Vector2i(960, 1280)]
const CAMERA_LOOKAHEAD := [4.0, 12.0, 25.0]
const COMPOSITION_PARTS := [0.065, 0.425, 0.62]

var _game: Node3D
var _audio: RideAudio
var _failures := PackedStringArray()
var _step_s := 1.0 / 120.0
var _follow_integral := 0.0
var _follow_station := -INF
var _camera_stats: Dictionary
var _camera_tick := 0
var _camera_sample_stride := 1
var _camera_last_eye: Vector3
var _camera_last_road_station := -INF
var _camera_eye := SphereShape3D.new()
var _camera_near_plane := BoxShape3D.new()
var _camera_query := PhysicsShapeQueryParameters3D.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_step_s = 1.0 / Engine.physics_ticks_per_second
	_check(Engine.physics_ticks_per_second == 120, "Campaign runner requires 120 Hz physics")
	var args := OS.get_cmdline_user_args()
	for argument in args:
		if argument.begins_with("--camera-sample-stride="):
			_camera_sample_stride = maxi(1, argument.get_slice("=", 1).to_int())
	_check_course_data()
	if args.has("--metadata"):
		_report_result()
		return
	_game = SCENE.instantiate()
	root.add_child(_game)
	current_scene = _game
	_audio = _game.get_node(^"RideAudio")
	await physics_frame
	if args.has("--seams-only"):
		await _check_gates()
	elif args.has("--run-only"):
		await _check_continuous_run()
	elif args.has("--camera-only") or args.has("--projection-only"):
		await _check_cameras(args)
	elif args.has("--graze-only"):
		await _check_rock_graze()
	elif args.has("--rocks-only"):
		await _check_rock_contact()
		await _check_rock_dodge()
		await _check_rock_graze()
	elif args.has("--controls-only"):
		await _check_controls()
	elif args.has("--feedback-only"):
		await _check_touch_restart()
		await _check_feedback()
	else:
		await _check_controls()
		await _check_feedback()
		await _check_rock_dodge()
		await _check_gates(true)
		await _check_braking()
		if not args.has("--checks-only"):
			await _check_cameras(args)
	var streams: Array[WeakRef] = []
	for player: AudioStreamPlayer in _audio.get_children():
		if player.stream != null:
			streams.append(weakref(player.stream))
	_game.queue_free()
	await process_frame
	var deadline := Time.get_ticks_msec() + 1000
	while streams.any(func(stream: WeakRef) -> bool: return stream.get_ref() != null):
		if Time.get_ticks_msec() >= deadline:
			_check(false, "Audio streams released during scene shutdown")
			break
		await process_frame
	_report_result()

func _report_result() -> void:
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
	var course := Course.new()
	course.build()
	var summit := course.frame_at(0.0).origin
	var coast := course.frame_at(course.length).origin
	_check(summit.y > 2500.0 and coast.y >= 5.0 and coast.y <= 200.0, "Route descends from a high summit to the coast")
	var total_turns := Vector2i.ZERO
	var route_yaw_change := 0.0
	var longest_route_straight := 0.0
	var narrowest_road := INF
	var widest_road := 0.0
	var road_width_sum := 0.0
	var road_width_samples := 0
	var ridge_sections := 0
	var wall_sides := Vector2i.ZERO
	var horizontal_m := 0.0
	var maximum_grade := 0.0
	for stage_num in range(1, Course.STAGE_COUNT + 1):
		var info := course.get_stage_info(stage_num)
		var rocks: Array = info["rocks"]
		var start_m := course.stage_start(stage_num)
		var end_m := course.stage_end(stage_num)
		var length_m: float = info["course_length_m"]
		var start := course.frame_at(start_m)
		var end := course.frame_at(end_m)
		var drop_m := start.origin.y - end.origin.y
		var expected_s: float = info["estimated_completion_s"]
		_check(info["stage"] == stage_num and info["stage_count"] == Course.STAGE_COUNT, "Stage %d identity" % stage_num)
		_check(is_equal_approx(length_m, end_m - start_m) and length_m > 800.0, "Stage %d length %.2fm" % [stage_num, length_m])
		_check(drop_m > 0.0, "Stage %d drops %.2fm" % [stage_num, drop_m])
		_check(course.stage_at((start_m + end_m) * 0.5) == stage_num, "Stage %d absolute station lookup" % stage_num)
		_check(not rocks.is_empty(), "Stage %d has rock hazards" % stage_num)
		var previous_distance := -INF
		for rock: Dictionary in rocks:
			var distance_m: float = rock["distance_m"]
			var lateral_m: float = rock["lateral_m"]
			var half_width_m: float = rock["half_width_m"]
			var road_width := course.half_width_at(start_m + distance_m)
			var escape_width := maxf(road_width + lateral_m - half_width_m, road_width - lateral_m - half_width_m)
			_check(distance_m > previous_distance and distance_m > 0.0 and distance_m < length_m, "Stage %d sorted rock station %.2fm" % [stage_num, distance_m])
			_check(absf(lateral_m) + half_width_m < road_width, "Stage %d rock sits on asphalt %.2fm" % [stage_num, distance_m])
			_check(escape_width >= 1.0, "Stage %d clean passage %.2fm at %.2fm" % [stage_num, escape_width, distance_m])
			_check(not course.is_gate_zone(start_m + distance_m), "Stage %d gate zone free of rock at %.2fm" % [stage_num, distance_m])
			previous_distance = distance_m
		var turns := Vector2i.ZERO
		var yaw_change := 0.0
		var longest_straight := 0.0
		var straight := 0.0
		var ridge := 0.0
		var section_walls := Vector2i.ZERO
		var previous := start
		var samples := ceili(length_m / ROAD_SAMPLE_M)
		for index in range(1, samples + 1):
			var station := lerpf(start_m, end_m, float(index) / samples)
			var frame := course.frame_at(station)
			var travel := frame.origin - previous.origin
			var horizontal := Vector2(travel.x, travel.z).length()
			horizontal_m += horizontal
			maximum_grade = maxf(maximum_grade, -travel.y / horizontal)
			var width := course.half_width_at(station) * 2.0
			narrowest_road = minf(narrowest_road, width)
			widest_road = maxf(widest_road, width)
			road_width_sum += width
			road_width_samples += 1
			_check(frame.origin.is_finite() and frame.basis.is_finite(), "Stage %d finite frame at %.2fm" % [stage_num, station])
			_check(frame.origin.z < previous.origin.z and frame.origin.y <= previous.origin.y + 0.002, "Stage %d strictly forward and downhill at %.2fm" % [stage_num, station])
			var old_heading := (previous.basis.z * Vector3(1, 0, 1)).normalized()
			var heading := (frame.basis.z * Vector3(1, 0, 1)).normalized()
			var delta_yaw := rad_to_deg(old_heading.signed_angle_to(heading, Vector3.UP))
			if absf(delta_yaw) < 0.16:
				straight += length_m / samples
			else:
				longest_straight = maxf(longest_straight, straight)
				straight = 0.0
				if yaw_change * delta_yaw < 0.0:
					turns += _turn_count(yaw_change)
					yaw_change = 0.0
				yaw_change += delta_yaw
				if route_yaw_change * delta_yaw < 0.0:
					total_turns += _turn_count(route_yaw_change)
					route_yaw_change = 0.0
				route_yaw_change += delta_yaw
			var left_wall := course.wall_at(station, -1.0)
			var right_wall := course.wall_at(station, 1.0)
			section_walls += Vector2i(int(left_wall > 0.72), int(right_wall > 0.72))
			if maxf(left_wall, right_wall) < 0.14:
				ridge += length_m / samples
			previous = frame
		longest_straight = maxf(longest_straight, straight)
		turns += _turn_count(yaw_change)
		longest_route_straight = maxf(longest_route_straight, longest_straight)
		ridge_sections += int(ridge >= 100.0)
		wall_sides += section_walls
		if stage_num < Course.STAGE_COUNT:
			_check_seam_geometry(course, stage_num)
		print("STAGE_DATA %d length=%.2f drop=%.2f rocks=%d estimated_s=%.2f left_turns=%d right_turns=%d straight_m=%.1f ridge_m=%.1f" %
			[stage_num, length_m, drop_m, rocks.size(), expected_s, turns.x, turns.y, longest_straight, ridge])
	total_turns += _turn_count(route_yaw_change)
	_check(mini(total_turns.x, total_turns.y) >= 40 and maxi(total_turns.x, total_turns.y) <= mini(total_turns.x, total_turns.y) * 1.2, "Balanced continuous left and right bends of at least 25 degrees")
	var bend_count := total_turns.x + total_turns.y
	var average_bend_spacing := course.length / maxi(1, bend_count)
	_check(bend_count >= 85 and average_bend_spacing >= 95.0 and average_bend_spacing <= 160.0, "Dense mountain route has at least 85 bends spaced about 100 to 150 m apart")
	_check(longest_route_straight <= 45.0 and ridge_sections >= 2 and mini(wall_sides.x, wall_sides.y) > 10, "Continuous bends retain exposed ridges and varied mountain walls")
	_check(narrowest_road >= 2.2 and widest_road <= 3.3, "Asphalt stays between 2.2 and 3.3 m wide")
	print("ROAD_DENSITY bends=%d average_bend_m=%.3f longest_straight_m=%.3f width_min_m=%.3f width_mean_m=%.3f width_max_m=%.3f" %
		[bend_count, average_bend_spacing, longest_route_straight, narrowest_road, road_width_sum / road_width_samples, widest_road])
	var average_grade := (summit.y - coast.y) / horizontal_m
	var base_grade := tan(asin(course.frame_at(85.0).basis.z.y))
	_check(average_grade >= 0.38 and average_grade <= 0.42, "Mean downhill grade is 38 to 42 percent, measured %.2f percent" % (average_grade * 100.0))
	_check(base_grade > 0.22 and maximum_grade > 0.59, "Both the base grade and steepest spans exceed the original route")
	print("ROAD_GRADE horizontal_m=%.3f mean_pct=%.3f base_pct=%.3f max_pct=%.3f" %
		[horizontal_m, average_grade * 100.0, base_grade * 100.0, maximum_grade * 100.0])
	print("ROUTE_DATA length=%.2f summit=%.2f coast=%.2f left_turns=%d right_turns=%d left_wall_m=%.1f right_wall_m=%.1f" %
		[course.length, summit.y, coast.y, total_turns.x, total_turns.y, wall_sides.x * ROAD_SAMPLE_M, wall_sides.y * ROAD_SAMPLE_M])
	course.free()

func _turn_count(yaw_change: float) -> Vector2i:
	return Vector2i(int(yaw_change >= 25.0), int(yaw_change <= -25.0))

func _check_seam_geometry(course: Course, stage_num: int) -> void:
	var station := course.gate_at(stage_num)
	var seam := course.frame_at(station)
	var before := course.frame_at(station - 0.08)
	var after := course.frame_at(station + 0.08)
	var position_error := (before.origin + after.origin).distance_to(seam.origin * 2.0) * 0.5
	var tangent_error := rad_to_deg(before.basis.z.angle_to(after.basis.z))
	var grade_error := absf(before.basis.z.y - after.basis.z.y)
	var bank_error := absf(before.basis.x.y - after.basis.x.y)
	var width_error := absf(course.half_width_at(station - 0.08) - course.half_width_at(station + 0.08)) * 2.0
	_check(is_equal_approx(station, course.stage_end(stage_num)) and is_equal_approx(station, course.stage_start(stage_num + 1)), "Gate %d uses the shared section endpoint" % stage_num)
	_check(position_error < 0.006 and tangent_error < 0.15 and grade_error < 0.003 and bank_error < 0.003 and width_error < 0.008,
		"Seam %d geometry position=%.4fm tangent=%.4fdeg grade=%.5f bank=%.5f width=%.4fm" %
		[stage_num, position_error, tangent_error, grade_error, bank_error, width_error])
	print("SEAM_GEOMETRY %d position_m=%.4f tangent_deg=%.4f grade=%.5f bank=%.5f width_m=%.4f" %
		[stage_num, position_error, tangent_error, grade_error, bank_error, width_error])

func _tick() -> Dictionary:
	await physics_frame
	var state: Dictionary = _game.get_run_state()
	if not _camera_stats.is_empty():
		_camera_tick += 1
		if _camera_tick % _camera_sample_stride == 0:
			_sample_camera(state)
	return state

func _follow(target: float = 0.0, target_velocity: float = 0.0) -> void:
	var state: Dictionary = _game.get_run_state()
	var station: float = state["course_distance_m"]
	if absf(station - _follow_station) > 5.0:
		_follow_integral = 0.0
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
	_check(absf(float(state["course_distance_m"]) - _game.course.stage_start(4) - 90.0) < 0.01, "load_stage maps the local station into the shared route")
	_check_streaming(state)
	_game.set_camera_mode(1)
	_check(_game.get_run_state()["camera_mode"] == 1, "set_camera_mode selects Chase")
	_game.set_camera_mode(2)
	_check(_game.get_run_state()["camera_mode"] == 2, "set_camera_mode selects Helmet")
	_game.set_camera_mode(0)
	var camera := root.get_camera_3d()
	var lens := camera.get("_barrel_rect") as ColorRect
	_check(_game.get_run_state()["camera_mode"] == 0 and lens != null and lens.visible, "Thrill camera keeps its speed-linked lens")
	_audio.play_rock_impact(1.0)
	_check(_audio.feedback_state()["active_events"].has(Sound.ROCK_VAULT), "Rock cue is playing before pause")
	_game.set_paused(true)
	_check_audio_reset([], "Pause")
	_check(_audio.feedback_state()["paused"], "Pause suspends feedback")
	var paused_distance: float = _game.get_run_state()["distance_m"]
	var paused_elapsed: float = _game.get_run_state()["stage_elapsed_s"]
	for _frame in 4:
		await process_frame
	_check(is_equal_approx(_game.get_run_state()["distance_m"], paused_distance), "set_paused freezes physics")
	_check(is_equal_approx(_game.get_run_state()["stage_elapsed_s"], paused_elapsed), "set_paused freezes stage timer")
	_game.set_paused(false)
	_check(not _audio.feedback_state()["paused"], "Resume enables fresh feedback")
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
	await _check_touch_restart()
	print("CONTROLS_OK")

func _check_touch_restart() -> void:
	var added_controls := not _game.has_node(^"HUD/TouchControls")
	if added_controls:
		_game._add_touch_controls()
	var controls := _game.get_node(^"HUD/TouchControls")
	var restart := controls.get_node(^"RESTART") as TouchScreenButton
	var camera_button := controls.get_node(^"CAM") as TouchScreenButton
	_game.load_stage(3, 90.0, 150.0)
	var tap_before := _audio_count(Sound.TAP)
	var camera_mode := int(_game.get_run_state()["camera_mode"])
	camera_button.pressed.emit()
	_check(_audio_count(Sound.TAP) == tap_before + 1 and int(_game.get_run_state()["camera_mode"]) == (camera_mode + 1) % 3,
		"Touch CAM advances the camera and plays one soft tap")
	_game.set_camera_mode(camera_mode)
	await _tick()
	_game.rider._begin_fall(-1.0)
	await _tick()
	var before: Dictionary = _game.get_run_state()
	_check(before["stage"] == 3 and before["phase"] == &"freefall" and before["stage_elapsed_s"] > 0.0, "Touch restart starts from an active Stage 3 fall")
	_check(float(_audio.feedback_state()["gains"][Sound.FALLING]) > 0.0, "Touch restart starts with live fall wind")
	restart.pressed.emit()
	var state: Dictionary = _game.get_run_state()
	_check(state["stage"] == 1 and is_zero_approx(state["course_distance_m"]), "Touch RESTART places the rider at the Stage 1 summit")
	_check(state["phase"] == &"riding" and state["fall_time_s"] < 0.0 and is_zero_approx(state["airtime_s"]) and is_zero_approx(state["stage_elapsed_s"]),
		"Touch RESTART resets phase, airtime, fall and stage timers")
	_check(state["laps"] == 0 and state["respawns"] == 0 and state["launch_rock_hits"] == 0, "Touch RESTART clears campaign counters")
	_check(root.get_camera_3d().global_position.distance_to(state["position"]) < 8.0, "Touch RESTART snaps the camera to the summit rider")
	_check(_audio_count(Sound.TAP) == tap_before + 2, "Touch RESTART plays one new soft tap")
	_check_audio_reset([Sound.TAP], "Touch RESTART")
	await _tick()
	_check(is_zero_approx(_audio.feedback_state()["gains"][Sound.FALLING]), "Touch RESTART does not revive fall wind")
	if added_controls:
		controls.queue_free()
	print("TOUCH_RESTART stage=%d station_m=%.3f phase=%s stage_elapsed_s=%.3f" %
		[state["stage"], state["course_distance_m"], state["phase"], state["stage_elapsed_s"]])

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

func _audio_count(sound: int) -> int:
	return _audio.feedback_state()["event_counts"][sound]

func _check_audio_reset(expected_events: Array[int], reason: String) -> void:
	var feedback := _audio.feedback_state()
	var active: Array[int] = feedback["active_events"]
	active.sort()
	_check(active == expected_events, "%s keeps only feedback events %s, got %s" % [reason, expected_events, active])
	_check(is_equal_approx(feedback["duck_gain"], 1.0) and is_zero_approx(feedback["pass_side"]), "%s clears ducking and pass pan" % reason)
	for bus: StringName in [&"Wind", &"Surface"]:
		_check(is_zero_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))), "%s restores the %s bus level" % [reason, bus])
	_check(is_zero_approx(feedback["gains"][Sound.FALLING]), "%s clears fall wind" % reason)

func _check_feedback() -> void:
	_check_audio_buses()
	_check_audio_motion()
	await _check_pass_by()
	await _check_rock_contact(true)
	await _check_landing_feedback()
	await _check_rock_graze(true)
	await _check_fall(3, 2, 1.0, true)
	await _check_cliff_contact()
	_check_pace_markers()

func _check_audio_buses() -> void:
	var buses: Array[StringName] = [&"Wind", &"Surface", &"Impact", &"Cue"]
	var layout_path := String(ProjectSettings.get_setting("audio/buses/default_bus_layout"))
	_check(layout_path == "res://default_bus_layout.tres" and ResourceLoader.load(layout_path) is AudioBusLayout, "Project binds the audio bus layout resource")
	_check(AudioServer.get_bus_name(0) == &"Master" and AudioServer.bus_count == buses.size() + 1, "Master and exactly four source buses are loaded")
	var limiter := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter if AudioServer.get_bus_effect_count(0) == 1 else null
	_check(limiter != null and AudioServer.is_bus_effect_enabled(0, 0) and is_equal_approx(limiter.ceiling_db, -1.0),
		"Master has an enabled hard limiter with a -1 dB ceiling")
	for bus in buses:
		var index := AudioServer.get_bus_index(bus)
		_check(index > 0 and AudioServer.get_bus_send(index) == &"Master", "%s is routed to Master" % bus)
	var actual: Dictionary[StringName, int] = {}
	for player: AudioStreamPlayer in _audio.get_children():
		_check(buses.has(player.bus) and player.stream is AudioStreamWAV, "%s uses a known bus and baked WAV" % player.name)
		actual[player.bus] = actual.get(player.bus, 0) + 1
	for bus in buses:
		_check(actual.has(bus), "%s has a real runtime audio player" % bus)
	var wind_bus := AudioServer.get_bus_index(&"Wind")
	_check(wind_bus > 0 and AudioServer.get_bus_effect_count(wind_bus) == 1 and AudioServer.get_bus_effect(wind_bus, 0) is AudioEffectLowPassFilter,
		"Wind has its runtime low-pass filter")
	var feedback := _audio.feedback_state()
	_check(feedback["pool_size"] > 0 and feedback["pool_size"] <= 24, "One-shot playback uses a small, fixed player pool")
	print("AUDIO_BUSES players=%s player_pool=%d limiter_db=-1 bake_ms=%.2f" %
		[actual, feedback["pool_size"], float(feedback["bake_usec"]) / 1000.0])

func _check_audio_motion() -> void:
	var cases := [
		[Sound.UPRIGHT, Rider.Phase.ROAD, 0.0, 0.0, -1.0],
		[Sound.TUCK, Rider.Phase.ROAD, 1.0, 0.0, -1.0],
		[Sound.AIRTIME, Rider.Phase.CREST, 0.0, 3.0, -1.0],
		[Sound.FALLING, Rider.Phase.FREEFALL, 0.0, -35.0, 2.7]
	]
	var cutoff_values := {}
	for wind: Array in cases:
		_audio.reset_feedback()
		_audio.set_motion(46.0, 0.0, wind[2], 0.0, wind[1], wind[3], wind[4], 0.0)
		var state := _audio.feedback_state()
		var gains: PackedFloat32Array = state["gains"]
		var pitches: PackedFloat32Array = state["pitches"]
		for layer in gains.size():
			_check(is_finite(gains[layer]) and gains[layer] >= 0.0 and is_finite(pitches[layer]) and pitches[layer] > 0.0,
				"Wind case %d has a finite mix and positive pitches (layer %d)" % [wind[0], layer])
		var strongest_wind := 0
		for layer in range(1, 4):
			if gains[layer] > gains[strongest_wind]:
				strongest_wind = layer
		_check(strongest_wind == wind[0] and gains[strongest_wind] > 0.0, "Wind case %d routes to its own dominant sound" % wind[0])
		var cutoff := float(state["cutoff_hz"])
		_check(is_finite(cutoff) and cutoff > 0.0, "Wind case %d sets a valid low-pass target" % wind[0])
		cutoff_values[roundi(cutoff)] = true
		for layer in range(Sound.WHEELS, Sound.EDGE + 1):
			if wind[1] != Rider.Phase.ROAD:
				_check(is_zero_approx(gains[layer]), "Airborne case %d silences contact layer %d" % [wind[0], layer])
		print("AUDIO_WIND layer=%d gain=%.3f pitch=%.3f cutoff_hz=%.1f" % [wind[0], gains[strongest_wind], pitches[strongest_wind], cutoff])
	_check(cutoff_values.size() == cases.size(), "Every wind state has its own low-pass target")
	_audio.set_motion(46.0, 0.0, 0.0, 0.0, Rider.Phase.FREEFALL, -8.0, 0.3, 0.0)
	var early := _audio.feedback_state()
	var early_gain: float = early["gains"][Sound.FALLING]
	var early_pitch: float = early["pitches"][Sound.FALLING]
	_audio.set_motion(46.0, 0.0, 0.0, 0.0, Rider.Phase.FREEFALL, -35.0, 2.7, 0.0)
	var late := _audio.feedback_state()
	_check(float(late["gains"][Sound.FALLING]) > early_gain and float(late["pitches"][Sound.FALLING]) < early_pitch,
		"Deepening freefall gains pressure while its pitch sweeps down")
	_audio.set_motion(46.0, 0.0, 0.0, 0.0, Rider.Phase.ROAD, 0.0, -1.0, 0.0)
	var straight := _audio.feedback_state()
	var straight_carve: float = straight["gains"][Sound.CARVE]
	var straight_slide: float = straight["gains"][Sound.SLIDE]
	_audio.set_motion(46.0, 0.9, 0.0, 0.0, Rider.Phase.ROAD, 0.0, -1.0, 0.0)
	var carve := _audio.feedback_state()
	var turn_carve: float = carve["gains"][Sound.CARVE]
	_audio.set_motion(46.0, 0.9, 0.0, 1.0, Rider.Phase.ROAD, 0.0, -1.0, 0.9)
	var slide := _audio.feedback_state()
	_check(float(straight["gains"][Sound.WHEELS]) > 0.0 and turn_carve > straight_carve, "Wheels roll and strong steering increases carve audio")
	_check(float(slide["gains"][Sound.SLIDE]) > straight_slide and float(slide["gains"][Sound.CARVE]) < turn_carve,
		"Slide braking shifts the mix from carve to gritty slide")
	_check(float(slide["gains"][Sound.EDGE]) > 0.0, "Road shoulder adds an edge-warning sound")
	_audio.reset_feedback()

func _check_pass_by() -> void:
	_game.load_stage(1, 0.0, 0.0)
	_game.set_input_override()
	var before := _audio_count(Sound.WHOOSH)
	_check(not _audio.play_pass_by(2.0, -1.0), "Slow pass stays silent")
	_check(_audio.play_pass_by(48.0, -1.0) and _audio_count(Sound.WHOOSH) == before + 1, "Fast left pass plays once")
	_check(is_equal_approx(_audio.feedback_state()["pass_side"], -1.0), "Left pass is panned left")
	_check(not _audio.play_pass_by(48.0, 1.0) and _audio_count(Sound.WHOOSH) == before + 1, "Pass cooldown rejects an immediate retrigger")
	for _frame in 144:
		await _tick()
	_check(_audio.play_pass_by(48.0, 1.0) and _audio_count(Sound.WHOOSH) == before + 2, "Pass cooldown recovers")
	_check(is_equal_approx(_audio.feedback_state()["pass_side"], 1.0), "Right pass is panned right")
	_audio.reset_feedback()
	_check_audio_reset([], "Run reset after pass")
	var roadside := _game.get_node(^"World/Section1/Roadside")
	var course: Course = _game.course
	var marker_station := -1.0
	var marker_side := 0.0
	var lane := 0.0
	for marker: Dictionary in roadside.pace_markers:
		var station: float = marker["distance_m"]
		var side: float = marker["side"]
		var candidate := side * (course.half_width_at(station) - 0.17)
		if station >= 60.0 and station < 150.0 and course.wall_at(station, side) < 0.70 and roadside.pass_side_between(station - 0.25, station, candidate) == side:
			marker_station = station
			marker_side = side
			lane = candidate
			break
	_check(marker_station > 0.0, "An exposed roadside marker provides a valid close-pass fixture")
	if marker_station <= 0.0:
		return
	_game.load_stage(1, marker_station - 0.2, 172.8)
	var rider: Rider = _game.rider
	rider.lateral_m = lane
	rider.position = rider.road_frame * Vector3(lane, Rider.WHEEL_CLEARANCE, 0.0)
	_game.set_input_override(0.2 * marker_side)
	for _frame in 4:
		await _tick()
	_check(_audio_count(Sound.WHOOSH) == before + 3 and is_equal_approx(_audio.feedback_state()["pass_side"], marker_side),
		"Crossing a real roadside marker emits one spatial whoosh")
	print("AUDIO_PASS marker_m=%.1f side=%+.0f nearby_cues=%d" % [marker_station, marker_side, _audio_count(Sound.WHOOSH) - before])

func _check_rock_contact(check_audio := false) -> void:
	_game.load_stage(1)
	var rocks: Array = _game.get_stage_info()["rocks"]
	var rock: Dictionary = rocks[0]
	_game.load_stage(1, float(rock["distance_m"]) - 60.0, 165.0)
	var vault_before := _audio_count(Sound.ROCK_VAULT) if check_audio else 0
	var grazes_before := _audio_count(Sound.ROCK_GRAZE) if check_audio else 0
	var takeoffs_before := _audio_count(Sound.TAKEOFF) if check_audio else 0
	var launched := false
	var landed := false
	var upward_velocity := -INF
	var peak_clearance := 0.0
	var airborne_s := 0.0
	var apex := -INF
	var takeoff := 0.0
	var takeoff_shake := 0.0
	var landed_drop := 0.0
	var measured_drop := 0.0
	var camera := root.get_camera_3d()
	for _frame in 720:
		_follow(float(rock["lateral_m"]))
		var state := await _tick()
		if state["launch_rock_hits"] > 0:
			takeoff = maxf(takeoff, state["takeoff_impact"])
			if float(state["takeoff_impact"]) > 0.0:
				takeoff_shake = maxf(takeoff_shake, (camera.impact_rotation_rad as Vector3).length())
			if not launched:
				launched = true
				upward_velocity = (state["velocity"] as Vector3).y
				_check(state["phase"] == &"airtime", "Rock contact enters airtime")
				_check(float(state["speed_kmh"]) > 140.0, "Rock contact preserves high forward speed")
				if check_audio:
					_check(_audio_count(Sound.ROCK_VAULT) == vault_before + 1 and _audio_count(Sound.ROCK_GRAZE) == grazes_before,
						"Centered rock vault selects its strong impact cue once")
					_check(_audio_count(Sound.TAKEOFF) == takeoffs_before + 1, "Rock vault adds one launch-air cue")
					_check(float(_audio.feedback_state()["duck_gain"]) < 1.0, "Rock vault ducks wind and surface")
			if state["phase"] == &"airtime":
				apex = maxf(apex, state["altitude_m"])
				airborne_s += _step_s
				var road: Transform3D = _game.course.frame_at(state["course_distance_m"])
				peak_clearance = maxf(peak_clearance, float(state["altitude_m"]) - road.origin.y)
			elif state["phase"] == &"riding":
				landed = true
				landed_drop = state["last_landing_drop_m"]
				measured_drop = apex - float(state["altitude_m"])
				break
		if state["phase"] == &"freefall":
			break
	_check(launched and upward_velocity > 0.0, "Road rock gives positive upward velocity %.3fm/s" % upward_velocity)
	_check(landed and peak_clearance > 0.7 and airborne_s > 0.2, "Rock vault lands on road, peak %.3fm duration %.3fs" % [peak_clearance, airborne_s])
	_check(takeoff > 0.5 and takeoff_shake > deg_to_rad(0.12), "Real rock collision triggers camera rotation pulse")
	_check(landed_drop > 0.5 and absf(landed_drop - measured_drop) < 0.06, "Rock vault records the actual apex-to-road drop")
	print("ROCK_VAULT upward=%.3f peak_m=%.3f airborne_s=%.3f landed=%s drop_m=%.3f observed_drop_m=%.3f takeoff=%.3f shake_deg=%.3f" %
		[upward_velocity, peak_clearance, airborne_s, landed, landed_drop, measured_drop, takeoff, rad_to_deg(takeoff_shake)])

func _check_landing_feedback() -> void:
	_game.set_camera_mode(2)
	var low := await _land_from_height(0.2, false)
	var middle := await _land_from_height(5.0, false)
	var high := await _land_from_height(14.0, false)
	var recovered := await _land_from_height(14.0, true)
	_check(absf(low["impulse"]) < 0.025 and absf(low["wobble"]) < 0.025, "Low hop barely steers or sways")
	for signal_name: String in ["height", "impact", "press", "shake", "wobble", "impulse", "body", "rebound", "sound_gain"]:
		_check(float(low[signal_name]) < float(middle[signal_name]) and float(middle[signal_name]) < float(high[signal_name]),
			"Landing %s strictly increases with actual drop" % signal_name)
	_check(is_equal_approx(low["duck"], 1.0) and float(high["duck"]) < 0.99, "Heavy landing ducks wind while a light tap leaves it unchanged")
	_check(high["impulse"] > 2.0 and absf(high["exit"]) > absf(recovered["exit"]) + 0.20 and absf(recovered["exit"]) < 0.24 and recovered["riding"],
		"Countersteering recovers from a hard landing")
	_check(is_equal_approx(high["impulse"], recovered["impulse"]) and is_equal_approx(high["height"], recovered["height"]) and
		is_equal_approx(high["wobble"], recovered["wobble"]), "Repeated landing produces identical signed impulse")
	_game.set_camera_mode(0)

func _land_from_height(height: float, countersteer: bool) -> Dictionary:
	_game.load_stage(1, 85.0, 65.0)
	_game.set_input_override()
	var rider = _game.rider
	var camera := root.get_camera_3d()
	var landings: Array[Vector3] = []
	var record_landing := func(drop_m: float, downward_speed_mps: float, strength: float) -> void:
		landings.append(Vector3(drop_m, downward_speed_mps, strength))
	rider.landed.connect(record_landing)
	var clips: Array[int] = [Sound.LAND_LIGHT, Sound.LAND_MEDIUM, Sound.LAND_HARD]
	var counts_before := PackedInt32Array()
	for clip in clips:
		counts_before.append(_audio_count(clip))
	var wanted := Sound.LAND_LIGHT if height < 1.0 else (Sound.LAND_MEDIUM if height < 10.0 else Sound.LAND_HARD)
	rider.position.y += height
	var apex: float = rider.position.y
	rider._air_apex_y = apex
	rider._air_speed = rider.speed_mps
	rider.phase = rider.Phase.CREST
	rider.rock_airborne = true
	rider.airtime_s = 0.12
	rider.velocity.y = -18.0 if height < 0.5 else 0.0
	var state: Dictionary
	for _frame in 360:
		state = await _tick()
		if state["phase"] != &"airtime":
			break
	_check(state["phase"] == &"riding", "Controlled drop %.1fm returns to the road" % height)
	var drop: float = state["last_landing_drop_m"]
	_check(absf(drop - (apex - float(state["altitude_m"]))) < 0.01, "Controlled drop %.1fm matches world-space height" % height)
	var impact: float = state["landing_impact"]
	var impulse: float = state["last_landing_lateral_impulse_mps"]
	var wobble: float = state["landing_wobble"]
	var press := 0.0
	var shake := 0.0
	var body := float(state["landing_compression_m"])
	var rebound := float(state["landing_rebound_m"])
	var duck := float(_audio.feedback_state()["duck_gain"])
	for _frame in 30:
		if countersteer:
			_game.set_input_override(-signf(impulse) * 0.55)
		state = await _tick()
		press = maxf(press, -(camera.impact_offset_m as Vector3).y)
		shake = maxf(shake, (camera.impact_rotation_rad as Vector3).length())
		body = maxf(body, state["landing_compression_m"])
		rebound = maxf(rebound, state["landing_rebound_m"])
		duck = minf(duck, _audio.feedback_state()["duck_gain"])
	rider.landed.disconnect(record_landing)
	_check(landings.size() == 1, "Drop %.1f m emits exactly one real landing signal" % height)
	if landings.size() == 1:
		var landing := landings[0]
		_check(landing.is_finite() and landing.y > 0.0 and landing.z > 0.0 and landing.z <= 1.0 and is_equal_approx(landing.x, drop)
			and is_equal_approx(landing.y, state["last_landing_speed_mps"]), "Drop %.1f m reports measured distance, downward speed and normalized strength" % height)
	for index in clips.size():
		var expected := counts_before[index] + int(clips[index] == wanted)
		_check(_audio_count(clips[index]) == expected, "Drop %.1f m plays only its expected landing tier (%d)" % [height, wanted])
	var sound_gain := float(_audio.feedback_state()["event_gains"][wanted])
	_check(is_finite(sound_gain) and sound_gain > 0.0 and body > 0.0 and rebound > 0.0, "Drop %.1f m produces finite sound and a compress/rebound pose" % height)
	print("AUDIO_LANDING fixture_m=%.1f downward_mps=%.3f clip=%d one_shots=%d gain=%.3f body_m=%.4f rebound_m=%.4f duck=%.3f" %
		[height, state["last_landing_speed_mps"], wanted, landings.size(), sound_gain, body, rebound, duck])
	var exit := float(state["lateral_m"])
	print("LANDING requested_m=%.2f measured_m=%.3f impact=%.3f press_m=%.3f shake_deg=%.3f wobble=%.3f impulse_mps=%.3f exit_m=%.3f counter=%s" %
		[height, drop, impact, press, rad_to_deg(shake), wobble, impulse, exit, countersteer])
	return {"height": drop, "impact": impact, "press": press, "shake": shake, "wobble": wobble, "impulse": impulse,
		"body": body, "rebound": rebound, "duck": duck, "sound_gain": sound_gain, "exit": exit, "riding": state["phase"] == &"riding"}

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

func _check_rock_graze(check_audio := false) -> void:
	_game.load_stage(4)
	var rocks: Array = _game.get_stage_info()["rocks"]
	var rock: Dictionary = rocks[1]
	var side := signf(float(rock["lateral_m"]))
	var collision_width := float(rock["half_width_m"]) + 0.17
	var target := float(rock["lateral_m"]) + side * collision_width * 0.70
	_game.load_stage(4, float(rock["distance_m"]) - 75.0, 170.0)
	var graze_before := _audio_count(Sound.ROCK_GRAZE) if check_audio else 0
	var vault_before := _audio_count(Sound.ROCK_VAULT) if check_audio else 0
	var takeoffs_before := _audio_count(Sound.TAKEOFF) if check_audio else 0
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
			_game.set_input_override(side if release_s < 0.55 else 0.0)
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
	_check(fell and hit_count == 1, "Outside rock graze remains steerable into a one-hit cliff departure")
	if check_audio:
		_check(_audio_count(Sound.ROCK_GRAZE) == graze_before + 1 and _audio_count(Sound.ROCK_VAULT) == vault_before,
			"Glancing rock contact plays the scrape cue once")
		_check(_audio_count(Sound.TAKEOFF) == takeoffs_before + 1, "Glancing launch adds one launch-air cue")
	if not launched:
		print("GRAZE_APPROACH phase=%s distance=%.3f lateral=%.3f target=%.3f velocity=%s" % [closest["phase"], closest["distance_m"], closest["lateral_m"], target, closest["velocity"]])
	print("ROCK_GRAZE stage=4 rock=1 impact_ratio=%.3f steer=%.3f hits=%d launched=%s fell=%s launch_m=%.3f departure_m=%.3f" % [impact_ratio, approach_steer, hit_count, launched, fell, launch_station, departure_station])

func _check_fall(from_stage: int, to_stage: int, side: float, check_audio := false) -> void:
	_game.load_stage(from_stage)
	var info: Dictionary = _game.get_stage_info()
	var start := lerpf(float(info["ridge_start_m"]), float(info["ridge_end_m"]), 0.58)
	var course: Course = _game.course
	var absolute := course.stage_start(from_stage) + start
	_check(course.wall_at(absolute + 25.0, side) < 0.35, "Stage %d has an open edge for the %.0f-side fall" % [from_stage, side])
	_game.load_stage(from_stage, start, 170.0)
	var edge_before := _audio_count(Sound.EDGE_SLIP) if check_audio else 0
	var end_before := _audio_count(Sound.FALL_END) if check_audio else 0
	var respawn_before := _audio_count(Sound.RESPAWN) if check_audio else 0
	var peak_shoulder_gain := 0.0
	var entered := false
	for _frame in 720:
		_game.set_input_override(side, 0.0, 0.0)
		var state := await _tick()
		if state["phase"] == &"freefall":
			entered = true
			break
		if check_audio:
			peak_shoulder_gain = maxf(peak_shoulder_gain, _audio.feedback_state()["gains"][Sound.EDGE])
	_check(entered, "Stage %d steering off cliff enters freefall" % from_stage)
	if not entered:
		return
	if check_audio:
		_check(peak_shoulder_gain > 0.0, "Rider hears the shoulder warning before actually leaving the road")
		_check(_audio_count(Sound.EDGE_SLIP) == edge_before + 1 and _audio_count(Sound.RESPAWN) == respawn_before,
			"Cliff departure plays one slip cue before respawn")
	_game.set_input_override()
	var elapsed := float(_game.get_run_state()["fall_time_s"])
	var returned := false
	var last_fall_time := elapsed
	var peak_fall_wind := 0.0
	for _frame in 480:
		var state := await _tick()
		elapsed += _step_s
		if state["phase"] != &"freefall":
			returned = true
			_check(state["stage"] == to_stage and state["last_respawn_stage"] == to_stage, "Fall Stage %d respawns at Stage %d" % [from_stage, to_stage])
			_check(float(state["distance_m"]) <= 1.0, "Fall respawns at stage start")
			var respawn_frame := course.frame_at(course.stage_start(to_stage))
			_check(respawn_frame.origin.distance_to(state["position"]) < 1.0 and absf(float(state["speed_kmh"]) - 65.0) < 1.0,
				"Stage %d respawn lands on its streamed checkpoint" % to_stage)
			_check_streaming(state)
			break
		last_fall_time = float(state["fall_time_s"])
		if check_audio:
			peak_fall_wind = maxf(peak_fall_wind, _audio.feedback_state()["gains"][Sound.FALLING])
	_check(returned and elapsed >= 3.2 - _step_s and elapsed < 3.2 + _step_s * 3.0, "Full 3.2s fall, measured %.4fs last sample %.4fs" % [elapsed, last_fall_time])
	if check_audio:
		_check(peak_fall_wind > 0.0 and _audio_count(Sound.EDGE_SLIP) == edge_before + 1, "Freefall sustains valley wind without repeating the edge cue")
		_check(_audio_count(Sound.FALL_END) == end_before + 1 and _audio_count(Sound.RESPAWN) == respawn_before + 1,
			"Cliff sequence plays one closing impact and one respawn settle")
		_check_audio_reset([Sound.RESPAWN], "Cliff respawn")
		print("AUDIO_FALL shoulder_gain=%.3f peak_fall_gain=%.3f end_cues=%d settle_cues=%d" %
			[peak_shoulder_gain, peak_fall_wind, _audio_count(Sound.FALL_END) - end_before, _audio_count(Sound.RESPAWN) - respawn_before])
	print("FALL %d->%d duration_s=%.4f last_sample_s=%.4f returned=%s" % [from_stage, to_stage, elapsed, last_fall_time, returned])

func _check_cliff_contact() -> void:
	var station := 130.0
	_game.load_stage(1, station, 65.0)
	_game.set_input_override()
	var rider: Rider = _game.rider
	var contacts: Array[float] = []
	var record_contact := func(strength: float) -> void: contacts.append(strength)
	rider.wall_struck.connect(record_contact)
	rider.phase = Rider.Phase.FREEFALL
	rider.fall_time_s = 0.8
	rider.fall_side = 1
	rider.global_position = rider.landscape.shoulder_point(station, 1.0, 5.0) + Vector3.UP * 2.0
	rider.velocity = Vector3.DOWN * 22.0
	var before := _audio_count(Sound.CLIFF_HIT)
	for _frame in 24:
		await _tick()
	rider.wall_struck.disconnect(record_contact)
	var events := _audio_count(Sound.CLIFF_HIT) - before
	_check(contacts.size() >= 2 and events == 1, "Physical cliff contacts play one impact within the scrape cooldown")
	print("AUDIO_CLIFF_CONTACT collisions=%d cues=%d" % [contacts.size(), events])

func _check_braking() -> void:
	var speeds := PackedFloat64Array()
	for brake: float in [0.0, 1.0]:
		_game.load_stage(1, 85.0, 170.0)
		_game.set_input_override(0.0, 1.0, brake)
		var state: Dictionary
		for _frame in 90:
			state = await _tick()
		_check(state["phase"] == &"riding", "Braking comparison finishes on the road with brake %.1f" % brake)
		speeds.append(state["speed_kmh"])
	_check(speeds[0] > 170.0 and speeds[1] < 152.0, "Full slide braking slows the rider on the steeper base grade")
	print("ROAD_BRAKING start_kmh=170.0 coasting_kmh=%.3f braking_kmh=%.3f elapsed_s=0.75" % [speeds[0], speeds[1]])

func _check_cameras(args: PackedStringArray) -> void:
	var old_size := root.size
	var old_content_size := root.content_scale_size
	_camera_eye.radius = 0.12
	_camera_query.collision_mask = _game.rider.landscape.RIM_COLLISION_MASK
	for aspect_index in CAMERA_ASPECTS.size():
		var aspect_name := "16:9" if aspect_index == 0 else "3:4"
		if args.has("--camera-aspect=16:9") and aspect_index != 0 or args.has("--camera-aspect=3:4") and aspect_index != 1:
			continue
		var shape: Vector2i = CAMERA_ASPECTS[aspect_index]
		root.content_scale_size = shape
		root.size = shape
		await process_frame
		_check(absf(root.get_visible_rect().size.aspect() - Vector2(shape).aspect()) < 0.002, "Camera verification uses viewport %s" % aspect_name)
		for mode in 3:
			if args.has("--camera-mode=0") and mode != 0 or args.has("--camera-mode=1") and mode != 1 or args.has("--camera-mode=2") and mode != 2:
				continue
			_game.set_camera_mode(mode)
			var label: String = "%s %s" % [aspect_name, root.get_camera_3d().get_mode_name()]
			await _check_camera_projection(label)
			if mode != 1:
				await _check_downhill_composition(label, mode)
			if args.has("--projection-only"):
				continue
			_camera_tick = 0
			_camera_last_road_station = -INF
			_camera_stats = {
				"samples": 0, "below": 0, "eye_overlap": 0, "near_overlap": 0, "blocked": Vector3i.ZERO,
				"left": 0, "right": 0, "airtime": 0, "landing": 0, "freefall": 0, "min_clearance": INF,
				"max_road_step_m": 0.0, "roll_min_deg": INF, "roll_max_deg": -INF, "max_retreat_m": 0.0, "worst_step": {}, "first_failure": {},
			}
			await _check_continuous_run()
			await _check_rock_contact()
			await _check_fall(1, 1, -1.0)
			await _check_fall(3, 2, 1.0)
			var stats := _camera_stats
			_camera_stats = {}
			print("CAMERA_CLEARANCE %s %s" % [label, stats])
			_check(stats.samples > 30000 / _camera_sample_stride and stats.left > 0 and stats.right > 0 and stats.airtime > 0 and stats.landing > 0 and stats.freefall > 150,
				"%s covers the full run, both edges, jumps, landings and freefall" % label)
			_check(stats.below == 0 and stats.eye_overlap == 0 and stats.near_overlap == 0,
				"%s final eye and near plane clear terrain in every phase" % label)
			_check(stats.blocked == Vector3i.ZERO, "%s sees the road at 4/12/25 m while riding" % label)
			_check(stats.max_road_step_m < 1.25 * _camera_sample_stride, "%s riding camera moves continuously at %d Hz sampling" % [label, 120 / _camera_sample_stride])
			if mode == 0:
				_check(stats.roll_min_deg < -11.0 and stats.roll_max_deg > 11.0 and maxf(absf(stats.roll_min_deg), absf(stats.roll_max_deg)) <= 23.0,
					"%s banks visibly into both turn directions with at most 23 degrees of riding roll" % label)
			_check(stats.max_retreat_m <= 2.001, "%s caps composition retreat at two meters" % label)
	root.size = old_size
	root.content_scale_size = old_content_size
	_game.set_camera_mode(0)

func _check_camera_projection(label: String) -> void:
	var course: Course = _game.course
	var camera := root.get_camera_3d()
	var sum := 0.0
	for part: float in [0.065, 0.425, 0.62]:
		_game.load_stage(1, course.stage_end(1) * part, 175.0)
		_game.set_input_override(0.0, 1.0, 0.0)
		for _frame in 8:
			await _tick()
		await process_frame
		var station := float(_game.get_run_state()["course_distance_m"])
		var forward := -camera.global_basis.z
		var horizontal := (forward * Vector3(1, 0, 1)).normalized()
		var horizon := _camera_uv(camera, camera.global_position + horizontal * 1000.0).y
		var rows := PackedFloat64Array()
		for ahead: float in CAMERA_LOOKAHEAD:
			var point := course.frame_at(station + ahead).origin
			var uv := _camera_uv(camera, point)
			_check(not camera.is_position_behind(point) and Rect2(0.02, 0.02, 0.96, 0.96).has_point(uv),
				"%s keeps %.0fm of road in view on the %.3f stage sample" % [label, ahead, part])
			rows.append(uv.y)
		if part < 0.6:
			sum += rows[2] - horizon
		print("CAMERA_PROJECTION %s part=%.3f station_m=%.3f pitch_deg=%.3f grade_deg=%.3f horizon=%.5f rows=%s" %
			[label, part, station, rad_to_deg(asin(-forward.y)), rad_to_deg(asin(_game.rider.road_frame.basis.z.y)), horizon, rows])
	var gap := sum * 0.5
	_check(gap > 0.10, "%s keeps a clear projected descent below the horizontal reference" % label)
	print("CAMERA_DESCENT %s measured=%.5f" % [label, gap])

func _camera_uv(camera: Camera3D, point: Vector3) -> Vector2:
	var screen := root.get_visible_rect().size
	var uv := camera.unproject_position(point) / screen
	if camera.get("mode") != 0:
		return uv
	var material := camera.get("_barrel") as ShaderMaterial
	var strength: float = material.get_shader_parameter("strength")
	var centered := uv - Vector2(0.5, 0.5)
	var aspect := Vector2(screen.aspect(), 1.0)
	var radial := centered * aspect
	var radius_squared := 4.0 * radial.length_squared() / aspect.length_squared()
	var lower := 0.0
	var upper := 1.0 + strength
	for _iteration in 18:
		var scale := (lower + upper) * 0.5
		var source_scale := scale * (1.0 + strength * radius_squared * scale * scale) / (1.0 + strength)
		if source_scale < 1.0:
			lower = scale
		else:
			upper = scale
	return Vector2(0.5, 0.5) + centered * ((lower + upper) * 0.5)

func _check_downhill_composition(label: String, mode: int) -> void:
	var course: Course = _game.course
	var camera := root.get_camera_3d()
	var screen := root.get_visible_rect().size
	for index in COMPOSITION_PARTS.size():
		var station: float = course.stage_end(1) * COMPOSITION_PARTS[index]
		_game.load_stage(1, station - 24.0, 175.0)
		for _frame in 60:
			_follow()
			await _tick()
		station = _game.get_run_state()["course_distance_m"]
		_game.rider.set_physics_process(false)
		for _frame in 12:
			await physics_frame
		_game.rider.set_physics_process(true)
		var sample := "%s part=%.3f" % [label, COMPOSITION_PARTS[index]]
		var pose := camera.get_camera_transform()
		var horizontal := (-pose.basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
		var horizon := _camera_uv(camera, pose.origin + horizontal * 9000.0).y
		var near_uv := _camera_uv(camera, course.frame_at(station + 4.0).origin)
		var far_uv := _camera_uv(camera, course.frame_at(station + 25.0).origin)
		var spread := near_uv.y - far_uv.y
		var rider_top := INF
		var rider_bottom := -INF
		var rider_center := NAN
		var rider_height := NAN
		_check(Rect2(0.02, 0.02, 0.96, 0.96).has_point(near_uv) and Rect2(0.02, 0.02, 0.96, 0.96).has_point(far_uv),
			"%s frames the near and far pavement" % sample)
		if mode == 0:
			for point: Vector3 in _game.rider.model.get_framing_points():
				var row := _camera_uv(camera, point).y
				rider_top = minf(rider_top, row)
				rider_bottom = maxf(rider_bottom, row)
			rider_center = (rider_top + rider_bottom) * 0.5
			rider_height = rider_bottom - rider_top
			_check(rider_center >= (0.55 if index == 2 else 0.64) and rider_center <= 0.78 and rider_top > 0.04 and rider_bottom < 0.95,
				"%s keeps the enlarged rider in the lower third, measured center %.3f" % [sample, rider_center])
			if screen.aspect() < 1.0:
				_check(rider_height >= 0.22 and rider_height <= (0.40 if index == 2 else 0.32),
					"%s keeps the portrait rider enlarged with the full airborne pose visible, measured height %.3f" % [sample, rider_height])
			_check(horizon >= 0.06 and horizon <= 0.48,
				"%s leaves a clear mountain and sea panorama above the road, horizon %.3f" % [sample, horizon])
			_check(near_uv.y > 0.48 and (index == 2 or spread > 0.01),
				"%s starts the near pavement in the lower half with a visible descending road span" % sample)
		else:
			_check(horizon >= -0.08 and horizon <= 0.30,
				"%s keeps the Helmet horizon in the top third" % sample)
		print("CAMERA_COMPOSITION %s station_m=%.3f rider_center=%.5f rider_height=%.5f horizon=%.5f road_4m_row=%.5f road_25m_row=%.5f road_span=%.5f horizon_to_25m=%.5f" %
			[sample, station, rider_center, rider_height, horizon, near_uv.y, far_uv.y, spread, far_uv.y - horizon])

func _sample_camera(state: Dictionary) -> void:
	var camera := root.get_camera_3d()
	var terrain: Node3D = _game.rider.landscape
	var space := _game.get_world_3d().direct_space_state
	var pose := camera.get_camera_transform()
	var eye := pose.origin
	var altitude := eye.y - float(terrain.height_at(eye.x, eye.z))
	var below := altitude < 0.0
	_camera_query.shape = _camera_eye
	_camera_query.transform = Transform3D(Basis.IDENTITY, eye)
	var eye_overlap := not space.intersect_shape(_camera_query, 1).is_empty()
	var frustum := camera.get_frustum()
	var near_plane := frustum[0]
	var top_left: Vector3 = near_plane.intersect_3(frustum[2], frustum[3])
	var bottom_right: Vector3 = near_plane.intersect_3(frustum[4], frustum[5])
	var extent := (pose.basis.inverse() * (bottom_right - top_left)).abs()
	_camera_near_plane.size = Vector3(extent.x, extent.y, 0.02)
	_camera_query.shape = _camera_near_plane
	_camera_query.transform = Transform3D(pose.basis, (top_left + bottom_right) * 0.5)
	var near_overlap := not space.intersect_shape(_camera_query, 1).is_empty()
	_camera_stats.samples += 1
	_camera_stats.below += int(below)
	_camera_stats.eye_overlap += int(eye_overlap)
	_camera_stats.near_overlap += int(near_overlap)
	_camera_stats.min_clearance = minf(_camera_stats.min_clearance, altitude)
	var phase: StringName = state["phase"]
	var station := float(state["course_distance_m"])
	var lane := float(state["lateral_m"])
	var travel := station - _camera_last_road_station
	if phase == &"riding" and travel > 0.0 and travel < 0.65 * _camera_sample_stride:
		var step := eye.distance_to(_camera_last_eye)
		if step > _camera_stats.max_road_step_m:
			_camera_stats.max_road_step_m = step
			_camera_stats.worst_step = {"station": station, "lane": lane, "eye": eye, "previous_eye": _camera_last_eye, "step_m": step, "station_step_m": travel}
	_camera_last_eye = eye
	_camera_last_road_station = station if phase == &"riding" else -INF
	var blocked := Vector3i.ZERO
	match phase:
		&"airtime":
			_camera_stats.airtime += 1
		&"freefall":
			_camera_stats.freefall += 1
		&"riding":
			var course: Course = _game.course
			var edge_sample := course.half_width_at(station) * 0.75
			var roll := rad_to_deg(atan2(pose.basis.x.y, pose.basis.y.y))
			_camera_stats.roll_min_deg = minf(_camera_stats.roll_min_deg, roll)
			_camera_stats.roll_max_deg = maxf(_camera_stats.roll_max_deg, roll)
			_camera_stats.max_retreat_m = maxf(_camera_stats.max_retreat_m, camera.get("_frame_retreat"))
			_camera_stats.left += int(lane < -edge_sample)
			_camera_stats.right += int(lane > edge_sample)
			_camera_stats.landing += int(state["landing_impact"] > 0.035)
			for index in CAMERA_LOOKAHEAD.size():
				var frame := course.frame_at(station + CAMERA_LOOKAHEAD[index])
				var goal := frame.origin + frame.basis.y * 0.20
				var ray := PhysicsRayQueryParameters3D.create(eye, goal, terrain.RIM_COLLISION_MASK)
				ray.hit_back_faces = true
				blocked[index] = int(not space.intersect_ray(ray).is_empty())
			_camera_stats.blocked += blocked
	if (below or eye_overlap or near_overlap or blocked != Vector3i.ZERO) and _camera_stats.first_failure.is_empty():
		_camera_stats.first_failure = {"phase": phase, "station": station, "lane": lane, "eye": eye,
			"clearance": altitude, "eye_overlap": eye_overlap, "near_overlap": near_overlap, "blocked": blocked}

func _check_gates(check_audio := false) -> void:
	var course: Course = _game.course
	var failures_before := _failures.size()
	for stage_num in range(1, Course.STAGE_COUNT + 1):
		var station := course.gate_at(stage_num)
		_game.load_stage(stage_num, station - course.stage_start(stage_num) - 35.0, 170.0)
		var cue := Sound.FINISH if stage_num == Course.STAGE_COUNT else Sound.GATE
		var cue_before := _audio_count(cue) if check_audio else 0
		_follow(0.55)
		await _tick()
		var state := await _tick()
		_check_streaming(state)
		_check_pavement_clearance(stage_num, course.stage_start(stage_num), course.stage_end(stage_num), ROAD_SAMPLE_M)
		var clearance_end := station + Course.GATE_DEPARTURE
		if stage_num == Course.STAGE_COUNT:
			clearance_end = course.length + Course.RUNOUT - 1.0
		_check_pavement_clearance(stage_num, station - Course.GATE_APPROACH, clearance_end, 1.0)
		_check_gate_visibility(stage_num, station)
		if stage_num < Course.STAGE_COUNT:
			_check_asphalt_join(stage_num, station)
		var entry_speed := float(state["speed_kmh"])
		var worst_speed_loss := 0.0
		var camera := root.get_camera_3d()
		var max_camera_step := 0.0
		var crossed := false
		for _frame in 240:
			var before := state
			var previous_eye := camera.global_position
			var pass_before := _audio_count(Sound.WHOOSH) if check_audio and not crossed else 0
			_follow(0.55)
			state = await _tick()
			max_camera_step = maxf(max_camera_step, camera.global_position.distance_to(previous_eye))
			if stage_num == Course.STAGE_COUNT and state["phase"] == &"finish":
				crossed = true
				break
			worst_speed_loss = maxf(worst_speed_loss, float(before["speed_kmh"]) - float(state["speed_kmh"]))
			if not crossed and int(state["stage"]) != stage_num:
				crossed = true
				_check_gate_crossing(stage_num, before, state)
				if check_audio:
					_check(_audio_count(Sound.WHOOSH) == pass_before + 1 and is_zero_approx(_audio.feedback_state()["pass_side"]),
						"Gate %d adds one centered pass-by to its crossing cue" % stage_num)
			if float(state["course_distance_m"]) > station + 18.0 or state["phase"] == &"freefall":
				break
		_check(crossed, "Gate %d advances through the checkpoint or stops at the finish" % stage_num)
		if stage_num < Course.STAGE_COUNT:
			_check(state["phase"] == &"riding" and int(state["stage"]) == stage_num + 1 and float(state["course_distance_m"]) > station + 18.0,
				"Gate %d keeps riding after entry" % stage_num)
			_check(worst_speed_loss < 0.35 and float(state["speed_kmh"]) >= entry_speed - 1.0, "Gate %d introduces no braking pulse" % stage_num)
			_check(max_camera_step < 1.25, "Gate %d camera pose advances continuously (max %.3fm/tick)" % [stage_num, max_camera_step])
		else:
			var finish_elapsed: float = state["stage_elapsed_s"]
			for _frame in 144:
				state = await _tick()
			_check(state["stage"] == Course.STAGE_COUNT and state["phase"] == &"finish" and float(state["speed_kmh"]) < 0.01,
				"Final gate comes to a stop and holds stage 10")
			_check(float(state["course_distance_m"]) >= station and float(state["course_distance_m"]) < course.length + Course.RUNOUT,
				"Final gate stops inside its clear runout")
			_check(is_equal_approx(float(state["stage_elapsed_s"]), finish_elapsed), "Final gate stops the stage timer")
		if check_audio:
			_check(_audio_count(cue) == cue_before + 1, "Gate %d plays its crossing or finish cue exactly once" % stage_num)
		print("GATE %d crossed=%s entry_kmh=%.3f final_kmh=%.3f max_tick_loss_kmh=%.3f max_camera_step_m=%.3f" %
			[stage_num, crossed, entry_speed, state["speed_kmh"], worst_speed_loss, max_camera_step])
	if _failures.size() == failures_before:
		print("GATES_OK")

func _check_gate_crossing(stage_num: int, before: Dictionary, after: Dictionary) -> void:
	var course: Course = _game.course
	var station := course.gate_at(stage_num)
	var distance := float(after["course_distance_m"])
	var step := distance - float(before["course_distance_m"])
	var motion := (after["position"] as Vector3).distance_to(before["position"])
	var speed_loss := float(before["speed_kmh"]) - float(after["speed_kmh"])
	var hud := _game.get_node(^"HUD/Telemetry")
	_check(before["phase"] == &"riding" and after["phase"] == &"riding" and after["stage"] == stage_num + 1, "Gate %d progresses without entering FINISH" % stage_num)
	_check(distance >= station and step > 0.0 and step < 0.65 and motion < 0.65, "Gate %d crosses in a single physical riding step" % stage_num)
	_check(speed_loss < 0.35, "Gate %d preserves speed (delta %.3f km/h)" % [stage_num, speed_loss])
	_check(float(before["tuck"]) > 0.85 and absf(float(after["tuck"]) - float(before["tuck"])) < 0.02, "Gate %d preserves held tuck" % stage_num)
	_check(absf(float(after["steer"]) - float(before["steer"])) < 0.09 and absf(float(after["lateral_m"]) - float(before["lateral_m"])) < 0.11,
		"Gate %d preserves steering and lane" % stage_num)
	_check(after["camera_mode"] == before["camera_mode"] and absf(float(after["fov_deg"]) - float(before["fov_deg"])) < 0.60,
		"Gate %d preserves camera mode and continuous FOV" % stage_num)
	_check(absf(float(after["distance_m"]) - (distance - station)) < 0.004 and float(after["stage_elapsed_s"]) <= _step_s,
		"Gate %d resets only local progress origin and timer" % stage_num)
	_check(hud.get("_stage") == stage_num + 1 and float(hud.get("_stage_time")) > 1.0, "Gate %d updates the existing HUD" % stage_num)
	_check_streaming(after)
	_check(after["loaded_stages"].has(stage_num) and after["loaded_stages"].has(stage_num + 1), "Gate %d has both meshes mounted during traversal" % stage_num)
	print("GATE_CROSS %d position_step_m=%.3f station_step_m=%.3f speed_kmh=%.3f->%.3f tuck=%.3f->%.3f lane=%.3f->%.3f" %
		[stage_num, motion, step, before["speed_kmh"], after["speed_kmh"], before["tuck"], after["tuck"], before["lateral_m"], after["lateral_m"]])

func _check_streaming(state: Dictionary) -> void:
	var stage_num: int = state["stage"]
	var loaded: Array = state["loaded_stages"]
	_check(loaded.size() <= 3 and loaded.has(stage_num), "Current section %d mounted with at most two neighbors (%s)" % [stage_num, loaded])
	for section: int in loaded:
		_check(absi(section - stage_num) <= 1, "Section %d unloaded outside the window of section %d" % [section, stage_num])

func _check_pace_markers() -> void:
	var course: Course = _game.course
	var instance_total := 0
	var batch_total := 0
	var minimum_clearance := INF
	for stage_num in range(1, Course.STAGE_COUNT + 1):
		_game.load_stage(stage_num)
		var roadside := _game.get_node("World/Section%d/Roadside" % stage_num)
		var markers: Array = roadside.pace_markers
		var instances := 0
		var bounds := AABB()
		var batches := roadside.find_children("PaceMarkers_*", "MultiMeshInstance3D", false, false)
		for batch: MultiMeshInstance3D in batches:
			var mesh := batch.multimesh
			_check(mesh.mesh.get_surface_count() == 1, "Stage %d posts use one draw surface per batch" % stage_num)
			_check(batch.get_child_count() == 0, "Stage %d post batch has no collision children" % stage_num)
			bounds = mesh.mesh.get_aabb()
			instances += mesh.instance_count
		_check(instances == markers.size() and instances > 100 and batches.size() <= 12, "Stage %d batches all %d visible post instances" % [stage_num, instances])
		for marker: Dictionary in markers:
			var station: float = marker.distance_m
			var pose: Transform3D = marker.transform
			var road_bounds := (course.frame_at(station).affine_inverse() * pose) * bounds
			var side: float = marker.side
			var inner_edge := road_bounds.position.x if side > 0.0 else -road_bounds.end.x
			var first := station - road_bounds.end.z
			var last := station - road_bounds.position.z
			var clearance := inner_edge - maxf(course.half_width_at(first), course.half_width_at(last))
			minimum_clearance = minf(minimum_clearance, clearance)
			_check(clearance > 0.05, "Stage %d post at %.1fm clears asphalt by %.3fm" % [stage_num, station, clearance])
			_check(not course.is_gate_zone(first) and not course.is_gate_zone(last), "Stage %d post at %.1fm clears the gate sightline zone" % [stage_num, station])
			_check(is_equal_approx(fposmod(station, 10.0), 0.0 if side < 0.0 else 5.0), "Stage %d post at %.1fm preserves staggered pace" % [stage_num, station])
		instance_total += instances
		batch_total += batches.size()
	print("PACE_MARKERS instances=%d batches=%d minimum_asphalt_clearance_m=%.3f" % [instance_total, batch_total, minimum_clearance])

func _check_pavement_clearance(stage_num: int, first: float, last: float, step: float) -> void:
	var course: Course = _game.course
	var terrain: Node3D = _game.rider.landscape
	var space := _game.get_world_3d().direct_space_state
	var samples := ceili((last - first) / step)
	for index in range(samples + 1):
		var distance := lerpf(first, last, float(index) / samples)
		var frame := course.frame_at(distance)
		var shoulder := course.half_width_at(distance) * 0.88
		for lateral: float in [-shoulder, 0.0, shoulder]:
			var pavement := frame * Vector3(lateral, 0.0, 0.0)
			var ground: float = terrain._ground_surface_at(pavement.x, pavement.z)
			var ray := PhysicsRayQueryParameters3D.create(pavement + Vector3.UP * 3.5, pavement + Vector3.UP * 0.07, terrain.RIM_COLLISION_MASK)
			ray.hit_back_faces = true
			var hit := space.intersect_ray(ray)
			if ground > pavement.y + 0.04 or not hit.is_empty():
				var obstacle: String = str(hit.collider.get_path()) if not hit.is_empty() else "terrain grid %.3f m above pavement" % (ground - pavement.y)
				_check(false, "Stage %d has %s above road at %.2fm, lateral %.3fm" % [stage_num, obstacle, distance, lateral])
				return

func _check_gate_visibility(stage_num: int, station: float) -> void:
	var course: Course = _game.course
	var terrain: Node3D = _game.rider.landscape
	var space := _game.get_world_3d().direct_space_state
	var approach := course.frame_at(station - 30.0)
	var gate := course.frame_at(station)
	var exit := course.frame_at(station + 20.0)
	for lane: float in [-1.0, 0.0, 1.0]:
		var eye := approach * Vector3(lane, 2.0, 0.0)
		for target: Vector3 in [gate * Vector3(lane, 0.8, 0.0), exit * Vector3(lane, 1.0, 0.0)]:
			var ray := PhysicsRayQueryParameters3D.create(eye, target, terrain.RIM_COLLISION_MASK)
			ray.hit_back_faces = true
			_check(space.intersect_ray(ray).is_empty(), "Gate %d has clear approach and exit sightline at lane %.1f" % [stage_num, lane])
	var gate_name := "FinishGate" if stage_num == Course.STAGE_COUNT else "CheckpointGate"
	var section := _game.get_node("World/Section%d" % stage_num)
	var marker := section.get_node_or_null(gate_name) as Node3D
	_check(marker != null and marker.global_position.distance_to(gate.origin) < 0.004, "Gate %d marker is mounted at the crossing" % stage_num)
	if stage_num < Course.STAGE_COUNT:
		_check(section.find_child("FinishBluff", true, false) == null, "Gate %d has no terminal bluff" % stage_num)

func _check_asphalt_join(stage_num: int, station: float) -> void:
	var positions: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var uvs: Array[PackedVector2Array] = []
	for section in [stage_num, stage_num + 1]:
		var root_section := _game.get_node_or_null("World/Section%d" % section)
		_check(root_section != null, "Section %d asphalt is mounted at gate %d" % [section, stage_num])
		if root_section == null:
			return
		for road: MeshInstance3D in root_section.find_children("*", "MeshInstance3D", false, false):
			var material := road.mesh.surface_get_material(0) as ShaderMaterial
			if material == null or material.shader != Course.ROAD_SHADER:
				continue
			var arrays := road.mesh.surface_get_arrays(0)
			var texcoords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var edge := texcoords.size() - 2 if section == stage_num else 0
			if absf(texcoords[edge].y - station) < 0.004:
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var vertex_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				positions.append(PackedVector3Array([road.to_global(points[edge]), road.to_global(points[edge + 1])]))
				normals.append(vertex_normals.slice(edge, edge + 2))
				uvs.append(texcoords.slice(edge, edge + 2))
	_check(positions.size() == 2, "Gate %d has both adjoining asphalt mesh edges" % stage_num)
	if positions.size() != 2:
		return
	for edge in 2:
		_check(positions[0][edge].distance_to(positions[1][edge]) < 0.004 and normals[0][edge].distance_to(normals[1][edge]) < 0.002 and
			uvs[0][edge].distance_to(uvs[1][edge]) < 0.004, "Gate %d asphalt edge %d has matching position, normal and station UV" % [stage_num, edge])

func _check_continuous_run() -> void:
	_game.load_stage(1, 0.0, 65.0)
	var course: Course = _game.course
	var rocks := course.rocks
	var line: Array[Vector2] = [Vector2.ZERO]
	var previous_lane := 0.0
	for index in rocks.size():
		var rock: Dictionary = rocks[index]
		var lateral: float = rock["lateral_m"]
		var clearance := float(rock["half_width_m"]) + 0.57
		var station: float = rock["distance_m"]
		var limit := course.half_width_at(station) - 0.22
		var best_lane := 0.0
		var best_cost := INF
		for candidate: float in [previous_lane, 0.0, lateral - clearance, lateral + clearance]:
			if absf(candidate) > limit or absf(candidate - lateral) < clearance - 0.001:
				continue
			var cost := absf(candidate - previous_lane) + absf(candidate) * 0.16
			for following in range(index + 1, mini(index + 3, rocks.size())):
				var next_rock: Dictionary = rocks[following]
				if float(next_rock["distance_m"]) - station < 90.0 and absf(candidate - float(next_rock["lateral_m"])) < float(next_rock["half_width_m"]) + 0.57:
					cost += 0.6
			if cost < best_cost:
				best_cost = cost
				best_lane = candidate
		_check(is_finite(best_cost), "Rock %d has a carvable passing lane" % index)
		line.append(Vector2(station - 3.0, best_lane))
		line.append(Vector2(station + 3.0, best_lane))
		previous_lane = best_lane
	line.append(Vector2(course.length, 0.0))
	var elapsed := 0.0
	var section_elapsed := 0.0
	var completed := false
	var max_loaded := 0
	var peak_speed := 0.0
	var cursor := 0
	var state: Dictionary = _game.get_run_state()
	var stage_num := 1
	var crossed := 0
	for _frame in ceili(course.length / (30.0 * _step_s)):
		var distance := float(state["course_distance_m"])
		var query := distance + 2.0
		while cursor < line.size() - 2 and line[cursor + 1].x < query:
			cursor += 1
		var previous := line[cursor]
		var next := line[cursor + 1]
		var amount := clampf(inverse_lerp(previous.x, next.x, query), 0.0, 1.0)
		var target := lerpf(previous.y, next.y, amount)
		var target_velocity := (next.y - previous.y) / (next.x - previous.x) * float(state["speed_kmh"]) / 3.6
		_follow(target, target_velocity)
		var before := state
		state = await _tick()
		elapsed += _step_s
		section_elapsed += _step_s
		max_loaded = maxi(max_loaded, state["loaded_stages"].size())
		peak_speed = maxf(peak_speed, float(state["speed_kmh"]))
		if int(state["launch_rock_hits"]) > 0 or state["phase"] == &"freefall":
			_check(false, "Continuous clean run failed in Stage %d at %.2fm, phase=%s hits=%d lane=%.3f target=%.3f" %
				[stage_num, state["course_distance_m"], state["phase"], state["launch_rock_hits"], state["lateral_m"], target])
			break
		if int(state["stage"]) != stage_num:
			_check_gate_crossing(stage_num, before, state)
			_check(float(state["speed_kmh"]) >= 160.0, "Continuous run clears gate %d at high speed" % stage_num)
			print("STAGE_RIDE %d elapsed_s=%.3f exit_kmh=%.3f" % [stage_num, section_elapsed, state["speed_kmh"]])
			stage_num = int(state["stage"])
			section_elapsed = 0.0
			crossed += 1
		if state["phase"] == &"finish":
			completed = stage_num == Course.STAGE_COUNT
			print("STAGE_RIDE %d elapsed_s=%.3f exit_kmh=%.3f" % [stage_num, section_elapsed, state["speed_kmh"]])
			break
	_check(completed and crossed == Course.STAGE_COUNT - 1 and state["respawns"] == 0 and state["laps"] == Course.STAGE_COUNT,
		"Single clean run through nine checkpoints and the final finish")
	_check(max_loaded <= 3, "Continuous run mounts at most three sections")
	print("CONTINUOUS_RIDE completed=%s seams=%d elapsed_s=%.3f peak_kmh=%.3f max_loaded=%d" %
		[completed, crossed, elapsed, peak_speed, max_loaded])
