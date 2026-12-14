extends SceneTree

var game: RacingGame
var record_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 800)
	var storage := DirAccess.create_temp("game-smoke")
	record_path = storage.get_current_dir().path_join("record.cfg")
	_open_game()
	await process_frame
	assert(game.free_drive and game.hud.selected_free_drive_map == DrivingHud.Destination.PORT_ALDER)
	assert(game.vehicle_index == 0 and not game.running and not game.finished and game.duty == null)
	var arguments := OS.get_cmdline_user_args()
	if "--large-hud" in arguments:
		await _verify_large_hud()
	elif "--paint-pack" in arguments:
		await _verify_paint_pack()
	else:
		await _verify_pause_and_restart()
	game.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	quit(0)


func _open_game() -> void:
	game = preload("res://scenes/main.tscn").instantiate() as RacingGame
	game.record_path = record_path
	root.add_child(game)


func _verify_large_hud() -> void:
	var hud := game.hud
	hud._garage_preferences.pressed.emit()
	hud._preference_tabs[&"Comfort"].pressed.emit()
	hud.find_child("hud_size_increase", true, false).pressed.emit()
	assert(hud._speed_group.is_visible_in_tree() and hud._speed_group.scale.x == 1.25)
	hud.find_child("Cancel", true, false).pressed.emit()
	assert(hud._speed_group.scale.x == 1.0 and not hud._speed_group.is_visible_in_tree())
	assert(not game._record.has_section_key("driving", "hud_size"))
	var captures := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--hud-captures="):
			captures = argument.trim_prefix("--hud-captures=")
	for large: bool in [false, true]:
		if large:
			hud._garage_preferences.pressed.emit()
			hud._preference_tabs[&"Comfort"].pressed.emit()
			hud.find_child("hud_size_increase", true, false).pressed.emit()
			hud._preference_apply.pressed.emit()
		var readout_scale := 1.25 if large else 1.0
		assert(hud._speed_group.scale.x == readout_scale)
		Input.set_gravity(Vector3.DOWN * 9.81)
		hud._drive_button.pressed.emit()
		await process_frame
		for view in 2:
			if hud._view_button.is_visible_in_tree() and game.camera_mode != view:
				var view_centre := hud._view_button.get_global_rect().get_center()
				_hud_touch(1, view_centre, true)
				_hud_touch(1, view_centre, false)
			assert(game.camera_mode == view)
			game.set_process(false)
			game._process(0.0)
			hud.update_state(188.0, 0.0, 0.0, game.car.global_position)
			hud.set_free_drive_progress("Port Alder", 123456.0, -game.car.global_basis.z)
			hud.set_free_drive_damage(0.95)
			await process_frame
			await process_frame
			assert(hud._speed.text == "188" and hud._time.text == "123.46 KM" and "95%" in hud._best.text)
			assert(hud._speed_group.scale.x == readout_scale and hud._map.street_lines.size() > 2)
			for label: Label in [hud._speed, hud._time, hud._best, hud._lap]:
				assert(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x)
			assert(not hud._timing.get_global_rect().intersects(hud._top_actions.get_global_rect()))
			assert(not hud._map.get_global_rect().intersects(hud._top_actions.get_global_rect()))
			if not captures.is_empty():
				RenderingServer.force_draw(true)
				var frame := root.get_texture().get_image()
				assert(frame.get_size() == root.size)
				var shot := "%dx%d-%s-%s.png" % [root.size.x, root.size.y, "large" if large else "standard", "chase" if view else "cockpit"]
				assert(frame.save_png(captures.path_join(shot)) == OK)
			game.set_process(true)
		var gas := hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
		var brake := hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
		_hud_touch(3, gas, true)
		_hud_touch(8, brake, true)
		assert(Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		Input.set_gravity(Vector3.UP * 9.81)
		await process_frame
		await process_frame
		assert(hud._opposite_bottom and Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		_hud_touch(3, gas, false)
		assert(not Input.is_action_pressed("accelerate") and Input.is_action_pressed("brake"))
		_hud_touch(8, brake, false)
		assert(not Input.is_action_pressed("brake"))
		gas = hud._accelerator.get_global_transform_with_canvas() * Vector2(54, 48)
		brake = hud._brake.get_global_transform_with_canvas() * Vector2(54, 48)
		_hud_touch(3, gas, true)
		_hud_touch(8, brake, true)
		_hud_touch(8, brake, false)
		assert(Input.is_action_pressed("accelerate") and not Input.is_action_pressed("brake"))
		_hud_touch(3, gas, false)
		Input.set_gravity(Vector3.DOWN * 9.81)
		await process_frame
		await process_frame
		hud.pause_requested.emit()
		hud.selection_requested.emit()
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	hud = game.hud
	assert(hud._speed_group.scale.x == 1.25)
	hud._garage_preferences.pressed.emit()
	hud._preference_tabs[&"Comfort"].pressed.emit()
	assert(hud._preference_values[&"hud_size"].text == "Large")
	hud.find_child("Defaults", true, false).pressed.emit()
	assert(hud._preference_values[&"hud_size"].text == "Standard" and hud._speed_group.scale.x == 1.0)
	hud._preference_apply.pressed.emit()
	assert(game._record.get_value("driving", "hud_size") == 0)
	print("PASS Large HUD at %s with both sizes and cameras, preview, persistence, defaults and independent pedals across a flip" % root.size)
	Input.set_gravity(Vector3.ZERO)


func _hud_touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func _verify_paint_pack() -> void:
	var hud := game.hud
	var sample := ProjectSettings.globalize_path("res://tools/examples/paint-pack.json")
	var original_file := FileAccess.get_sha256(sample)
	var bad_path := record_path.get_base_dir().path_join("invalid-paint-pack.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sample))
	var custom := Color("c74986")
	hud.paint_requested.emit()
	var built_in := game.car._paint_color
	var saved_paint := FileAccess.get_sha256(record_path)
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	assert(hud.orbit.visible and hud._paint_pack_panel.is_visible_in_tree())
	hud._paint_pack_dialog.file_selected.emit(sample)
	assert(hud._paint_pack_enable.is_visible_in_tree() and game.car._paint_color == custom)
	var metadata := hud._paint_pack_metadata.text
	for text: String in ["V1", data.id, "#C74986", data.author, data.source, data.license]:
		assert(metadata.contains(text))
	for invalid: Array in [["version", 2, "version"], ["license", null, "license"], ["vehicle", "comet_gt_v1", "vehicle"], ["color", "#C74986FF", "color"], ["script", "never executed", "Unsupported field"], ["color", "#002277", "Duplicate pack ID"]]:
		var copy := data.duplicate()
		if invalid[1] == null:
			copy.erase(invalid[0])
		else:
			copy[invalid[0]] = invalid[1]
		var file := FileAccess.open(bad_path, FileAccess.WRITE)
		assert(file.store_string(JSON.stringify(copy)))
		file.close()
		var bad_file := FileAccess.get_sha256(bad_path)
		hud._paint_pack_dialog.file_selected.emit(bad_path)
		assert(hud._paint_pack_error.text.contains(invalid[2]), hud._paint_pack_error.text)
		assert(game.car._paint_color == custom and hud._paint_pack_metadata.text == metadata)
		assert(FileAccess.get_sha256(bad_path) == bad_file)
	assert(FileAccess.get_sha256(sample) == original_file and FileAccess.get_sha256(record_path) == saved_paint)
	hud._orbit_back.pressed.emit()
	assert(game.car._paint_color == built_in)
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	hud._paint_pack_dialog.file_selected.emit(sample)
	hud._paint_pack_enable.pressed.emit()
	assert(hud._paint_pack_metadata.text.contains("ENABLED") and not hud._paint_pack_enable.visible)
	hud._orbit_back.pressed.emit()
	hud.vehicle_requested.emit()
	assert(not hud._paint_pack_available and game.car._paint_color != custom)
	hud.vehicle_previous_requested.emit()
	assert(hud._paint_pack_available and game.car._paint_color == custom)
	hud._drive_button.pressed.emit()
	Input.action_press("accelerate_max")
	for tick in 160:
		await physics_frame
	Input.action_release("accelerate_max")
	assert(game.running and game.distance_driven > 10.0 and game.car.speed_kph > 60.0)
	var paint_material: ShaderMaterial = game.car._body.material_override
	assert(paint_material.get_shader_parameter("paint_color") == custom and FileAccess.get_sha256(record_path) == saved_paint)
	hud.pause_requested.emit()
	hud.selection_requested.emit()
	hud._orbit_entry.pressed.emit()
	hud._paint_pack_entry.pressed.emit()
	hud._paint_pack_disable.pressed.emit()
	assert(game.car._paint_color == built_in and not hud._paint_pack_disable.visible)
	hud._paint_pack_dialog.file_selected.emit(sample)
	hud._paint_pack_enable.pressed.emit()
	game.queue_free()
	await process_frame
	_open_game()
	await process_frame
	assert(game._active_paint_pack == null and game.car._paint_color == built_in)
	assert(FileAccess.get_sha256(sample) == original_file and FileAccess.get_sha256(record_path) == saved_paint)
	print("PASS paint pack metadata, shader preview, invalid and duplicate rejection, physical drive, disable and fresh session with the saved paint")


func _verify_pause_and_restart() -> void:
	var spawn := game.car.global_transform
	game.hud._drive_button.pressed.emit()
	assert(game.running)
	Input.action_press("accelerate_max")
	for frame in range(150):
		await physics_frame
	assert(game.car.speed_kph > 60.0, "Full game input did not accelerate car")
	assert(game.distance_driven > 10.0 and not game.finished)
	Input.action_release("accelerate_max")

	game.hud.pause_requested.emit()
	assert(not game.running and not game.finished)
	var paused_at := game.car.global_position
	var paused_distance := game.distance_driven
	for frame in range(30):
		await physics_frame
	assert(game.car.global_position.distance_to(paused_at) < 0.001)
	assert(is_equal_approx(game.distance_driven, paused_distance))
	game.hud._resume_button.pressed.emit()
	assert(game.running)
	for frame in range(30):
		await physics_frame
	assert(game.car.speed_kph > 45.0, "Pause/resume discarded momentum")
	assert(game.car.global_position.distance_to(paused_at) > 3.0, "Resume failed to continue movement")

	var camera_mode := game.camera_mode
	game.hud.view_requested.emit()
	assert(game.camera_mode != camera_mode)
	game.hud.restart_requested.emit()
	assert(game.running and not game.finished and game.car.global_transform.is_equal_approx(spawn))
	assert(is_zero_approx(game.distance_driven) and is_zero_approx(game.car.speed_kph))
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()
	assert(not game.running and not game.finished)
	assert(is_zero_approx(game.distance_driven) and is_zero_approx(game.car.speed_kph))
	assert(game.hud._overlay_kind == "start" and game.free_drive and not FileAccess.file_exists(record_path))
	print("PASS Port Alder acceleration, pause, resume, camera, restart and Garage return")
