extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute("res://build")
	game.record_path = "res://build/pier-jump-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	for event in 16:
		if game.trial != null and game.trial.title == "Pier Jump":
			break
		game.hud.event_requested.emit()
	_check(game.trial.title == "Pier Jump", "Pickup garage offers Pier Jump")
	var start := game.trial.spawn
	game.hud.start_requested.emit()
	for run: Array in [[20, "short"], [30, "stop"], [30, "stop"], [40, "stop"], [30, "bypass"], [30, "overrun"]]:
		await _drive(run[0], run[1])
		_check(game.finished, "A jump ends with a result")
		var trial := game.trial
		var result := trial.measurements
		if run[1] == "bypass":
			_check(not trial.completed and not result.has("takeoff_m"), "Driving around the ramp cannot score")
		else:
			_check(absf(result.entry_kph - float(run[0])) < 0.2, "Measured approach speed")
			_check(result.first_landing_m > result.takeoff_m, "Support lost and regained beyond the ramp")
			if run[1] == "stop":
				_check(trial.completed and game.car.speed_kph < 1.0 and game.car.grounded, "First touchdown in the box followed by a settled stop")
			elif run[1] == "short":
				_check(trial.failure.contains("touchdown"), "First touchdown short of box fails")
			else:
				_check(trial.failure.contains("left"), "Rolling out after a valid landing fails")
		_check(game.completed_laps == 0 and game.splits.is_empty(), "No lap or splits")
		print("PIER ", run, " ", result, " passed=", trial.completed, " reason=", trial.failure)
		game.hud.restart_requested.emit()
		_check(game.trial.stage == 0 and game.car.transform.is_equal_approx(start), "Retry resets to the same grid")
	_check(game._record.get_sections() == PackedStringArray([game.trial.record_section]), "Only the road trial saved")
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	quit(0 if failures == 0 else 1)


func _drive(kph: int, style: String) -> void:
	var speed := kph / 3.6
	var paused := false
	var contacts: Array = []
	var previous_support := false
	for tick in 1000:
		var car := game.car
		var distance := game.track.progress_at(car.position)
		if distance > 40 and car.grounded != previous_support:
			contacts.append([snappedf(distance, 0.01), car.grounded])
		previous_support = car.grounded
		if game.finished:
			break
		if kph == 20 and game.trial.stage == 1 and not paused:
			paused = true
			game.hud.pause_requested.emit()
			var frozen := car.position
			for frame in 5:
				await physics_frame
			_check(game.trial.stage == 1 and car.position.is_equal_approx(frozen), "Pause retains approach stage and position")
			game.hud.start_requested.emit()
		var lane := 5.1 if style == "bypass" else 0.0
		var target := game.track.sample_transform(distance + 7).translated_local(Vector3(lane, 0, 0)).origin
		var steer := clampf(car.to_local(target).x * 0.35, -1, 1)
		Input.action_press("steer_right", maxf(0, steer))
		Input.action_press("steer_left", maxf(0, -steer))
		var current := car.speed_kph / 3.6
		var stop := game.trial.stage == 3 and style != "overrun"
		var power := clampf((speed - current) * 0.8 + (0.3 + speed * speed * 0.0063) / 10.5, 0, 1)
		Input.action_press("accelerate", 0.0 if stop else power)
		Input.action_press("brake", 1.0 if stop else clampf((current - speed) * 0.3, 0, 1))
		await physics_frame
	Driver.release()
	print("SUPPORT ", kph, " ", style, " ", contacts)
