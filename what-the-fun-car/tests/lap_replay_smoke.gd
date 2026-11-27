extends "res://tests/best_ghost_smoke.gd"


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	_open_game()
	await process_frame
	await _finish(1.0)
	if not _check(game.finished and game.best_trace != null, "Finished fast lap"):
		quit(1)
		return
	var fast := game.best_trace
	var path := game._best_trace_path()
	game.hud.selection_requested.emit()
	await _finish(0.8)
	if not _check(game.finished and game.lap_time > fast.times[-1], "Slow result with faster personal best"):
		quit(1)
		return
	var splits := game.splits.duplicate()
	var elapsed := game.lap_time
	var score_text := game.hud._result_time.text
	var car_at_finish := game.car.global_transform
	var record_hash := FileAccess.get_sha256(record_path)
	var trace_hash := FileAccess.get_sha256(path)
	for visit in 2:
		await _touch(game.hud._replay_button)
		_check(game._replay_subject != null and game.hud._overlay_kind == "replay", "Enter best-lap replay")
		for frame in 15:
			await process_frame
		await _touch(game.hud._replay_pause)
		var paused_at := game._replay_time
		await process_frame
		_check(paused_at > 0 and game._replay_time == paused_at, "Transport plays then pauses")
		for fraction: float in [0.0, 0.5, 1.2]:
			await _scrub(fraction)
			var expected := minf(fraction, 1.0) * fast.times[-1]
			_check(absf(game._replay_time - expected) < 0.0001 and _same_pose(game._replay_subject.global_transform, fast.pose_at(expected)), "Time and vehicle pose at scrub fraction %.1f" % fraction)
			_check(game.camera.is_position_in_frustum(game._replay_subject.global_position), "Chase camera frames vehicle")
		await process_frame
		_check(game._replay_time == fast.times[-1] and not game._replay_playing, "Dragging beyond the finish holds the final frame")
		await _touch(game.hud._replay_back)
		_check(game.hud._overlay_kind == "result" and game.finished and game._replay_subject == null and game.hud._result_time.text == score_text and game.car.global_transform.is_equal_approx(car_at_finish), "Original result restored on visit %d" % visit)
		_check(game.lap_time == elapsed and game.splits == splits and game.best_lap == fast.times[-1] and FileAccess.get_sha256(record_path) == record_hash and FileAccess.get_sha256(path) == trace_hash, "Replay leaves split times, best and files unchanged")
	var original := FileAccess.get_file_as_string(path)
	for fault: String in ["missing", "corrupt", "version"]:
		match fault:
			"missing":
				DirAccess.remove_absolute(path)
			"corrupt", "version":
				var invalid := JSON.parse_string(original) as Dictionary
				invalid.physics_version = 99
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_string("{" if fault == "corrupt" else JSON.stringify(invalid))
				file.close()
		if fault == "missing":
			await _touch(game.hud._replay_button)
		else:
			game._show_result(false)
		_check(game.hud._overlay_kind == "result" and game.hud._replay_button.disabled and "UNAVAILABLE" in game.hud._replay_button.text, "Result keeps replay unavailable: " + fault)
	await _touch(game.hud._retry_button)
	_check(game.running and game.lap_time < 0.1 and game.car.global_position.distance_to(game.track.get_spawn_transform().origin) < 0.15, "Retry starts from the official grid")
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("Replay failures: ", _failures)
	quit(1 if _failures else 0)


func _scrub(fraction: float) -> void:
	var slider := game.hud._replay_slider
	var transform := slider.get_global_transform_with_canvas()
	var at := Vector2(slider.size.x * 0.25, slider.size.y * 0.5)
	var to := Vector2(slider.size.x * fraction, at.y)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = transform * at
	root.push_input(touch, true)
	await process_frame
	var drag := InputEventScreenDrag.new()
	drag.position = transform * to
	root.push_input(drag, true)
	await process_frame
	touch = InputEventScreenTouch.new()
	touch.pressed = false
	touch.position = transform * to
	root.push_input(touch, true)
	await process_frame
