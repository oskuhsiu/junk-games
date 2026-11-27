extends "res://tests/port_alder_terrain_smoke.gd"

const Ridge = preload("res://scripts/alder_ridge.gd")

var records := OS.get_temp_dir().path_join("destination-trial-%d.cfg" % OS.get_process_id())
var race_section := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--records="):
			records = arg.trim_prefix("--records=")
	var seed_records := ConfigFile.new()
	seed_records.set_value(race_section, "best_lap_seconds", 91.5)
	seed_records.set_value("paint", "rally_pickup_v1", 2)
	_check(seed_records.save(records) == OK, "seed existing Garage and circuit records")
	await _load_game()
	await _ascent()
	Driver.release()
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("Destination trials: %d failures" % failures)
	quit(int(failures > 0))


func _load_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = records
	root.add_child(game)
	await _frames(2)


func _press(page: Control, caption: String) -> void:
	for node in page.find_children("*", "Button", true, false):
		if node.text == caption and node.is_visible_in_tree() and not node.disabled:
			node.pressed.emit()
			return
	_check(false, "missing visible button " + caption)


func _launch(caption: String) -> void:
	game.hud._free_drive_button.pressed.emit()
	_press(game.hud._pages["free_drive_select"], caption)
	await _frames(190)
	_check(game.running and game.car.grounded and game.lap_time > 0.0, "pickup starts from Garage after countdown")


func _ascent() -> void:
	route = "Ridge Ascent"
	await _launch("RIDGE ASCENT")
	if not await _follow(Ridge.ROCK_CUT.slice(1) + Ridge.TURNOUT.slice(1), 4.0):
		return
	await _hold()
	_check(game.destination_trial.stage == 0 and game.running, "gravel shortcut and an early stop cannot finish")
	var reverse_path := Ridge.PAVED.duplicate()
	reverse_path.reverse()
	if not await _follow([Vector2(-26, 401), Vector2(-36, 401)] + reverse_path, 4.5):
		return
	_check(game.destination_trial.stage == 0, "reverse crossing the first gate cannot advance")
	var elapsed := game.lap_time
	game.hud.pause_requested.emit()
	await _frames(90)
	_check(game.lap_time == elapsed, "pause freezes the timer")
	_press(game.hud._pages["pause"], "RESTART")
	Driver.release()
	await _frames(190)
	_check(_point().distance_to(Ridge.FORK) < 1.0, "retry starts at the paved fork")
	if not await _follow(Ridge.PAVED.slice(1), 5.0):
		return
	_check(game.destination_trial.stage == 3, "real hairpin drive crossed all three gates")
	await _verify_finish(Ridge.TURNOUT[-1])
	if not game.finished:
		return
	var section := game._destination_section()
	var best := game.best_lap
	_check(game.destination_trial.sector_times.size() == 3, "three sectors shown at the summit")
	_check(absf(best - game.destination_trial.sector_times.reduce(func(a: float, b: float) -> float: return a + b, 0.0)) < 0.001, "three sector times add to total")
	_press(game.hud._pages["result"], "EXPLORE MAP")
	await _frames(20)
	_check(game.destination_trial == null and game.free_drive and game.running, "result returns to original Port Alder exploration")
	await _relaunch(section, best, "RIDGE ASCENT")
	game.car.position.y = -10
	await _frames(3)
	_check(game.finished and not game.running and game.best_lap == best, "fall ends the attempt without replacing best")
	_press(game.hud._pages["result"], "RETRY")
	await _frames(190)
	game.car.free_drive_impact.emit(game.track.find_children("*", "StaticBody3D", true, false)[0], game.car.mass * 100.0, Vector3.RIGHT)
	await _frames(3)
	_check(game.finished and game.car.damage >= 1.0 and game.best_lap == best, "wreck ends the attempt without replacing best")


func _verify_finish(point: Vector2) -> void:
	var trial := game.destination_trial
	var edge := trial.bay * Vector3(0, 0, 5.5)
	if not await _drive(Vector2(edge.x, edge.z), 2.5, 0.6):
		return
	await _hold()
	_check(game.running and trial.hold == 0.0, "nose parked across the boundary cannot finish")
	if not await _drive(point, 2.6, 1.25):
		return
	Driver.release()
	Input.action_press("brake")
	var stable_ticks := 0
	for frame in 150:
		if not game.running:
			break
		if game.car.speed_kph < 2.0:
			stable_ticks += 1
		await physics_frame
	_check(game.finished and game.car.speed_kph < 2.0 and stable_ticks >= 59, "whole pickup parked below 2 km/h for one second")
	print("%s gates=%d best=%.3f bay_hold=%.3f stable_ticks=%d" % [route, trial.stage, game.best_lap, trial.hold, stable_ticks])
	Driver.release()


func _relaunch(section: String, best: float, caption: String) -> void:
	game.queue_free()
	await process_frame
	await _load_game()
	_check(game._record.get_value(section, "best_seconds", 0.0) == best and game.best_lap == 91.5 and game._paint_indices[0] == 2, "fresh game restores independent challenge, circuit and pickup records")
	await _launch(caption)
	_check(game.best_lap == best and game.destination_trial.stage == 0, "fresh challenge loads its best and zero gates")
