extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")
const Practice = preload("res://scripts/signal_practice.gd")

var game: RacingGame
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute("res://build")
	game.record_path = "res://build/signal-crossing-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	for vehicle in RacingGame.VEHICLE_IDS.size():
		if RacingGame.VEHICLE_IDS[game.vehicle_index] == "city_hatch":
			break
		game.hud.vehicle_requested.emit()
	for event in 24:
		if game.trial is Practice:
			break
		game.hud.event_requested.emit()
	_check(game.trial is Practice, "City Hatch Garage offers Signal Crossing")
	game.hud.start_requested.emit()
	var run := game.trial as Practice
	var previous := 0
	var cycles := 0
	var phases := [0, 0, 0]
	var shown := 0
	var last_x := -INF
	var cross_id := run.cross_car.get_instance_id()
	var travel_ok := true
	for frame in 7210:
		await physics_frame
		phases[run.phase] += 1
		if run.phase == 2:
			if previous != 2:
				shown += 1
				last_x = -INF
			travel_ok = travel_ok and run.cross_car.visible and run.cross_car.position.x >= last_x
			last_x = run.cross_car.position.x
		else:
			travel_ok = travel_ok and not run.cross_car.visible
		if run.phase == 0 and previous == 2:
			cycles += 1
			travel_ok = travel_ok and last_x > Practice.CENTER.x + Practice.HALF.x
		previous = run.phase
		if cycles == 10:
			break
	_check(cycles == 10 and shown == 10 and travel_ok, "Cross car traverses and exits ten complete cycles")
	_check(abs(phases[0] - 3600) <= 2 and abs(phases[1] - 1200) <= 2 and abs(phases[2] - 2400) <= 2, "Green 6, amber 2, red 4 seconds")
	_check(cross_id == run.cross_car.get_instance_id() and run.find_children("CrossTraffic*", "", false, false).size() == 1 and run.cross_car.find_children("*", "CollisionObject3D", true, false).is_empty(), "One non-contact traffic car")
	_check(not game.finished and run.stage == 0, "Waiting before the line is legal")
	for frame in 490:
		await physics_frame
	game.hud.pause_requested.emit()
	var time := run.phase_time
	var frozen := run.cross_car.position
	for frame in 20:
		await physics_frame
	_check(run.phase_time == time and run.cross_car.position == frozen, "Pause freezes red phase and traffic")
	game.hud.start_requested.emit()
	await _cross()
	_check(game.finished and not run.completed and run.measurements.crossed_on == "Red", "Red crossing invalid at opposite box")
	game.hud.restart_requested.emit()
	run = game.trial
	_check(run.phase_time == 0 and run.phase == 0 and not run.cross_car.visible, "Retry restores initial green")
	var backwards := run.spawn.rotated_local(Vector3.UP, PI)
	game.car.reset_to(backwards)
	Input.action_press("reverse", 0.75)
	for frame in 360:
		await physics_frame
		if game.car.position.z < Practice.CENTER.z - 2.0:
			break
	Input.action_release("reverse")
	_check(game.car.reverse_gear and game.car.position.z < Practice.CENTER.z and run.stage == 0, "Reversing across the stop line cannot complete it")
	game.hud.restart_requested.emit()
	run = game.trial
	await _cross()
	_check(game.finished and run.completed and run.measurements.crossed_on == "Green", "Green crossing and parked finish are valid")
	_check(game._record.get_sections() == PackedStringArray([run.record_section]) and game.completed_laps == 0, "Only practice result saved")
	print("Signal Crossing cycles=", cycles, " frames=", phases, " green=", run.completed, " failures=", failures)
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	quit(0 if failures == 0 else 1)


func _cross() -> void:
	for frame in 800:
		if game.finished:
			break
		var remaining := game.car.position.z - (Practice.CENTER.z + Practice.FINISH_Z)
		var pace := minf(7, sqrt(maxf(0, remaining - 0.2) * 8))
		if remaining < 1:
			pace = 0
		var speed := game.car.speed_kph / 3.6
		Input.action_press("accelerate", clampf((pace - speed) * 0.8 + 0.07, 0, 1) if pace > 0 else 0.0)
		Input.action_press("brake", 1.0 if pace == 0 else clampf((speed - pace) * 0.6, 0, 1))
		await physics_frame
	Driver.release()
	print("Signal run ", game.trial.measurements, " at ", game.car.position - Practice.CENTER, " failure=", game.trial.failure)
