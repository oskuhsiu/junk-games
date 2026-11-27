extends SceneTree

var game: RacingGame
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute("res://build")
	game.record_path = "res://build/orbit-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await process_frame
	var hud := game.hud
	_tap(hud._garage_paint)
	_tap(hud._garage_kit)
	var finish := game.car._paint_color
	var record := game._record.encode_to_text()
	for vehicle in RacingGame.VEHICLE_IDS.size():
		var spawn := game.car.global_transform
		_tap(hud._garage_inspect)
		await process_frame
		_check(hud.orbit.is_visible_in_tree(), "Garage opens inspection")
		var center := hud.size * 0.5
		var yaw := hud.orbit.yaw
		_touch(3, Vector2(500, 30), true)
		_drag(3, center, Vector2(150, 0))
		_touch(3, center, false)
		_check(is_equal_approx(hud.orbit.yaw, yaw), "Gesture started in toolbar cannot orbit")
		_touch(1, center, true)
		var delta := Vector2(hud.size.x * 0.25, 0)
		for quarter in 4:
			_drag(1, center + delta, delta)
			game._update_camera(0.0)
			_check(is_equal_approx(angle_difference(yaw, hud.orbit.yaw), -PI * 0.5), "Quarter turn with captured finger")
			yaw = hud.orbit.yaw
			for corner in 8:
				var world := game.car.global_transform * hud.orbit.bounds.get_endpoint(corner)
				var screen := game.camera.unproject_position(world)
				_check(not game.camera.is_position_behind(world) and hud.orbit.get_global_rect().has_point(screen), "Full %s silhouette at quarter %d" % [RacingGame.VEHICLE_NAMES[vehicle], quarter])
		_tap(hud._orbit_tools.get_child(1), 2)
		_check(is_equal_approx(hud.orbit.yaw, hud.orbit.INITIAL_YAW), "Reset returns to original bearing")
		_drag(1, center, -delta)
		_check(not is_equal_approx(hud.orbit.yaw, hud.orbit.INITIAL_YAW), "Second finger using menu preserves the first")
		_touch(1, center, false)
		yaw = hud.orbit.yaw
		_drag(1, center + delta, delta)
		_check(is_equal_approx(yaw, hud.orbit.yaw), "Released finger cannot turn vehicle")
		_tap(hud._orbit_tools.get_child(1))
		if vehicle in [1, 3, 13]:
			await _capture("garage-" + RacingGame.VEHICLE_IDS[vehicle])
		_tap(hud._orbit_back)
		_check(hud._overlay_kind == "start" and game.car.global_transform.is_equal_approx(spawn), "Return preserves parked vehicle")
		_tap(hud._vehicle)
		await process_frame
	_check(game.vehicle_index == 0 and game.car._paint_color == finish and game.car._exterior_fitted, "Garage retains paint and kit")
	_check(record == game._record.encode_to_text(), "Inspection leaves records intact")
	var grid := game.car.global_transform
	_tap(hud._drive_button)
	_check(game.running and grid.is_equal_approx(game.car.global_transform), "Start uses garage grid position")
	game._update_camera(1.0)
	var first := game.camera.global_transform
	_tap(hud._view_button)
	game._update_camera(1.0)
	_check(not first.is_equal_approx(game.camera.global_transform) and game.car.visible, "Start and change driving view")
	DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("%s vehicle orbit: %d models, four bearings, input ownership, finish and driving views (%d failures)" % ["PASS" if failures == 0 else "FAIL", RacingGame.VEHICLE_IDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _tap(button: Button, index := 0) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	_touch(index, center, true)
	_touch(index, center, false)


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, position: Vector2, movement: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = movement
	root.push_input(event, true)


func _capture(key: String) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_cmdline_user_args()[0]
	_check(root.get_texture().get_image().save_png(dir.path_join(key + ".png")) == OK, "Saved " + key)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
