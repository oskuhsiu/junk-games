extends SceneTree

const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(passed: bool, detail: String) -> void:
	if passed:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)


func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("opponent-smoke-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	check(game.race_participants().size() == 1, "Solo grid by default")
	for index in 3:
		game.hud._opponent_button.pressed.emit()
	check(game.race_participants().size() == 4 and game.opponents.all(func(r): return r.freeze), "Four racers wait on grid")
	game.hud._drive_button.pressed.emit()
	for frame in 85:
		await physics_frame
	var rival := game.opponents[0]
	var before := rival.position
	var velocity := rival.linear_velocity
	game.hud.pause_requested.emit()
	for frame in 30:
		await physics_frame
	check(rival.position.is_equal_approx(before) and rival.freeze and game.car.freeze, "Pause holds the field")
	game.hud.pause_requested.emit()
	check(not rival.freeze and rival.linear_velocity.is_equal_approx(velocity), "Resume restores rival velocity")
	game.hud.restart_requested.emit()
	check(game.opponents[0] != rival and game.opponents[0].checkpoint == 0 and not game.opponents[0].freeze, "Retry rebuilds the field")
	var club_time := await drive_race()
	game.hud.selection_requested.emit()
	game.hud._pace_button.pressed.emit()
	game.hud._drive_button.pressed.emit()
	var expert_time := await drive_race()
	check(expert_time < club_time, "Breakwater Bay leader at club %.2f s, expert %.2f s" % [club_time, expert_time])
	game.hud.selection_requested.emit()
	game.hud.course_requested.emit()
	game.hud._drive_button.pressed.emit()
	await drive_race()
	game.hud.selection_requested.emit()
	game.hud.course_requested.emit()
	game.hud._opponent_button.pressed.emit()
	game.hud._opponent_button.pressed.emit()
	game.hud._drive_button.pressed.emit()
	await recover_from_barrier()
	await pass_obstacle()
	await collide_with_player()
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	await three_lap_races()
	var save_path := game.record_path
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(save_path)
	OS.delay_msec(200)
	quit(1 if failures > 0 else 0)


func drive_race() -> float:
	var corner_braking := false
	var previous_speed := 0.0
	for frame in 12000:
		if not game.finished:
			Driver.drive(game, false, 0.95)
		await physics_frame
		var cpu := game.opponents[0]
		if previous_speed > cpu.speed_kph and cpu._brake > 0.06 and absf(cpu._steering) > 0.15:
			corner_braking = true
		previous_speed = cpu.speed_kph
		if game.finished and game.opponents.all(func(r): return r.finish_time >= 0.0):
			break
	Driver.release()
	var rows := game.race_standings()
	check(game.finished and rows.all(func(r): return r.finish_time > 0.0 and r.checkpoint == 4), "Ordered lap times %s" % [rows.map(func(r): return [r.name, snappedf(r.finish_time, 0.01)])])
	check(corner_braking, "Opponent slows under braking while turning")
	var player_place := rows.find_custom(func(r): return r.car == game.car) + 1
	check(game.hud._place.text == "P%d / 4" % player_place and game.hud._result_stamps.text == "PLACE   P%d / 4" % player_place, "HUD and results show place %d" % player_place)
	return minf(game.opponents[0].finish_time, minf(game.opponents[1].finish_time, game.opponents[2].finish_time))


func three_lap_races() -> void:
	while game.event_index != RacingGame.THREE_LAP:
		game.hud.event_requested.emit()
	for course in 2:
		if game.course_index != course:
			game.hud.course_requested.emit()
		var count := 3 if course == 1 else 0
		while game.opponent_count != count:
			game.hud._opponent_button.pressed.emit()
		game.hud.start_requested.emit()
		var previous := 0
		var lap_lead := false
		for frame in 33000:
			if not game.finished:
				Driver.drive(game, false, 0.95)
			await physics_frame
			if game.completed_laps != previous:
				previous = game.completed_laps
				if previous < 3:
					check(game.running and game.hud._lap.text == "LAP %d / 3" % (previous + 1), "Valid crossing advances to lap %d" % (previous + 1))
				if previous == 1:
					Driver.release()
					game.hud.pause_requested.emit()
					var paused_time := game.lap_time
					for tick in 20:
						await physics_frame
					check(game.lap_time == paused_time and game.opponents.all(func(r): return r.freeze), "Second-lap pause holds time and field")
					game.hud.pause_requested.emit()
			if count > 0 and not lap_lead and frame % 10 == 0:
				var rows := game.race_standings()
				if rows[0].completed_laps > rows.back().completed_laps and rows[0].progress < rows.back().progress:
					lap_lead = true
			if game.finished and game.opponents.all(func(r): return r.finish_time >= 0.0):
				break
		Driver.release()
		check(game.completed_laps == 3 and game.finished and game.opponents.all(func(r): return r.completed_laps == 3 and r.finish_time > 0.0), "All %d racers finished three laps on %s" % [1 + count, RacingGame.COURSE_NAMES[course]])
		check(count == 0 or lap_lead, "Completed lap leads higher within-lap progress")
		check(game.splits.size() == 3 and is_equal_approx(game.splits.reduce(func(a, b): return a + b, 0.0), game.lap_time), "Three laps sum to %.3f seconds: %s" % [game.lap_time, game.splits])
		for index in game.splits.size():
			check(game.hud._result_splits[index].text == "LAP %d     %s" % [index + 1, game.hud.format_time(game.splits[index])], "Lap %d result keeps its time" % (index + 1))
		var place := game.race_standings().find_custom(func(row): return row.car == game.car) + 1
		check(game.hud._result_time.text == game.hud.format_time(game.lap_time) and game.hud._result_stamps.text == "PLACE   P%d / %d" % [place, 1 + count], "Total and finishing place %d/%d" % [place, 1 + count])
		game.hud.selection_requested.emit()


func recover_from_barrier() -> void:
	var rival := game.opponents[0]
	var section := game.track.sample_transform(68.0)
	var pose := section.translated_local(Vector3(7.1, 0.76, 0))
	pose.basis = Basis.looking_at(section.basis.x, Vector3.UP)
	rival.reset_to(pose)
	var touched := false
	var reverse_speed := 0.0
	for frame in 1200:
		await physics_frame
		touched = touched or rival.get_colliding_bodies().any(func(b): return b.get_parent().name == "ContinuousBarriers")
		if rival.reverse_gear:
			reverse_speed = maxf(reverse_speed, rival.linear_velocity.dot(rival.global_basis.z))
		if reverse_speed > 0.5 and rival.progress > 105.0:
			break
	check(touched and reverse_speed > 0.5 and rival.progress > 105.0, "Barrier contact, reverse %.2f m/s, recovered at %.2f m" % [reverse_speed, rival.progress])


func pass_obstacle() -> void:
	game.hud.restart_requested.emit()
	var rival := game.opponents[0]
	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.8, 2.0)
	shape.shape = box
	obstacle.add_child(shape)
	game.track.add_child(obstacle)
	obstacle.global_transform = game.track.sample_transform(50).translated_local(Vector3(rival.lane, 0.9, 0))
	var detected := false
	var contacted := false
	var nearest := INF
	for frame in 1080:
		await physics_frame
		if rival.progress > 20.0 and rival.progress < 50.0:
			detected = detected or rival._avoid_seconds > 0.0
		nearest = minf(nearest, rival.position.distance_to(obstacle.position))
		contacted = contacted or obstacle in rival.get_colliding_bodies()
		if rival.progress > 60.0 and rival.progress < 90.0:
			break
	check(detected and not contacted and rival.progress > 60.0 and rival.progress < 90.0, "Pass detected static obstacle without contact, minimum centre distance %.2f m" % nearest)
	obstacle.queue_free()
	await physics_frame


func collide_with_player() -> void:
	game.hud.restart_requested.emit()
	var rival := game.opponents[0]
	var pose := game.track.sample_transform(-9.65).translated_local(Vector3(rival.lane, 0.75, 0))
	game.car.reset_to(pose)
	await physics_frame
	await physics_frame
	rival.linear_velocity = -rival.global_basis.z * 9.0
	var contact := false
	var pushed := 0.0
	for frame in 300:
		await physics_frame
		contact = contact or game.car in rival.get_colliding_bodies()
		pushed = maxf(pushed, game.car.linear_velocity.slide(Vector3.UP).length())
	check(contact and pushed > 0.4, "Player/CPU collision transfers speed %.2f m/s" % pushed)
