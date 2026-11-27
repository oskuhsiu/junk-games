extends "res://tests/ghost_smoke.gd"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		record_path = args[0]
	if not args.has("--reload"):
		var old := ConfigFile.new()
		old.set_value(_section(0, 0, 0), "best_lap_seconds", 999.0)
		old.set_value(_section(0, 0, 0), "sector_seconds", [320.0, 339.0, 340.0])
		old.save(record_path)
	_open_game()
	await process_frame
	if not args.has("--reload"):
		_check(game.best_lap == 999.0 and game.best_trace == null, "Legacy record without trace loads")
		for course in 2:
			for vehicle in 2:
				_select(course, vehicle, 0)
				await _finish(1.0)
				if not _check(game.finished and game.best_trace != null, "Record physical lap %d / %d" % [course, vehicle]):
					quit(1)
					return
				var fast := game.previous_lap
				var path := game._best_trace_path()
				var saved := FileAccess.get_sha256(path)
				game.hud.selection_requested.emit()
				if course == 0 and vehicle == 0:
					await _finish(0.8)
					_check(game.finished and game.previous_lap.times[-1] > fast.times[-1] and FileAccess.get_sha256(path) == saved, "Slow lap updates previous and preserves fast file")
					game.hud.selection_requested.emit()
				var reloaded := game.best_trace
				if not _check(reloaded != null and reloaded.times == fast.times, "Reloaded timestamps match recorded lap"):
					quit(1)
					return
				for time: float in [0.0, fast.times[-1] / 2.0, fast.times[-1]]:
					_check(_same_pose(reloaded.pose_at(time), fast.pose_at(time)), "Round-trip pose at %.3f" % time)
		game.queue_free()
		await process_frame
		_open_game()
		await process_frame
	_check(game.previous_lap == null, "New session starts without a previous lap")
	for course in 2:
		for vehicle in 2:
			_select(course, vehicle, 0)
			while game.ghost_target != RacingGame.GhostTarget.BEST:
				await _touch(game.hud._ghost_button)
			var trace := game.best_trace
			if not _check(trace != null and trace.route_id == COURSE_KEYS[course] and trace.vehicle_id == VEHICLE_KEYS[vehicle] and absf(trace.times[-1] - game.best_lap) < 0.0000001, "Correct course and car after relaunch"):
				quit(1)
				return
			await _touch(game.hud._drive_button)
			_check(game._ghost_visual != null and _same_pose(game._ghost_visual.global_transform, trace.pose_at(game.lap_time)), "Best ghost starts at saved pose")
			if course == 0 and vehicle == 0:
				for tick in ceili(trace.times[-1] * 60.0) + 2:
					await physics_frame
				_check(_same_pose(game._ghost_visual.global_transform, trace.pose_at(trace.times[-1])), "Best ghost stops at saved finish")
			game.hud.pause_requested.emit()
			game.hud.selection_requested.emit()
	var path := game._best_trace_path()
	var original := FileAccess.get_file_as_string(path)
	var sectors: Array = game._record.get_value(game._record_section(), "sector_seconds")
	var duration := game.best_lap
	for field: String in ["missing", "corrupt", "format_version", "physics_version", "route", "vehicle", "rules", "lap_seconds", "time", "rotation", "position"]:
		if field == "missing":
			DirAccess.remove_absolute(path)
		else:
			var data: Dictionary = JSON.parse_string(original)
			var contents := "{"
			if field != "corrupt":
				if field in ["time", "rotation", "position"]:
					data.samples[1][field] = 0
				else:
					data[field] = "wrong"
				contents = JSON.stringify(data, "", false, true)
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(contents)
			file.close()
		game.hud.selection_requested.emit()
		_check(game.best_trace == null and "UNAVAILABLE" in game.hud._ghost_button.text and game.best_lap == duration and game._record.get_value(game._record_section(), "sector_seconds") == sectors, "Unavailable ghost preserves time and sectors: " + field)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(original)
	file.close()
	game.queue_free()
	await process_frame
	print("Best ghost failures: ", _failures)
	quit(1 if _failures else 0)


func _finish(pace: float) -> void:
	game.hud.start_requested.emit()
	for frame in 12000:
		CircuitDriver.drive(game, false, pace)
		await physics_frame
		if game.finished:
			break
	CircuitDriver.release()
