extends SceneTree

const Driver := preload("res://tools/circuit_driver.gd")
const Crossing := preload("res://scripts/rail_crossing.gd")

var game: RacingGame
var failures := 0
var rings := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if ok:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)


func tap(button: Button) -> void:
	var event := InputEventScreenTouch.new()
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	event.index = 3
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func pause_run() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = OS.get_temp_dir().path_join("crossing-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await process_frame
	for index in 32:
		if game.event_index == RacingGame.RAIL_CROSSING:
			break
		tap(game.hud._event)
	if game.rail_crossing == null:
		push_error("Garage did not select the crossing")
		quit(1)
		return
	check(game.hud._event.text == "Rail Crossing" and not game.hud._opponent_button.visible, "Garage offers a solo Breakwater crossing")
	tap(game.hud._drive_button)
	var crossing := game.rail_crossing
	crossing.bell.connect(func() -> void: rings += 1)
	var warning_start := 0.0
	var closed_at := 0.0
	var reopened_at := 0.0
	var nearest_while_closed := 0.0
	var paused_warning := false
	var paused_train := false
	var mute := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	for frame in 10000:
		Driver.drive(game, false)
		await physics_frame
		match crossing.phase:
			Crossing.Phase.WARNING:
				if not paused_warning:
					paused_warning = true
					warning_start = game.lap_time
					check(game.audio._cues.crossing_bell.playing and rings > 0 and game.hud._message.text.contains("PREPARE") and crossing._lamps[0].albedo_color != crossing._lamps[1].albedo_color, "Warning bell plays and the alternating lights and message remain legible muted")
					await check_pause(crossing)
			Crossing.Phase.PASSING:
				if not paused_train:
					paused_train = true
					closed_at = game.lap_time
					check(closed_at - warning_start >= 4.0 and crossing._train.locomotive.visible and crossing._barrier.collision_layer != 0, "Warning before closure lasted %.2f seconds" % (closed_at - warning_start))
					await check_pause(crossing)
				nearest_while_closed = maxf(nearest_while_closed, game.track.progress_at(game.car.position))
			Crossing.Phase.CLEAR:
				if reopened_at == 0.0:
					reopened_at = game.lap_time
					check(reopened_at - closed_at <= 6.0 and not crossing._train.visible and crossing._barrier.collision_layer == 0, "One locomotive cleared in %.2f seconds" % (reopened_at - closed_at))
		if game.finished:
			break
	Driver.release()
	AudioServer.set_bus_mute(0, mute)
	check(nearest_while_closed < Crossing.OFFSET and nearest_while_closed > Crossing.OFFSET - 15.0, "Closed gate held the car at %.1f m" % nearest_while_closed)
	check(game.completed_laps == 1 and reopened_at > 0.0 and game._record.has_section(game._record_section()), "Driver passed reopened rails and finished one recorded lap")
	if not game.finished:
		quit(1)
		return
	tap(game.hud._retry_button)
	check(game.rail_crossing != crossing and game.rail_crossing.phase == Crossing.Phase.APPROACH and game.running, "Retry creates one fresh crossing")
	crossing = game.rail_crossing
	for frame in 500:
		Driver.drive(game, false)
		await physics_frame
		if crossing.phase == Crossing.Phase.WARNING:
			break
	Driver.release()
	var pose := game.track.sample_transform(Crossing.OFFSET + 7.0)
	pose.origin.y += 0.75
	game.car.reset_to(pose)
	for frame in 340:
		await physics_frame
	check(crossing.phase == Crossing.Phase.WARNING and crossing.elapsed > Crossing.WARNING_SECONDS and crossing._zone.overlaps_body(game.car) and crossing._barrier.collision_layer == 0, "Gate waits past its deadline while only the rear of the pickup occupies the crossing")
	for frame in 150:
		Driver.drive(game, false)
		await physics_frame
		if crossing.phase == Crossing.Phase.PASSING:
			break
	check(crossing.phase == Crossing.Phase.PASSING, "Gate closes after the complete body leaves")
	Driver.release()
	pause_run()
	tap(game.hud._pause_garage)
	for index in 32:
		if game.event_index == 0:
			break
		tap(game.hud._event)
	check(game.rail_crossing == null and game.track._crossing_rail.all(func(part: GeometryInstance3D) -> bool: return part.visible), "Ordinary Time Trial restores intact guardrails")
	game.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)


func check_pause(crossing: Crossing) -> void:
	pause_run()
	var elapsed := crossing.elapsed
	var pose := crossing._train.position
	for frame in 35:
		await physics_frame
	check(not game.running and is_equal_approx(elapsed, crossing.elapsed) and crossing._train.position == pose, "Pause freezes crossing clock and train in " + Crossing.Phase.keys()[crossing.phase])
	tap(game.hud._resume_button)
