extends SceneTree

var game: RacingGame
var failures := 0
var scenario: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = "res://build/reverse-smoke-%d.cfg" % OS.get_process_id()
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	root.add_child(game)
	await process_frame

	var completed := 0
	for vehicle in RacingGame.VEHICLE_NAMES.size():
		var responder := RacingGame.CALLS.has(RacingGame.VEHICLE_IDS[vehicle])
		var event_count := RacingGame.EVENT_NAMES.size() if responder else RacingGame.EVENT_IDS.size()
		for event in event_count:
			for step in 4:
				if game.event_index == event:
					break
				game.hud.event_requested.emit()
			scenario = "%s / %s" % [RacingGame.VEHICLE_NAMES[vehicle], RacingGame.EVENT_NAMES[event]]
			_check(game.vehicle_index == vehicle and game.event_index == event, "Garage selects the requested car and event")
			await _verify_reverse(event != RacingGame.DISPATCH)
			completed += 1
			game.hud.pause_requested.emit()
			game.hud.selection_requested.emit()
		game.hud.vehicle_requested.emit()

	print("%s direct reverse: keyboard motion, braking, forward recovery and race progress across %d Garage selections (%d failures)" % ["PASS" if failures == 0 else "FAIL", completed, failures])
	if FileAccess.file_exists(game.record_path):
		DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	quit(0 if failures == 0 else 1)


func _verify_reverse(race: bool) -> void:
	game.hud.start_requested.emit()
	await physics_frame
	if race:
		var start := game.track.sample_transform(1.0)
		start.origin.y += 0.75
		game.car.reset_to(start)
	await physics_frame
	await physics_frame
	var start_position := game.car.global_position
	var forward := -game.car.global_basis.z
	_key(KEY_S, true)
	for frame in 180:
		await physics_frame
		if game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) < -1.5:
			break
	_key(KEY_S, false)
	_check(game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) < -1.5, "Holding S drives backward")
	if race:
		_check(game.track.progress_at(start_position) < 2.0 and game.track.progress_at(game.car.global_position) > game.track.track_length - 20.0, "Car crosses the start line backward")
		_check(game.running and not game.finished and game.completed_laps == 0 and game.stamps == 0 and game.splits.is_empty(), "Backward crossing leaves laps, stamps and splits unchanged")

	_key(KEY_SPACE, true)
	for frame in 60:
		await physics_frame
	_key(KEY_SPACE, false)
	_check(game.car.speed_kph < 1.0, "Holding Space stops reverse motion")
	start_position = game.car.global_position
	_key(KEY_W, true)
	for frame in 180:
		await physics_frame
		if game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) > 1.0:
			break
	_key(KEY_W, false)
	_check(game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) > 1.0, "Holding W after reverse drives forward")


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("%s: %s" % [scenario, message])
		failures += 1
