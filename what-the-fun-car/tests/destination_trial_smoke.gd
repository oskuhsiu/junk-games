extends "res://tests/port_alder_terrain_smoke.gd"

const Backcountry = preload("res://scripts/backcountry_drive.gd")
const Ridge = preload("res://scripts/alder_ridge.gd")

var records: String
var race_section := "breakwater_bay_v1/rally_pickup_v1/time_trial_1lap_v1"


func _run() -> void:
	var evidence := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			evidence = arg.trim_prefix("--evidence=")
		elif arg.begins_with("--route="):
			selection = arg.trim_prefix("--route=")
	if not _check(selection in ["all", "ascent", "pine"], "requested destination trial exists"):
		quit(1)
		return
	records = (OS.get_temp_dir() if evidence.is_empty() else evidence).path_join("destination-trial-%d.cfg" % OS.get_process_id())
	var seed_records := ConfigFile.new()
	seed_records.set_value(race_section, "best_lap_seconds", 91.5)
	seed_records.set_value("paint", "rally_pickup_v1", 2)
	seed_records.set_value("destination_trial/offroad_pickup/alder_ridge_ascent_v1", "best_seconds", 63.2)
	_check(seed_records.save(records) == OK, "seed existing Garage and circuit records")
	await _load_game()
	if selection != "pine":
		await _ascent()
	if selection != "ascent":
		game.queue_free()
		await process_frame
		await _load_game()
		await _pine()
	Driver.release()
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	if evidence.is_empty():
		DirAccess.remove_absolute(records)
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
	_check(game.finished and not game.running and is_equal_approx(game.best_lap, best), "fall ends the attempt without replacing best")
	_press(game.hud._pages["result"], "RETRY")
	await _frames(190)
	game.car.free_drive_impact.emit(game.track.find_children("*", "StaticBody3D", true, false)[0], game.car.mass * 100.0, Vector3.RIGHT)
	await _frames(3)
	_check(game.finished and game.car.damage >= 1.0 and is_equal_approx(game.best_lap, best), "wreck ends the attempt without replacing best")
	_press(game.hud._pages["result"], "EXPLORE MAP")
	game.hud.pause_requested.emit()
	_press(game.hud._pages["pause"], "GARAGE")
	for step in posmod(game.vehicle_index - ArcadeCar.OFFROAD_PICKUP, RacingGame.VEHICLE_IDS.size()):
		game.hud.vehicle_previous_requested.emit()
	await _launch("RIDGE ASCENT")
	_check(game.vehicle_index == ArcadeCar.OFFROAD_PICKUP and is_equal_approx(game.best_lap, 63.2), "other pickup retains its own versioned route record")


func _pine() -> void:
	route = "Pine Meadow"
	await _launch("MEADOW RUN")
	var trial := game.destination_trial
	var first := trial.gates[0]
	var bypass := first * Vector3(-8, 0, 0)
	var far := first * Vector3(-8, 0, -10)
	if not await _follow([Vector2(bypass.x, bypass.z), Vector2(far.x, far.z)], 4.5):
		return
	_check(trial.stage == 0, "bypassing the first gate cannot advance")
	var fourth := trial.gates[3]
	var fourth_exit := fourth * Vector3(0, 0, -7)
	if not await _follow(Backcountry.PINE_MEADOW.slice(2, 7) + [Vector2(fourth.origin.x, fourth.origin.z), Vector2(fourth_exit.x, fourth_exit.z)], 6.5):
		return
	_check(trial.stage == 0, "driving through the fourth gate first cannot advance")
	var return_path := Backcountry.PINE_MEADOW.slice(2, 7)
	return_path.reverse()
	if not await _follow([Backcountry.PINE_MEADOW[8], Vector2(222,-151), Backcountry.PINE_MEADOW[7]] + return_path, 5.5):
		return
	var behind := first * Vector3(0, 0, 12)
	if not await _follow([Vector2(first.origin.x, first.origin.z), Vector2(behind.x, behind.z)], 5.0):
		return
	_check(trial.stage == 0, "travelling backwards through the gate cannot advance")
	Driver.release()
	Input.action_press("reverse")
	var backed := Vector3.ZERO
	for tick in 420:
		await physics_frame
		backed = first.affine_inverse() * game.car.global_position
		if backed.z < -2.0:
			break
	Input.action_release("reverse")
	_check(backed.z < -2.0 and absf(backed.x) < 4.3 and game.car.reverse_gear and trial.stage == 0, "reversing the pickup through the opening cannot collect a gate")
	if not await _drive(Vector2(behind.x, behind.z), 3.0):
		return
	var approach := first * Vector3(9, 0, 22)
	var lineup := first * Vector3(0, 0, 26)
	if not await _follow([Vector2(approach.x, approach.z), Vector2(lineup.x, lineup.z), Vector2(first.origin.x, first.origin.z)], 4.0):
		return
	for i in trial.gates.size():
		var gate := trial.gates[i]
		_check(absf(gate.origin.y - game.track.ground_height(Vector2(gate.origin.x, gate.origin.z))) < 0.01, "gate follows terrain")
		var target := gate * Vector3(0, 0, -7)
		if not await _drive(Vector2(target.x, target.z), 5.5):
			return
		_check(trial.stage == i + 1, "normal inputs credit ordered gate %d" % (i + 1))
		_check(game.hud._map.stamp_position.distance_to(Vector2(trial.target().x, trial.target().z)) < 0.1, "minimap follows only the next target")
		if i == 0:
			var elapsed := game.lap_time
			game.hud.pause_requested.emit()
			await _frames(75)
			_check(game.lap_time == elapsed and trial.stage == 1, "pause preserves elapsed and first gate")
			_press(game.hud._pages["pause"], "RESUME")
		if i < 3:
			var next_gate := trial.gates[i + 1]
			if not await _follow([Backcountry.PINE_MEADOW[(i + 1) * 2], Vector2(next_gate.origin.x, next_gate.origin.z)], 6.5):
				return
	_check(not game._record.has_section(game._destination_section()), "last gate alone cannot write the first record")
	await _verify_finish(Backcountry.PINE_MEADOW[-1])
	if not game.finished:
		return
	var best := game.best_lap
	var section := game._destination_section()
	_check(game.hud._result_splits[0].text == "4 / 4 GATES", "orienteering results display completed gates")
	_press(game.hud._pages["result"], "RETRY")
	await _frames(190)
	_check(_point().distance_to(Backcountry.PINE_MEADOW[0]) < 1.0 and game.destination_trial.stage == 0, "retry returns to first checkpoint")
	var exit := first * Vector3(0, 0, -8)
	if not await _follow([Vector2(first.origin.x, first.origin.z), Vector2(exit.x, exit.z)], 5.0):
		return
	_check(game.destination_trial.stage == 1, "retake advances first gate")
	game.hud.pause_requested.emit()
	_press(game.hud._pages["pause"], "CHANGE MAP")
	_press(game.hud._pages["free_drive_select"], "COPPER BASIN")
	await _frames(35)
	_check(game.destination_trial == null and game.running and _point().distance_to(Backcountry.COPPER_SPAWN) < 1.5, "switching maps discards the attempt and starts exploration")
	await _relaunch(section, best, "MEADOW RUN")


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
	_check(is_equal_approx(float(game._record.get_value(section, "best_seconds", 0.0)), best) and game._record.get_value(race_section, "best_lap_seconds") == 91.5 and game._paint_indices[0] == 2, "fresh game restores independent challenge, circuit and pickup records")
	await _launch(caption)
	_check(is_equal_approx(game.best_lap, best) and game.destination_trial.stage == 0, "fresh challenge loads its best and zero gates")
