extends SceneTree

var game: RacingGame
var _max_speed: float = 0.0
var _max_error: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/test_record.cfg"
	root.add_child(game)
	await process_frame
	assert(not game.running)
	assert(game.track.progress_at(game.car.global_position) < 0.1, "Initial lap must start at finish line")
	game.hud.start_requested.emit()
	assert(game.running)
	Input.action_press("accelerate")
	for frame in range(180):
		await physics_frame
	assert(game.car.speed_kph > 60.0, "Full game input did not accelerate car")
	Input.action_release("accelerate")
	game.toggle_pause()
	var paused_at := game.car.global_position
	var paused_time := game.lap_time
	for frame in range(30):
		await physics_frame
	assert(game.car.global_position.distance_to(paused_at) < 0.001)
	assert(is_equal_approx(game.lap_time, paused_time))
	game.toggle_pause()
	var resume_at := game.car.global_position
	for frame in range(30):
		await physics_frame
	assert(game.car.speed_kph > 45.0, "Pause/resume discarded momentum")
	assert(game.car.global_position.distance_to(resume_at) > 3.0, "Resume failed to continue movement")
	game.switch_view()
	assert(game.camera_mode == 1)
	game.restart_run()
	var frames := 0
	var distance_travelled: float = 0.0
	var previous_progress := game.track.progress_at(game.car.global_position)
	while game.completed_laps < 1 and frames < 18000:
		_drive()
		await physics_frame
		frames += 1
		var progress := game.track.progress_at(game.car.global_position)
		var travelled := fposmod(progress - previous_progress, game.track.track_length)
		if travelled < 25.0:
			distance_travelled += travelled
		previous_progress = progress
		if frames % 1800 == 0:
			print("Driving: frame=%s progress=%.1f speed=%.1f checkpoint=%s" % [frames, game.track.progress_at(game.car.global_position), game.car.speed_kph, game.get("_next_checkpoint")])
	Input.action_release("accelerate")
	Input.action_release("brake")
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	assert(game.completed_laps >= 1, "Automatic driver could not complete the physical circuit")
	assert(distance_travelled > game.track.track_length - 1.0, "Recorded lap did not cover entire circuit")
	assert(game.best_lap > 0.0)
	var saved := ConfigFile.new()
	assert(saved.load(game.record_path) == OK)
	assert(is_equal_approx(float(saved.get_value("circuit_01", "best_lap_seconds")), game.best_lap))
	var output := {"lap_seconds": frames / 60.0, "saved_best_lap_seconds": game.best_lap, "lap_distance_m": distance_travelled, "max_speed_kph": _max_speed, "max_lateral_error_m": _max_error, "frames": frames, "completed_laps": game.completed_laps}
	var file := FileAccess.open("res://build/game-smoke.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(output, "\t"))
	file.close()
	file = null
	saved = null
	print("PASS game: start, acceleration, pause, camera switch, reset, physical lap, saved record ", JSON.stringify(output))
	game.queue_free()
	game = null
	await process_frame
	await process_frame
	quit(0)


func _drive() -> void:
	var car := game.car
	var track := game.track
	var offset := track.progress_at(car.global_position)
	var speed := car.speed_kph / 3.6
	var lookahead := 7.0 + speed * 0.48
	var aim := track.sample_transform(offset + lookahead).origin
	var displacement := aim - car.global_position
	displacement.y = 0.0
	var right := car.global_basis.x
	var curvature := 2.0 * displacement.dot(right) / maxf(displacement.length_squared(), 1.0)
	var steering := clampf(curvature * maxf(speed, 4.0) / 1.05, -1.0, 1.0)
	var tightest: float = 0.001
	for distance in range(0, 81, 4):
		var before := -track.sample_transform(offset + distance - 1.0).basis.z
		var after := -track.sample_transform(offset + distance + 1.0).basis.z
		tightest = maxf(tightest, before.angle_to(after) * 0.5)
	var target_speed := clampf(sqrt(7.0 / tightest), 7.5, 29.0)
	var throttle := clampf((target_speed - speed) * 0.6, 0.0, 1.0)
	var brake := clampf((speed - target_speed) * 0.25, 0.0, 0.7)
	Input.action_press("accelerate", throttle)
	Input.action_press("brake", brake)
	Input.action_press("steer_right", maxf(steering, 0.0))
	Input.action_press("steer_left", maxf(-steering, 0.0))
	_max_speed = maxf(_max_speed, car.speed_kph)
	_max_error = maxf(_max_error, car.global_position.distance_to(track.sample_transform(offset).origin))
