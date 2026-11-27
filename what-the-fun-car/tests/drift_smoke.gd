extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const STAMP_SECTION := "breakwater_bay_v1/rally_pickup_v1/stamp_run_1lap_v1"

var game: RacingGame
var record_path := "res://build/drift-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	var legacy := ConfigFile.new()
	legacy.set_value(STAMP_SECTION, "best_lap_seconds", 85.25)
	assert(legacy.save(record_path) == OK)
	_open_game()
	await process_frame
	while game.event_index != game.DRIFT_CHALLENGE:
		game.hud.event_requested.emit()
	_verify_drift_gates()
	game.hud.selection_requested.emit()
	game.hud.start_requested.emit()
	Input.action_press("accelerate_max")
	await _frames(120)
	Input.action_press("steer_right", 0.85)
	Input.action_press("brake")
	await _frames(7)
	Input.action_release("brake")
	await _frames(32)
	Input.action_release("steer_right")
	Input.action_press("steer_left", 0.55)
	await _frames(15)
	Driver.release()
	Input.action_press("brake")
	await _frames(80)
	assert(game.drift_points >= 1 and game.drift_seconds > 0.0, "Brake tap must score on asphalt")
	game.hud.pause_requested.emit()
	var paused := Vector3(game.lap_time, game.drift_points, game.drift_seconds)
	await _frames(45)
	assert(Vector3(game.lap_time, game.drift_points, game.drift_seconds) == paused)
	game.hud.start_requested.emit()
	await _frames(2600)
	assert(game.finished and game.hud._result_title.text == "TIME UP")
	assert(absf(game.lap_time - 45.0) < 0.001)
	var best := roundi(game.drift_points)
	print("Drift brake tap: %d points, %.3f valid seconds; pause/resume and 45-second finish" % [best, game.drift_seconds])
	Driver.release()
	game.hud.restart_requested.emit()
	assert(is_zero_approx(game.drift_points) and is_zero_approx(game.drift_seconds))
	await _frames(2710)
	assert(game.finished and game.drift_points == 0.0)
	assert(game._record.get_value(game.DRIFT_RECORD, "best_points") == best)
	game.hud.restart_requested.emit()
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(265, 0.75, -184)))
	Input.action_press("accelerate_max")
	for frame in 2710:
		await physics_frame
		if game.finished:
			break
	Driver.release()
	assert(game.finished and game.hud._result_penalty.text == "FELL OFF COURSE", str(game.car.position))
	assert(game._record.get_value(game.DRIFT_RECORD, "best_points") == best)
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	game.hud.event_requested.emit()
	assert(game.event_index == 1 and game.best_lap == 85.25)
	while game.event_index != game.DRIFT_CHALLENGE:
		game.hud.event_requested.emit()
	assert(game.hud._menu_best.text == "BEST   %d PTS" % best)
	print("PASS drift: stationary zero, physical fall, isolated records after restart")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	quit()


func _verify_drift_gates() -> void:
	var car := game.car
	var road := game.track.sample_transform(40.0)
	var step := 1.0 / 60.0
	for condition in ["valid", "stationary spin", "reverse", "backward motion", "airborne", "collision", "off road", "wrong way", "low speed", "small slip", "large slip"]:
		car.global_transform = road
		if condition == "off road":
			car.global_position += road.basis.x * (game.track.road_width * 0.5 + 0.2)
		car.linear_velocity = -road.basis.z * (12.0 if condition != "backward motion" else -12.0)
		game._last_position = car.global_position + road.basis.z * (0.2 if condition != "wrong way" else -0.2)
		if condition == "stationary spin":
			game._last_position = car.global_position
		car.reverse_gear = condition == "reverse"
		car.grounded = condition != "airborne"
		car.obstacle_contact = condition == "collision"
		car.speed_kph = 29.99 if condition == "low speed" else 30.0
		car.slip_angle = {"small slip": 0.149, "large slip": 0.801}.get(condition, -0.15)
		car.drift_strength = 0.5
		var previous := game.drift_points
		game._advance_drift(step, 40.0)
		var expected := 100.0 * 0.5 * step if condition == "valid" else 0.0
		assert(is_equal_approx(game.drift_points - previous, expected), condition)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
