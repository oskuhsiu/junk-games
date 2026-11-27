extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const Arena = preload("res://scripts/flag_arena.gd")

var game: RacingGame
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute("res://build")
	game.record_path = "res://build/flag-arena-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	game.hud.vehicle_requested.emit()
	for event in 20:
		if game.trial is Arena:
			break
		game.hud.event_requested.emit()
	_check(game.trial is Arena, "Comet Garage opens Flag Return")
	game.hud.start_requested.emit()
	game.hud.work_requested.emit()
	var arena := game.trial as Arena
	_check(arena.stage == 0 and not game.finished, "Empty car cannot deliver from base")
	for frame in 5410:
		if game.finished:
			break
		await physics_frame
	_check(game.finished and not arena.completed and arena.failure.contains("expired"), "90 seconds expires without scoring")
	game.hud.restart_requested.emit()
	arena = game.trial
	_check(arena.stage == 0 and arena.remaining == 90 and game.car.transform.is_equal_approx(arena.spawn), "Retry restores car, flag and clock")
	await _drive(Vector3(-15, 0, -13), true)
	_check(arena.stage == 1 and arena._pennant.position.distance_to(game.car.position) < 2, "Slow pickup mounts the flag on the car")
	await _drive(Vector3(15, 0, 0), false)
	await _drive(Vector3(15, 0, 12), false)
	await _drive(Vector3(-15, 0, 12), true)
	game.hud.work_requested.emit()
	_check(not arena.completed and arena.stage == 1, "Skipping Gate 1 then returning home cannot deliver")
	game.hud.restart_requested.emit()
	arena = game.trial
	await _drive(Vector3(-15, 0, -13), true)
	await _drive(Vector3(10, 0, -12), false)
	_check(arena.stage == 2, "First marked gate crossed carrying flag")
	await _drive(Vector3(15, 0, 12), false)
	_check(arena.stage == 3, "Second marked gate crossed carrying flag")
	game.hud.work_requested.emit()
	_check(not arena.completed and game.hud._work_button.visible, "Outside base cannot deliver")
	await _drive(Vector3(-15, 0, 12), true)
	_check(arena.stage == 3 and not arena.completed, "Stopping at base awaits delivery")
	game.hud._work_button.pressed.emit()
	await physics_frame
	await physics_frame
	_check(game.finished and arena.completed and arena.remaining > 0 and arena.summary.contains("remaining"), "Delivery reports success and time remaining")
	_check(game._record.get_sections() == PackedStringArray([arena.record_section]) and game.completed_laps == 0, "Arena results isolated from races")
	print("Flag Return passed=", arena.completed, " remaining=", arena.remaining, " failures=", failures)
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	quit(0 if failures == 0 else 1)


func _drive(offset: Vector3, park: bool) -> void:
	var target := Arena.CENTER + offset
	for tick in 1200:
		var car := game.car
		var displacement := (target - car.position).slide(Vector3.UP)
		var distance := displacement.length()
		if game.finished or (distance < (1.8 if park else 2.5) and (not park or car.speed_kph < 1)):
			break
		var steering := clampf(car.to_local(target).x / maxf(distance, 1.0) * 3.0, -1, 1)
		var speed := car.speed_kph / 3.6
		var pace := minf(5.0, sqrt(maxf(distance - 0.8, 0) * 7)) if park else 5.0
		if park and distance < 1.6:
			pace = 0
		Input.action_press("steer_right", maxf(steering, 0))
		Input.action_press("steer_left", maxf(-steering, 0))
		Input.action_press("accelerate", clampf((pace - speed) * 0.8 + 0.045, 0, 1) if pace > 0 else 0.0)
		Input.action_press("brake", 1.0 if pace == 0 else clampf((speed - pace) * 0.6, 0, 1))
		await physics_frame
	Driver.release()
	print("Flag waypoint ", offset, " finish ", game.car.position - Arena.CENTER, " stage=", game.trial.stage, " kph=", game.car.speed_kph)
