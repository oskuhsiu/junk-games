extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const STOCK_SECTION := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"

var game: RacingGame
var record_path := "res://build/pickup-tune-%d.cfg" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	var legacy := ConfigFile.new()
	legacy.set_value(STOCK_SECTION, "best_lap_seconds", 199.0)
	assert(legacy.save(record_path) == OK)
	_open_game()
	await process_frame
	assert(game.best_lap == 199.0 and not game.grip_tune)
	var medians: Array[float] = []
	var lap_times: Array[float] = []
	var entry_speeds: Array[float] = []
	for grip: bool in [false, true]:
		if grip:
			game.hud._garage_tune.pressed.emit()
			assert(game.best_lap == 0.0)
		assert(game.grip_tune == grip)
		var peaks: Array[float] = []
		for attempt in 3:
			game.hud.start_requested.emit()
			var result := await _drive_bend()
			peaks.append(result.y)
			entry_speeds.append(result.x)
			print("%s %d: entry %.3f km/h, peak %.4f rad, recovery %.3f s" % ["Grip" if grip else "Stock", attempt + 1, result.x, result.y, result.z])
			game.hud.pause_requested.emit()
			game.hud.selection_requested.emit()
		peaks.sort()
		medians.append(peaks[1])
		game.hud.start_requested.emit()
		for frame in 9000:
			Driver.drive(game, false)
			await physics_frame
			if game.finished:
				break
		Driver.release()
		assert(game.completed_laps == 1 and game.finished)
		assert(game.hud._result_penalty.text == ("GRIP TUNE" if grip else "STOCK TUNE"))
		lap_times.append(game.best_lap)
		game.hud.restart_requested.emit()
		assert(game.grip_tune == grip and game.lap_time == 0.0)
		game.hud.pause_requested.emit()
		game.hud.selection_requested.emit()
	assert(medians[1] <= medians[0] * 0.85)
	assert(entry_speeds.max() - entry_speeds.min() < 0.1)
	assert(game.grip_tune and game.car.lateral_grip_multiplier > 1.0)
	game.hud.vehicle_requested.emit()
	assert(not game.grip_tune and game.car.lateral_grip_multiplier == 1.0)
	assert(not game.hud._garage_tune.visible)
	game.hud.vehicle_previous_requested.emit()
	assert(not game.grip_tune and game.best_lap == lap_times[0])
	game.hud._garage_tune.pressed.emit()
	game.hud.event_requested.emit()
	assert(not game.grip_tune and game.car.lateral_grip_multiplier == 1.0)
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	assert(is_equal_approx(game.best_lap, lap_times[0]))
	game.hud._garage_tune.pressed.emit()
	assert(is_equal_approx(game.best_lap, lap_times[1]))
	game.hud.items_requested.emit()
	assert(not game.grip_tune and not game.hud._garage_tune.visible)
	game.hud.items_requested.emit()
	game.hud._garage_tune.pressed.emit()
	game.hud.opponents_requested.emit()
	assert(not game.grip_tune and not game.hud._garage_tune.visible)
	print("PASS pickup tunes: %.1f%% lower median peak, laps %.2f / %.2f, stock and grip persistence, retry, car and mode changes" % [(1.0 - medians[1] / medians[0]) * 100.0, lap_times[0], lap_times[1]])
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	quit()


func _drive_bend() -> Vector3:
	var approach := game.track.sample_transform(180.0)
	approach.origin.y += 0.75
	game.car.reset_to(approach)
	for frame in 45:
		await physics_frame
	Input.action_press("accelerate_max")
	for frame in 180:
		await physics_frame
		if game.car.speed_kph >= 60.0:
			break
	var entry := game.car.speed_kph
	assert(entry >= 60.0 and entry < 61.0)
	Input.action_press("steer_right", 0.85)
	Input.action_press("brake")
	for frame in 7:
		await physics_frame
	Input.action_release("brake")
	var peak := 0.0
	for frame in 32:
		await physics_frame
		peak = maxf(peak, absf(game.car.slip_angle))
	Input.action_release("steer_right")
	Input.action_press("steer_left", 0.55)
	var recovery_frames := 0
	var aligned_frames := 0
	for frame in 120:
		if frame == 15:
			Input.action_release("steer_left")
		await physics_frame
		var slip := absf(game.car.slip_angle)
		peak = maxf(peak, slip)
		aligned_frames = aligned_frames + 1 if slip < 0.05 else 0
		if aligned_frames == 6 and recovery_frames == 0:
			recovery_frames = frame - 4
	Driver.release()
	assert(recovery_frames > 0 and peak > 0.05)
	return Vector3(entry, peak, recovery_frames / 60.0)
