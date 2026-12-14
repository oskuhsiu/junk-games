extends SceneTree

var game: RacingGame
var record_path: String
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("foreground")
	record_path = storage.get_current_dir().path_join("record.cfg")
	_open_game()
	await process_frame
	_background()
	_foreground()
	_check(game.hud._overlay_kind == "start" and not game.running, "Background and return leave the Garage open")
	game.hud.paint_requested.emit()
	var paint := game.car._paint_color
	var saved := FileAccess.get_sha256(record_path)
	game.hud.destination_trial_requested.emit()
	await _ticks(220)
	_check(game.running and game.destination_trial != null and game.lap_time > 0.0, "Ridge Ascent starts after countdown")
	await _pause_while_holding_go("Ridge Ascent")
	await _pause_while_holding_go("Ridge Ascent again")
	_check(FileAccess.get_sha256(record_path) == saved, "Suspending a challenge preserves the Garage record")
	game.car.damage = 1.0
	await _ticks(2)
	_check(game.finished and not game.running, "The resumed challenge reaches its result")
	_background()
	_foreground()
	_check(game.hud._overlay_kind == "result" and FileAccess.get_sha256(record_path) == saved,
		"Backgrounding the result leaves the saved record intact")
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	_check(game.car._paint_color == paint, "A new game restores the Garage paint")
	game.hud._drive_button.pressed.emit()
	await _ticks(45)
	await _pause_while_holding_go("Port Alder")
	await _pause_while_holding_go("Port Alder again")
	_check(FileAccess.get_sha256(record_path) == saved, "Backgrounding Free Drive leaves Garage paint intact")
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
	var trial := game.destination_trial
	var stage := trial.stage if trial != null else 0
	var distance := game.distance_driven
	var score := game.audio.score
	_check(game.controls.throttle > 0.0 and velocity.length() > 1.0 and score._drive.playing, context + " has throttle, vehicle motion and music before leaving")
	_background()
	await _ticks(12)
	_foreground()
	await _ticks(15)
	_check(not game.running and game.hud._overlay_kind == "pause", context + " waits at Pause after focus and resume notifications")
	_check(game.car.global_transform.is_equal_approx(pose) and game._paused_velocity.is_equal_approx(velocity), context + " preserves pose and velocity")
	_check(game.lap_time == elapsed and (trial == null or trial.stage == stage) and game.distance_driven == distance, context + " freezes time, gate progress and distance")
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
