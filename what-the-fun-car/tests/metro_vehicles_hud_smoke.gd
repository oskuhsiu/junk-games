extends SceneTree

const TAXI := 32
const BUS := 33

var game: RacingGame
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-vehicles-hud-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	if await _verify_horn_layout() != true:
		_check(false, "Horn layout scenario did not complete")
	var hud := game.hud
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await process_frame
	_tap(hud._vehicle, true)
	await process_frame
	_check(game.car.is_scooter and hud._vehicle.text == "外送速克達" and hud._metro_duty_button.text == "外送取餐", "The Garage offers localized scooter duty")
	_check(not hud._garage_paint.is_visible_in_tree() and not hud._garage_kit.is_visible_in_tree(), "The scooter keeps its fixed two-tone livery")
	_check(game.audio._engine.stream == RaceAudio.ROAD_ENGINES.city_hatch and game.audio._horn.stream == game.audio._horn_streams[RaceAudio.Horn.PASSENGER], "The scooter uses a light motor and horn")
	for index in [BUS, TAXI]:
		_tap(hud._vehicle, true)
		await process_frame
		if await _verify_metro_vehicle(index) != true:
			_check(false, "Metro vehicle %d scenario did not complete" % index)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro vehicles and driving HUD: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_horn_layout() -> bool:
	var hud := game.hud
	hud._free_drive_button.pressed.emit()
	hud._destination_buttons[DrivingHud.Destination.SUNLIT_ROOM].pressed.emit()
	_check(game.running and game.free_drive, "Garage starts standard Free Drive")
	_check_horn("Free Drive pickup", false, false)
	_return_to_garage()
	hud.vehicle_requested.emit()
	hud.vehicle_requested.emit()
	var preferences := DrivingPreferences.new()
	preferences.values[&"pedal_height"] = 52
	preferences.values[&"pedal_size"] = 125
	preferences.values[&"hud_size"] = 1
	hud.set_preferences(preferences)
	hud._metro_duty_button.pressed.emit()
	_check(game.running and game.duty != null and hud._duty_panel.is_visible_in_tree(), "Patrol Car starts Dispatch Duty with the duty panel")
	_check_horn("Dispatch patrol at minimum pedal height", true, true)
	_return_to_garage()
	hud._free_drive_button.pressed.emit()
	hud._destination_buttons[DrivingHud.Destination.SUNLIT_ROOM].pressed.emit()
	_check(game.running and game.free_drive and hud._timing.is_visible_in_tree(), "Patrol Car starts Free Drive with the timing panel")
	_check_horn("Free Drive patrol with undamaged timing panel", true, false)
	hud.set_free_drive_damage(0.25)
	_check_horn("Free Drive patrol with expanded damage readout", true, true)
	hud.set_free_drive_damage(0.0)
	_check_horn("Free Drive patrol after the damage readout clears", true, false)
	_return_to_garage()
	hud.vehicle_previous_requested.emit()
	hud.vehicle_previous_requested.emit()
	return true


func _check_horn(context: String, with_siren: bool, beside_siren: bool) -> void:
	var hud := game.hud
	var horn := hud._horn_button.get_rect()
	var siren := hud._siren_button.get_rect()
	var pedal := hud._brake
	var hit_size := DrivingHud.PEDAL_HIT_SIZE * pedal.scale
	var brake_hitbox := Rect2(pedal.position + (DrivingHud.PEDAL_TEXTURE_SIZE * pedal.scale - hit_size) * 0.5, hit_size)
	_check(hud._horn_button.is_visible_in_tree() and horn.end.y < brake_hitbox.position.y and not horn.intersects(brake_hitbox), "%s Horn clears the Brake hit area" % context)
	_check(hud._siren_button.is_visible_in_tree() == with_siren, "%s shows the expected Siren state" % context)
	if with_siren:
		var expected := Vector2(siren.end.x + 12.0, siren.position.y) if beside_siren else Vector2(25.0, siren.position.y - horn.size.y - 12.0)
		_check(horn.position.is_equal_approx(expected) and not horn.intersects(siren), "%s Horn clears the Siren button" % context)
	else:
		_check(horn.position == Vector2(25.0, siren.position.y), "%s Horn uses the left utility row" % context)
	for panel: Panel in [hud._timing, hud._duty_panel]:
		var bounds := Rect2(panel.position, panel.size * panel.scale)
		_check(not panel.is_visible_in_tree() or not horn.intersects(bounds), "%s Horn clears the top-left panels" % context)


func _verify_metro_vehicle(index: int) -> bool:
	var hud := game.hud
	var bus := index == BUS
	var name_zh := "都會巴士" if bus else "都會計程車"
	var id := "metro_bus" if bus else "metro_taxi"
	_check(RacingGame.VEHICLE_IDS[7] == "city_bus" and RacingGame.VEHICLE_IDS[index] == id and game.vehicle_index == index, "%s is selectable at index %d (selected %d)" % [id, index, game.vehicle_index])
	if game.vehicle_index != index:
		return false
	var car := game.car
	_check(hud._vehicle.text == name_zh and hud._vehicle_flight_button.text == name_zh, "%s Garage and Fly Mode names appear in Traditional Chinese" % id)
	var flight_speeds := Vector2(car.flight_profile.landing_speed, car.flight_profile.takeoff_speed)
	_check(flight_speeds == (Vector2(13, 15) if bus else Vector2(17, 19)), "%s uses its flight profile" % id)
	var engine := DrivingSoundscape.TRUCK if bus else RaceAudio.ROAD_ENGINES["metro_taxi"]
	var horn := RaceAudio.Horn.HEAVY_UTILITY if bus else RaceAudio.Horn.PASSENGER
	_check(game.audio._engine.stream == engine and game.audio._horn.stream == game.audio._horn_streams[horn], "%s has the correct engine and horn" % id)
	if not bus:
		_check(game.audio._wind.stream == preload("res://assets/audio/sedan_tire.wav"), "Metro Taxi uses sedan tire audio")
	var color := RacingGame.PAINTS[1 if bus else 0] as Color
	_check(car._paint_color == color and car._fleet_bodywork.accent.albedo_color == color, "%s enters with its default livery" % id)
	_tap(hud._garage_paint)
	color = RacingGame.PAINTS[2 if bus else 1]
	_check(car._paint_color == color and car._fleet_bodywork.accent.albedo_color == color, "%s Garage paint recolors its livery" % id)
	_tap(hud._garage_kit)
	_check(car._exterior_fitted and car._exterior.get_parent() == car._body and car._exterior.is_visible_in_tree(), "%s Garage kit fits on the destructible body" % id)
	await _verify_orbit(id)
	if not game.free_drive:
		hud._free_drive_button.pressed.emit()
		hud._destination_buttons[DrivingHud.Destination.SUNLIT_ROOM].pressed.emit()
	else:
		hud._drive_button.pressed.emit()
	_check(game.running and game.free_drive and game.car == car, "%s enters Free Drive in the selected finish" % id)
	await _verify_wreck(id)
	_check(car._paint_color == color and car._exterior_fitted, "%s keeps its paint and kit after Reset" % id)
	_return_to_garage()
	return true


func _verify_orbit(id: String) -> void:
	var hud := game.hud
	_tap(hud._orbit_entry)
	await process_frame
	var orbit := hud.orbit
	_check(orbit.is_visible_in_tree(), "%s opens Garage inspection" % id)
	var center := orbit.get_global_rect().get_center()
	var start_yaw: float = orbit.yaw
	var delta := Vector2(orbit.size.x / 12.0, 0.0)
	_touch(center, true)
	for bearing in 12:
		var drag := InputEventScreenDrag.new()
		drag.position = center + delta
		drag.relative = delta
		root.push_input(drag, true)
		game._update_camera(0.0)
		var fits := true
		for corner in 8:
			var point: Vector3 = game.car.global_transform * orbit.bounds.get_endpoint(corner)
			fits = fits and game.camera.is_position_in_frustum(point) and orbit.get_global_rect().has_point(game.camera.unproject_position(point))
		_check(fits, "%s fits the inspection viewport at bearing %d" % [id, bearing])
		_check(is_zero_approx(angle_difference(orbit.yaw, start_yaw - (bearing + 1) * TAU / 12.0)), "%s inspection rotates to bearing %d" % [id, bearing])
	_touch(center + delta, false)
	_tap(hud._orbit_back)


func _verify_wreck(id: String) -> void:
	var hud := game.hud
	var car := game.car
	var reset := hud._wreck_reset_button
	var spawn := game.track.get_spawn_transform()
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12.0, 4.0, 1.0)
	collider.shape = shape
	wall.add_child(collider)
	game.track.add_child(wall)
	wall.global_position = spawn.origin - spawn.basis.z * 19.0 + Vector3.UP * 1.2
	var mesh_before: Dictionary[MeshInstance3D, Mesh] = {}
	var pose_before: Dictionary[MeshInstance3D, Transform3D] = {}
	var wheels_before: Dictionary[Node3D, Vector3] = {}
	for mesh: MeshInstance3D in car._body.find_children("*", "MeshInstance3D", true, false):
		mesh_before[mesh] = mesh.mesh
		pose_before[mesh] = mesh.transform
	for wheel: Node3D in car._wheels:
		wheels_before[wheel] = wheel.position
	await _frames(20)
	Input.action_press("accelerate")
	await _frames(45)
	Input.action_release("accelerate")
	_check(car.grounded and car.speed_kph > 8.0 and game.distance_driven > 0.5 and car.damage == 0.0, "%s accelerates under normal road controls" % id)
	car.linear_velocity = -car.global_basis.z * 40.0
	for frame in 75:
		await physics_frame
		if car.damage >= 1.0:
			break
	_check(car.damage == 1.0 and car._wreck_bodywork != null and game._wreck_elapsed >= 0.0, "%s wrecks on a high-speed wall impact" % id)
	_check(not reset.visible and game._wreck_elapsed < RacingGame.WRECK_PULLBACK_SECONDS, "%s Reset stays hidden during the pullback" % id)
	var fold := 0
	var long_fold := false
	var chassis_length: float = (car._road_hull.shape as BoxShape3D).size.z
	for panel in mesh_before:
		if panel.mesh != mesh_before[panel] and panel.mesh.get_faces() != mesh_before[panel].get_faces():
			fold += 1
			long_fold = long_fold or mesh_before[panel].get_aabb().size.z > chassis_length * 0.8
	var wheel_moved := false
	for wheel in wheels_before:
		wheel_moved = wheel_moved or wheel.position.distance_to(wheels_before[wheel]) > 0.08
	_check(fold > 0 and long_fold and wheels_before.size() == 4 and wheel_moved, "%s folds a full-length shell and displaces a wheel (%d deformed meshes)" % [id, fold])
	await _frames(150)
	var reset_zh := "重生" if OS.has_feature("mobile") else "重生  /  R"
	_check(game._wreck_elapsed >= RacingGame.WRECK_PULLBACK_SECONDS and reset.is_visible_in_tree() and reset.text == reset_zh, "%s offers localized Reset after the pullback" % id)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = reset.get_global_transform_with_canvas() * (reset.size * 0.5)
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		root.push_input(click, true)
	await _frames(12)
	var restored := true
	for panel in mesh_before:
		restored = restored and panel.mesh == mesh_before[panel] and panel.transform.is_equal_approx(pose_before[panel])
	for wheel in wheels_before:
		restored = restored and wheel.position.is_equal_approx(wheels_before[wheel])
	_check(restored and car.damage == 0.0 and game.running and car.global_position.distance_to(spawn.origin) < 2.0 and not reset.visible, "%s Reset restores bodywork, wheels and the live spawn" % id)
	wall.queue_free()


func _return_to_garage() -> void:
	game.hud.pause_requested.emit()
	game.hud.selection_requested.emit()


func _tap(button: Button, left_edge := false) -> void:
	var local := button.size * 0.5
	if left_edge:
		local.x = 25.0
	var point := button.get_global_transform_with_canvas() * local
	_touch(point, true)
	_touch(point, false)


func _touch(point: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = pressed
	root.push_input(touch, true)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
