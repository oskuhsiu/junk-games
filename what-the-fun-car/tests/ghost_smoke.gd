extends "res://tests/game_smoke.gd"

var _failures := 0


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	_open_game()
	await process_frame
	await process_frame
	for course in COURSE_KEYS.size():
		if course != game.course_index:
			await _touch(game.hud._course)
		_check(game.previous_lap == null, "Changing route clears the previous lap")
		while game.ghost_target != RacingGame.GhostTarget.OFF:
			await _touch(game.hud._ghost_button)
		var start := game.car.global_transform
		await _touch(game.hud._drive_button)
		_check(game._ghost_visual == null, "Comparison off starts without a ghost")
		var mid_pose := Transform3D.IDENTITY
		var end_pose := Transform3D.IDENTITY
		var last_pose := game.car.global_transform
		for frame in 10500:
			var pose := game.car.global_transform
			var time := game.lap_time
			if absf(time + 1.0 / 60.0 - 15.0) < 0.00001:
				mid_pose = pose
			CircuitDriver.drive(game, false)
			await physics_frame
			if game.finished:
				end_pose = last_pose.interpolate_with(pose, (game.lap_time - time) * 60.0)
				break
			last_pose = pose
		CircuitDriver.release()
		if not _check(game.finished and game.previous_lap != null, "Physical time trial finishes on " + COURSE_KEYS[course]):
			quit(1)
			return
		var trace := game.previous_lap
		var duration := game.lap_time
		_check(trace.route_id == COURSE_KEYS[course] and trace.vehicle_id == VEHICLE_KEYS[0] and trace.rules_id == EVENT_KEYS[0] and trace.physics_version > 0, "Route, vehicle, rules and physics identity")
		_check(trace.times[-1] == duration and trace.times[0] == 0.0 and trace.times.size() == ceili(duration * 20.0) + 1, "20 Hz and exact endpoints")
		for i in trace.times.size() - 1:
			if trace.times[i] != float(i) / 20.0:
				_check(false, "Uniform timestamp at sample %d" % i)
				break
		_check(_same_pose(trace.pose_at(0), start) and _same_pose(trace.pose_at(15), mid_pose) and _same_pose(trace.pose_at(duration), end_pose), "Recorded start, middle and interpolated finish match physical poses")
		print("MEASURE ", COURSE_KEYS[course], " seconds=", duration, " samples=", trace.times.size(), " finish_grid_distance=", end_pose.origin.distance_to(start.origin))
		game.hud.selection_requested.emit()
		await _touch(game.hud._ghost_button)
		await _touch(game.hud._garage_tune)
		_check(game.grip_tune and not game.hud._ghost_button.visible, "Grip tune hides the stock comparison")
		await _touch(game.hud._drive_button)
		_check(game.running and game._recording_lap == null and game._ghost_visual == null and game.previous_lap == trace, "Grip run neither records nor races the stock ghost")
		await _key(KEY_P)
		await _touch(game.hud._pause_garage)
		await _touch(game.hud._garage_tune)
		_check(not game.grip_tune and game.hud._ghost_button.visible, "Returning to stock restores comparison")
		await _touch(game.hud._drive_button)
		_check(game.ghost_target == RacingGame.GhostTarget.PREVIOUS and game._ghost_visual != null, "Previous-lap control enables playback")
		await _key(KEY_R)
		var ghost := game._ghost_visual
		_check(_same_pose(ghost.global_transform, trace.pose_at(game.lap_time)), "Mid-run Retry starts playback at grid time")
		_check(ghost.get_child_count() > 0 and ghost.find_children("*", "CollisionObject3D", true, false).is_empty() and game.race_participants().size() == 1, "Ghost has meshes and no physics or race participation")
		var ghost_material := (ghost.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		_check(ghost_material.albedo_color.a > 0.0 and ghost_material.albedo_color.a < 1.0, "Translucent ghost material")
		var moving_overlap := false
		for frame in 200:
			CircuitDriver.drive(game, false)
			await physics_frame
			if game.car.speed_kph > 10.0 and ghost.global_position.distance_to(game.car.global_position) < 2.0:
				moving_overlap = true
		_check(moving_overlap and not game.finished and game.splits.is_empty(), "Player accelerates through ghost without scoring")
		await _key(KEY_P)
		var paused_at := ghost.global_transform
		var paused_time := game.lap_time
		for frame in 12:
			await physics_frame
		_check(not game.running and game.lap_time == paused_time and ghost.global_transform == paused_at, "Pause freezes clock and ghost")
		await _touch(game.hud._resume_button)
		var saw_mid := false
		var saw_end := false
		for frame in 11000:
			CircuitDriver.drive(game, false, 0.80)
			await physics_frame
			if not saw_mid and game.lap_time >= 15.0:
				saw_mid = _same_pose(ghost.global_transform, trace.pose_at(game.lap_time))
			if game.lap_time >= duration:
				saw_end = _same_pose(ghost.global_transform, end_pose)
			if game.finished:
				break
		CircuitDriver.release()
		_check(saw_mid and saw_end, "Resumed ghost plays to the original finish")
		_check(game.finished and game.previous_lap != trace and game.previous_lap.times[-1] > duration and game.best_lap == duration and game.score_time == game.lap_time, "Slower valid lap becomes previous without changing best")
		if not game.finished:
			quit(1)
			return
		trace = game.previous_lap
		await _touch(game.hud._retry_button)
		_check(game.running and game._ghost_visual != null and game.lap_time < 0.1, "Result Retry starts new attempt with previous ghost")
		await _drive_through(game.track.track_length)
		_check(game.previous_lap == trace and not game.finished, "Finish crossing without checkpoints preserves previous")
		game.car.global_position.y = -10.0
		for frame in 4:
			await physics_frame
		_check(game.running and game.lap_time < 0.1 and game.previous_lap == trace, "Respawn preserves previous lap")
		await _key(KEY_P)
		await _touch(game.hud._pause_garage)
		await _touch(game.hud._ghost_button)
		_check(game.ghost_target == RacingGame.GhostTarget.BEST, "Best comparison follows previous")
		await _touch(game.hud._ghost_button)
		await _touch(game.hud._drive_button)
		_check(game.running and game._ghost_visual == null and game.previous_lap == trace, "Comparison off keeps the previous lap and starts normally")
		await _key(KEY_P)
		await _touch(game.hud._pause_garage)
	await _touch(game.hud._vehicle)
	_check(game.previous_lap == null, "Changing vehicle clears previous lap")
	await _touch(game.hud._garage_items)
	_check(not game.hud._ghost_button.visible, "Items exclude the comparison")
	await _touch(game.hud._garage_items)
	await _touch(game.hud._opponent_button)
	_check(not game.hud._ghost_button.visible, "Rivals exclude the comparison")
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("Ghost failures: ", _failures)
	quit(1 if _failures else 0)


func _same_pose(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin) < 0.002 and a.basis.is_equal_approx(b.basis)


func _touch(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = center
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _check(condition: bool, label: String) -> bool:
	if condition:
		print("PASS ", label)
	else:
		_failures += 1
		push_error("FAIL " + label)
	return condition
