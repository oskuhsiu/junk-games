extends SceneTree

const CircuitDriver = preload("res://tools/circuit_driver.gd")
const RECORD_SECTION := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"

var game: RacingGame
var record_path := "res://build/foreground-%d.cfg" % OS.get_process_id()
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute("res://build") != OK:
		quit(1)
		return
	_open_game()
	await process_frame
	_background()
	_foreground()
	_check(game.hud._overlay_kind == "start" and not game.running, "Background and return leave the Garage on its current grid")
	game.hud._drive_button.pressed.emit()
	await _ticks(45)
	await _pause_while_holding_go("Time Trial")
	await _pause_while_holding_go("Time Trial again")
	_check(not FileAccess.file_exists(record_path), "Suspending a live lap did not write a result")
	for frame in 60 * 135:
		CircuitDriver.drive(game, false)
		await physics_frame
		if not game.running:
			break
	CircuitDriver.release()
	_check(game.finished and game.completed_laps == 1 and game.best_lap > 0.0, "The resumed lap completes in the ordinary race flow")
	var best := game.best_lap
	var saved := FileAccess.get_file_as_string(record_path)
	_background()
	_foreground()
	_check(game.hud._overlay_kind == "result" and FileAccess.get_file_as_string(record_path) == saved, "Backgrounding a finished lap leaves its record and result intact")
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	_check(game.best_lap == best and game._record.get_value(RECORD_SECTION, "best_lap_seconds", 0.0) == best, "A new game reads the completed lap record")
	game.hud._free_drive_button.pressed.emit()
	game.hud._destination_buttons[DrivingHud.Destination.PORT_ALDER].pressed.emit()
	await _ticks(45)
	await _pause_while_holding_go("Port Alder")
	await _pause_while_holding_go("Port Alder again")
	_check(FileAccess.get_file_as_string(record_path) == saved, "Backgrounding Free Drive leaves the circuit record intact")
	DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Foreground: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = record_path
	root.add_child(game)


func _pause_while_holding_go(context: String) -> void:
	var pedal := game.hud._accelerator
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	touch.pressed = true
	root.push_input(touch, true)
	await _ticks(60)
	var pose := game.car.global_transform
	var velocity := game.car.linear_velocity
	var elapsed := game.lap_time
	var checkpoint := game._next_checkpoint
	var distance := game.distance_driven
	var score := game.audio.score
	_check(game.controls.throttle > 0.0 and velocity.length() > 1.0 and score._drive.playing, context + " has throttle, vehicle motion and music before leaving")
	_background()
	await _ticks(12)
	_foreground()
	await _ticks(15)
	_check(not game.running and game.hud._overlay_kind == "pause", context + " waits at Pause after focus and resume notifications")
	_check(game.car.global_transform.is_equal_approx(pose) and game._paused_velocity.is_equal_approx(velocity), context + " preserves pose and velocity")
	_check(game.lap_time == elapsed and game._next_checkpoint == checkpoint and game.distance_driven == distance, context + " freezes time, checkpoint and distance")
	_check(is_zero_approx(game.controls.throttle) and score._drive.stream_paused and not game.audio._engine.playing, context + " releases held input and silences the engine while music pauses")
	game.hud._resume_button.pressed.emit()
	_check(game.running and game.car.linear_velocity.is_equal_approx(velocity), context + " resumes with saved movement")
	touch.pressed = false
	root.push_input(touch, true)
	await _ticks(10)
	_check(is_zero_approx(game.controls.throttle) and score._drive.playing and not score._drive.stream_paused, context + " resumes playback and awaits a fresh pedal press")
	print("%s  time=%.3f s  distance=%.2f m  speed=%.2f km/h" % [context, elapsed, distance, velocity.length() * 3.6])


func _background() -> void:
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)


func _foreground() -> void:
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
