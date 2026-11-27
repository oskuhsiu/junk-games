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
		_tap(hud._orbit_entry)
		await process_frame
		_check(hud.orbit.is_visible_in_tree(), "Garage opens inspection")
		var center := hud.size * 0.5
		var yaw := hud.orbit.yaw
		_touch(3, Vector2(40, 30), true)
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
	await _verify_photo()
	DirAccess.remove_absolute(game.record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	print("%s vehicle orbit: %d models, four bearings, garage finish, four moving photo sessions, gravity, mouse, touch and driving views (%d failures)" % ["PASS" if failures == 0 else "FAIL", RacingGame.VEHICLE_IDS.size(), failures])
	quit(1 if failures > 0 else 0)


func _verify_photo() -> void:
	var hud := game.hud
	await process_frame
	await process_frame
	_tap(hud._top_actions.get_child(1))
	_check(not hud._orbit_entry.is_visible_in_tree(), "Photo mode is exclusive to Port Alder")
	_tap(hud._pause_garage)
	_tap(hud._free_drive_button)
	_tap(hud._destination_buttons[DrivingHud.Destination.PORT_ALDER])
	Input.action_press("accelerate")
	for frame in 105:
		await physics_frame
	Input.action_release("accelerate")
	for mode in 2:
		if game.camera_mode != mode:
			_tap(hud._view_button)
		for visit in 2:
			await process_frame
			var view := "cockpit" if mode == 0 else "chase"
			if visit == 0:
				await _capture(view + "-before")
			var direction := -game.car.global_basis.z
			var velocity := game.car.linear_velocity
			var pose := game.car.global_transform
			var travelled := game.distance_driven
			var prop_poses: Array[Transform3D] = []
			for prop in game.track.road_props:
				prop_poses.append(prop.global_transform)
			_tap(hud._top_actions.get_child(1))
			_tap(hud._orbit_entry)
			_check(hud._overlay_kind == "photo" and not game.running and not hud._telemetry.visible, "Photo mode opens paused with instruments hidden")
			await process_frame
			_key(KEY_SPACE)
			_check(hud._overlay_kind == "photo", "Desktop brake leaves photo composition open")
			_tap(hud._orbit_hud_toggle)
			_check(hud._telemetry.visible, "Show driving instruments while composing")
			_tap(hud._orbit_hud_toggle)
			var center := hud.size * 0.5
			_touch(3, center, true)
			_drag(3, center + Vector2(120, 14), Vector2(120, 14))
			_check(not is_equal_approx(hud.orbit.yaw, hud.orbit.INITIAL_YAW) and hud.orbit.elevation > hud.orbit.INITIAL_ELEVATION, "Photo drag changes bearing and height")
			_touch(4, center - Vector2(100, 0), true)
			_drag(4, center - Vector2(230, 0), Vector2(-130, 0))
			_check(hud.orbit.zoom < 0.9, "Pinch changes camera distance")
			_touch(4, center, false)
			_touch(3, center, false)
			var zoomed := hud.orbit.zoom
			_mouse_button(center, MOUSE_BUTTON_WHEEL_DOWN, true)
			_check(hud.orbit.zoom > zoomed, "Mouse wheel changes camera distance")
			var before_drag := hud.orbit.yaw
			_mouse_button(center, MOUSE_BUTTON_LEFT, true)
			var motion := InputEventMouseMotion.new()
			motion.position = center + Vector2(70, 0)
			motion.relative = Vector2(70, 0)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion, true)
			_mouse_button(motion.position, MOUSE_BUTTON_LEFT, false)
			_check(not is_equal_approx(before_drag, hud.orbit.yaw), "Mouse drag orbits vehicle")
			var released := hud.orbit.yaw
			_drag(3, center, Vector2(180, 0))
			root.push_input(motion, true)
			_check(is_equal_approx(released, hud.orbit.yaw), "Releasing mouse and fingers ends orbit")
			if visit == 0:
				await _capture(view + "-photo")
			Input.action_press("accelerate_max")
			Input.action_press("brake")
			Input.set_gravity(Vector3(2.5, -9.2, 0.0))
			for frame in 121:
				await physics_frame
			_check(game.car.global_transform.is_equal_approx(pose) and is_equal_approx(travelled, game.distance_driven), "Two seconds of photo mode with pedals holds vehicle and odometer")
			_check(absf(game.controls.visual_roll) > 0.2 and is_equal_approx(game.camera.global_basis.x.y, cos(hud.orbit.elevation) * sin(game.controls.visual_roll)), "Photo horizon follows gravity")
			_check(game._paused_velocity.is_equal_approx(velocity) and velocity.length() > 2.0, "Photo retains moving entry velocity")
			for index in prop_poses.size():
				_check(prop_poses[index].is_equal_approx(game.track.road_props[index].global_transform), "Road prop stays in place while composing")
			Input.action_release("accelerate_max")
			Input.action_release("brake")
			Input.set_gravity(Vector3.DOWN * 9.81)
			_touch(3, center, true)
			if visit == 0:
				_tap(hud._orbit_back, 2)
			else:
				_key(KEY_ESCAPE)
			_check(hud._overlay_kind == "pause" and not game.running and not hud.orbit.is_visible_in_tree() and hud.orbit._contacts.is_empty(), "Back cancels active composition and returns to pause")
			_touch(3, center, false)
			_tap(hud._resume_button)
			_check(game.camera_mode == mode and game.car.linear_velocity.is_equal_approx(velocity) and direction.is_equal_approx(-game.car.global_basis.z), "Resume keeps original driving view, heading and momentum")
			for frame in 4:
				await physics_frame
			_check(game.running and game.distance_driven > travelled and game.car.visible == (mode == 1), "Original view and movement resume")
			if visit == 0:
				await _capture(view + "-after")
	Input.set_gravity(Vector3.ZERO)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _mouse_button(position: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)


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
