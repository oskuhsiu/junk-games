extends SceneTree

const Driver := preload("res://tools/circuit_driver.gd")
const STOCK := "breakwater_bay_v1/rally_pickup_v1/stamp_run_1lap_v1"

var game: RacingGame
var path := "res://build/postcard-%d.cfg" % OS.get_process_id()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	var record := ConfigFile.new()
	record.set_value(STOCK, "best_lap_seconds", 71.25)
	assert(record.save(path) == OK)
	var record_digest := FileAccess.get_sha256(path)
	if "--seed-check" in OS.get_cmdline_user_args():
		game = preload("res://scenes/main.tscn").instantiate()
		game.record_path = path
		root.add_child(game)
		await process_frame
		await _open_event(game.SEEDED_POSTCARD, false)
		await _check_seeds(false)
		await _shutdown()
		return
	var draft := PackedVector2Array()
	for touch: bool in [false, true]:
		game = preload("res://scenes/main.tscn").instantiate()
		game.record_path = path
		root.add_child(game)
		await process_frame
		await _open_event(game.POSTCARD_EDITOR, touch)
		var editor := game.postcard
		if touch:
			assert(editor.placements == draft)
		await _press(_button("CLEAR"), touch)
		await _press(_button("TEST LAP  ›"), touch)
		assert("Gate 1 is missing" in editor._status.text and not game.running)
		for i in 3:
			await _press(editor._gate_buttons[i], touch)
			await _place([0.20, 0.52, 0.77][i], touch)
			await _press(editor._lane, touch)
			assert(editor.placements[i].x > 25)
		await _press(editor._gate_buttons[1], touch)
		for bad in [0.20, 0.21, 0.0, 0.99]:
			await _place(bad, touch)
			await _press(_button("TEST LAP  ›"), touch)
			assert("gate 2" in editor._status.text.to_lower() and not game.running)
		await _place(0.52, touch)
		await _press(_button("SAVE DRAFT"), touch)
		assert(editor._status.text == "Draft saved.")
		draft = editor.placements.duplicate()
		await _press(_button("TEST LAP  ›"), touch)
		await _drive()
		await _press(game.hud._result_return, touch)
		assert(game.hud._overlay_kind == "postcard" and editor.placements == draft)
		await _press(editor._gate_buttons[2], touch)
		await _place(0.76, touch)
		assert(editor.placements != draft)
		game.queue_free()
		await process_frame
		assert(FileAccess.get_sha256(path) == record_digest)
		print("PASS %s edit, validation, save, 3/3 physical lap, return and edit: %s" % ["touch" if touch else "mouse", draft])
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)
	await process_frame
	game.hud.event_requested.emit()
	assert(game.event_index == 1 and game.best_lap == 71.25)
	for i in 3:
		assert(is_equal_approx(game.gates.offsets[i], game.track.track_length * game.Gates.FRACTIONS[i]))
		assert(is_equal_approx(game.gates.lane_centres[i], game.Gates.LANES[i]))
	print("PASS official stamp placements and record unchanged")
	await _open_event(game.SEEDED_POSTCARD, true)
	await _check_seeds(true)
	assert(FileAccess.get_sha256(path) == record_digest)
	await _shutdown()

func _shutdown() -> void:
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	quit()

func _open_event(id: int, touch: bool) -> void:
	for i in 40:
		if game.event_index == id:
			break
		await _press(game.hud._event, touch)
	assert(game.event_index == id)
	assert(game.hud._course.disabled)
	for arrow: Control in game.hud._course.get_children():
		assert(not arrow.visible)
	await _press(game.hud._drive_button, touch)
	assert(game.hud._overlay_kind == ("postcard_seed" if id == game.SEEDED_POSTCARD else "postcard"))

func _drive() -> void:
	assert(game.running)
	for frame in 9500:
		Driver.drive(game, true)
		await physics_frame
		if game.finished:
			break
	Driver.release()
	assert(game.finished and game.completed_laps == 1 and game.stamps == 3 and game.splits.size() == 3)
	assert(game.hud._result_stamps.text == "STAMPS   3 / 3")

func _place(fraction: float, touch: bool) -> void:
	var map := game.postcard.map
	var point := map.track.curve.sample_baked(fraction * map.track.track_length)
	await _pointer(map, map._map_point(Vector2(point.x, point.z)), touch)

func _button(caption: String) -> Button:
	for node in game.postcard._page.get_children():
		if node is Button and node.text == caption:
			return node
	assert(false, "Missing button " + caption)
	return null

func _press(button: Button, touch: bool) -> void:
	assert(button.is_visible_in_tree())
	await _pointer(button, button.size * 0.5, touch)

func _pointer(control: Control, local: Vector2, touch: bool) -> void:
	var at := control.get_global_transform_with_canvas() * local
	for pressed: bool in [true, false]:
		if touch:
			var event := InputEventScreenTouch.new()
			event.index = 0
			event.pressed = pressed
			event.position = at
			root.push_input(event, true)
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = at
			event.global_position = at
			event.pressed = pressed
			root.push_input(event, true)
		await process_frame

func _check_seeds(drive: bool) -> void:
	var editor := game.postcard
	var seeds: Array[int] = [0, 1, 999999]
	for i in 97:
		seeds.append((3793 + i * 9973) % 1000000)
	var routes := PackedStringArray()
	for seed_number in seeds:
		var gates := editor.generate(seed_number)
		assert(gates.size() == 3 and editor.problem(gates, game.track).is_empty())
		routes.append(str(gates))
	assert(routes[0] != routes[1] or routes[1] != routes[2])
	print("PASS 100 valid seed layouts, generator V%d, sha256 %s" % [editor.GENERATOR_VERSION, "|".join(routes).sha256_text()])
	for invalid in ["", "-1", "2.5", "1000000", "abc", "+1"]:
		await _type_seed(invalid)
		assert(editor._seed_run.disabled and game.hud._overlay_kind == "postcard_seed")
		assert(editor.seed_map.placements.is_empty())
	for i in (10 if drive else 3):
		await _type_seed(str(seeds[i]))
		var gates := editor.generate(seeds[i])
		assert(editor.seed_map.placements == gates and not editor._seed_run.disabled)
		assert(editor._seed_status.text == "SEED %d   /   GENERATOR V1" % seeds[i])
		if drive:
			await _press(editor._seed_run, true)
			for gate in 3:
				assert(game.gates.offsets[gate] == gates[gate].x and game.gates.lane_centres[gate] == gates[gate].y)
			await _drive()
			print("PASS physical seed %d: 3/3, %.2f s, %s" % [seeds[i], game.lap_time, gates])
			if i == 0:
				await _press(game.hud._retry_button, false)
				assert(game.running and game.stamps == 0)
				for gate in 3:
					assert(game.gates.offsets[gate] == gates[gate].x and game.gates.lane_centres[gate] == gates[gate].y)
				game.hud.pause_requested.emit()
				await _press(game.hud._pause_garage, true)
			else:
				await _press(game.hud._result_return, true)
			assert(game.hud._overlay_kind == "postcard_seed" and editor.seed_map.placements == gates)
	print("PASS seed entry, version, deterministic preview and invalid input")

func _type_seed(value: String) -> void:
	var field := game.postcard.seed_input
	await _pointer(field, field.size * 0.5, false)
	field.select_all()
	var clear := InputEventKey.new()
	clear.pressed = true
	clear.keycode = KEY_BACKSPACE
	root.push_input(clear, true)
	clear.pressed = false
	root.push_input(clear, true)
	for index in value.length():
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = value.unicode_at(index)
		event.keycode = value.to_upper().unicode_at(index) as Key
		root.push_input(event, true)
		event.pressed = false
		root.push_input(event, true)
	await process_frame
	assert(field.text == value)
