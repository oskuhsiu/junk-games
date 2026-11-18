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
	for vehicle in range(RacingGame.VEHICLE_NAMES.size()):
		var responder := RacingGame.CALLS.has(RacingGame.VEHICLE_IDS[vehicle])
		var event_count := RacingGame.EVENT_NAMES.size() if responder else RacingGame.EVENT_IDS.size()
		for event in range(event_count):
			for step in range(posmod(event - game.event_index, event_count)):
				game.hud.event_requested.emit()
			scenario = "%s / %s" % [RacingGame.VEHICLE_NAMES[vehicle], RacingGame.EVENT_NAMES[event]]
			_check(game.vehicle_index == vehicle and game.event_index == event, "Garage selects the requested car and event")
			await _verify_reverse(event != RacingGame.DISPATCH, vehicle == 0 and event == 0)
			completed += 1
			game.hud.pause_requested.emit()
			game.hud.selection_requested.emit()
		game.hud.vehicle_requested.emit()

	if failures == 0:
		print("PASS reverse: physical gear changes and race progress across %d Garage selections" % completed)
	DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	quit(0 if failures == 0 else 1)


func _verify_reverse(race: bool, inverted_touch: bool) -> void:
	var gear := game.hud._gear_button
	_check(not gear.is_visible_in_tree(), "Gear control is hidden in the Garage")
	game.hud.start_requested.emit()
	await physics_frame
	_check(gear.is_visible_in_tree() and not gear.disabled and gear.text.begins_with("GEAR D"), "Gear control is visible and enabled in drive")

	if race:
		var start := game.track.sample_transform(1.0)
		start.origin.y += 0.75
		game.car.reset_to(start)
		await physics_frame
		await physics_frame
		_check(game.track.progress_at(game.car.global_position) < 2.0, "Car begins just beyond the start line")

	if inverted_touch:
		game.set_process(false)
		game.hud.set_opposite_bottom(true)
		_tap_gear(gear)
		game.hud.set_opposite_bottom(false)
		game.set_process(true)
	else:
		_press_gear_key()
	if not _check(game.car.reverse_gear and gear.text.begins_with("GEAR R"), "Gear input shifts from drive to reverse"):
		return

	var start_position := game.car.global_position
	var forward := -game.car.global_basis.z
	Input.action_press("accelerate")
	for frame in range(180):
		await physics_frame
		if game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) < -1.5:
			break
	Input.action_release("accelerate")
	_check(game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) < -1.5, "Accelerating in reverse moves the car backward")
	_press_gear_key()
	_check(game.car.reverse_gear and gear.text.begins_with("GEAR R"), "Gear input is ignored while moving")
	if race:
		_check(game.track.progress_at(game.car.global_position) > game.track.track_length - 20.0, "Car crossed the start line backward")
		_check(game.running and not game.finished and game.completed_laps == 0 and game.stamps == 0 and game.splits.is_empty(), "Backward crossing leaves laps, stamps, and splits unchanged")

	Input.action_press("brake")
	for frame in range(60):
		await physics_frame
	Input.action_release("brake")
	_check(game.car.speed_kph < 1.0, "Brake stops reverse motion")
	game.hud.pause_requested.emit()
	_check(not gear.is_visible_in_tree(), "Gear control is hidden while paused")
	game.hud.start_requested.emit()
	_check(game.car.reverse_gear and gear.is_visible_in_tree() and gear.text.begins_with("GEAR R"), "Resume preserves reverse")
	_press_gear_key()
	_check(not game.car.reverse_gear and gear.text.begins_with("GEAR D"), "Stopped car shifts back to drive")

	start_position = game.car.global_position
	forward = -game.car.global_basis.z
	Input.action_press("accelerate")
	for frame in range(180):
		await physics_frame
		if game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) > 1.0:
			break
	Input.action_release("accelerate")
	_check(game.car.speed_kph > 6.0 and (game.car.global_position - start_position).dot(forward) > 1.0, "Accelerating in drive moves the car forward")

	Input.action_press("brake")
	for frame in range(60):
		await physics_frame
	Input.action_release("brake")
	_press_gear_key()
	_check(game.car.reverse_gear, "Car is in reverse before retry")
	game.hud.restart_requested.emit()
	_check(game.running and not game.car.reverse_gear and gear.text.begins_with("GEAR D"), "Retry restores drive")


func _press_gear_key() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	root.push_input(key, true)


func _tap_gear(button: Button) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
		touch.pressed = pressed
		root.push_input(touch, true)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error("%s: %s" % [scenario, message])
		failures += 1
	return condition
