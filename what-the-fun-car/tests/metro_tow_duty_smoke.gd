extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Tow = preload("res://scripts/metro_tow_duty.gd")

var game: RacingGame
var city: City
var duty: Tow
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-tow-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("flatbed_tow"):
		_tap(hud._vehicle)
	_check(hud._vehicle.text == "Flatbed Tow" and hud._event.text == "Roadside Recovery", "Garage offers the existing Flatbed call")
	_tap(hud._event)
	city = game.track as City
	duty = game.duty as Tow
	if not _check(city != null and duty != null and not game.free_drive and hud._course.text == "Metro City"
		and hud._event.text == Tow.CALL[1] and hud._drive_button.text.begins_with("TAKE JOB"), "Garage Event picker offers the City call"):
		await _finish()
		return
	_tap(hud._drive_button)
	await _frames(25)
	var coupe := duty._items[0]
	var roadside := coupe.global_transform
	var spawn := _point()
	var pickup := Vector2(Tow.PICKUP.x, Tow.PICKUP.z)
	_check(game.running and duty.stage == 0 and _navigation_matches("Disabled coupe", pickup)
		and hud._duty_objective.text == "Back up to the disabled coupe" and hud._work_button.text.begins_with("WINCH") and coupe.is_visible_in_tree(), "City routes to the actual roadside car and offers winch work")
	_press(KEY_N)
	_check(hud._map.nav_path.is_empty() and not city.guidance._chevrons.visible and hud._work_button.visible, "GPS can be turned off while the winch remains available")
	_press(KEY_N)
	_check(_navigation_matches("Disabled coupe", pickup), "Turning GPS back on restores the active call")
	game.car.reset_to(Transform3D(Basis.IDENTITY, Tow.PICKUP + Vector3.UP * 0.76))
	await _frames(25)
	_press(KEY_F)
	_check(duty._phase.is_empty() and duty.stage == 0 and coupe.global_transform == roadside and duty.quality == 1.0
		and _point().distance_to(pickup) < 0.1, "Winch rejects the stopped truck facing the wrong way in the pickup bay")
	game.car.reset_to(duty._pickup_pose.translated_local(Vector3(0, 0.76, -5.0)))
	await _frames(25)
	_tap(hud._work_button)
	_check(game.car.grounded and duty._phase.is_empty() and duty.stage == 0,
		"Winch rejects a correctly facing truck parked beyond cable reach")
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Tow
	coupe = duty._items[0]
	var parked := await _drive(PackedVector2Array([spawn, pickup]), true, true)
	if not _check(parked and _point().distance_to(pickup) < 1.0 and game.distance_driven > 25.0, "Truck reverses from its starting position to the marked pickup (%s)" % _point()):
		await _finish()
		return
	game.car.reset_to(duty._pickup_pose.translated_local(Vector3(0, 0.76, -3.5)))
	await _frames(25)
	_tap(hud._work_button)
	if not _check(duty._phase == "winch" and duty.locked and game.car.freeze, "Work starts the physical winch with the truck aligned 3.5 m short of center"):
		await _finish()
		return
	await _frames(50)
	_check(coupe.global_transform != roadside and duty.stage == 0 and coupe.is_visible_in_tree(), "Same coupe visibly moves up the ramp before the route changes")
	await _frames(65)
	var unload := Tow.UNLOAD_BAY.get_center()
	_check(duty.stage == 1 and duty._load == 1 and duty.work_done == 0 and not game.car.freeze and game.car.center_of_mass.z > 0.35
		and _navigation_matches(Tow.STATION.name, unload) and hud._work_button.text.begins_with("UNLOAD"), "Winch completion loads the truck and points guidance to the actual unload bay")
	var arrow := duty._bays[1].get_node("WorkDirection/Arrow") as MeshInstance3D
	_check(arrow.is_visible_in_tree() and -arrow.global_basis.z.normalized().dot(Vector3.BACK) > 0.99,
		"The active unload arrows point from the road into the station")
	_press(KEY_F)
	_check(duty._phase.is_empty() and duty._load == 1 and not game.finished, "Unloading on the road keeps the original coupe aboard")
	var before_delivery := game.distance_driven
	parked = await _drive(PackedVector2Array([_point(), Vector2(-66.0, 409.0), Vector2(-64.0, 419.0), Vector2(-60.0, 428.0),
		Vector2(-55.0, 432.5), Vector2(-48.0, 434.5), Vector2(-29.0, 434.5), Vector2(-12.0, 434.5),
		Vector2(-7.0, 435.5), Vector2(-3.0, 438.5), Vector2(-0.7, 442.5), Vector2(0.0, 447.5), Vector2(0.0, 457.5)]))
	var station_bay := Tow.Layout.REPAIR_BAY
	station_bay.position += Tow.STATION.entrance
	if not _check(parked and station_bay.encloses(game.car.road_footprint()) and game.distance_driven > before_delivery + 90.0
		and duty._items[0] == coupe and coupe.global_position.distance_to(duty._bed_pose(game.car).origin) < 0.1,
		"Truck drives over two roads and through the real station entrance carrying the same coupe (%s)" % _point()):
		await _finish()
		return
	var positioned := game.car.global_transform
	_check(duty._tow_alignment_failure(game.car).is_empty() and hud._duty_detail.text == "Ready to unload the coupe",
		"An aligned stop near the entrance shows that it can unload onto the paved approach")
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(unload.x, 0.76, Tow.UNLOAD_BAY.end.y - 2.0)))
	await _frames(25)
	_press(KEY_F)
	_check(duty._phase.is_empty() and duty._load == 1 and not game.finished, "The back wall blocks unloading when there is no room behind the truck")
	positioned.basis = positioned.basis.rotated(Vector3.UP, PI)
	game.car.reset_to(positioned)
	await _frames(25)
	_press(KEY_F)
	_check(duty._phase == "unload tow" and not game.finished and duty.work_done == 0, "An aligned truck facing the street can also start unloading")
	await _frames(115)
	var drop := Vector2(coupe.global_position.x, coupe.global_position.z)
	_check(game.finished and duty.completed and duty._load == 0 and duty.work_done == 1 and duty._items[0] == coupe
		and Tow.UNLOAD_BAY.has_point(drop) and coupe.global_position.distance_to(game.car.global_position) > 4.0
		and game.car.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_AUTO, "Duty completes with the same coupe on the floor in the marked bay")
	_check(hud._overlay_kind == "result" and hud._result_title.text == "DUTY LOG" and hud._result_heading.text == Tow.CALL[1].to_upper()
		and game._record.has_section("dispatch/metro_city/flatbed_tow/metro_roadside_recovery_v1"), "City duty has its own ordinary Duty Log and record")
	var completed_duty := duty
	_tap(hud._retry_button)
	await _frames(25)
	duty = game.duty as Tow
	_check(game.running and not is_instance_valid(completed_duty) and duty.stage == 0 and duty._load == 0 and duty.quality == 0.0
		and duty._items[0].global_transform == roadside and duty._bays.size() == 2 and _point().distance_to(spawn) < 0.1
		and game.lap_time < 1.0 and game.car.damage == 0.0 and _navigation_matches("Disabled coupe", pickup), "Retry resets coupe, bay, truck, clock and guidance")
	_press(KEY_P)
	_tap(hud._pause_garage)
	_tap(hud._event, 0.10)
	_check(not game.track is City and not game.duty is Tow and hud._event.text == "Roadside Recovery", "Change Event returns to the two distinct Flatbed calls")
	_tap(hud._free_drive_button)
	_tap(hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	await _frames(15)
	duty = game.duty as Tow
	city = game.track as City
	_check(game.running and game.free_drive and city != null and duty != null and duty.shift_seed >= 0
		and duty.stage == 0 and _navigation_matches("Disabled coupe", Vector2(duty.target_position.x, duty.target_position.z)),
		"Flatbed Free Drive opens with a seeded call and guides to the disabled coupe")
	await _finish()


func _navigation_matches(name: String, target: Vector2) -> bool:
	var hud := game.hud
	var path: PackedVector2Array = hud._map.nav_path
	return city.nav_target_name == name and city.nav_target_pos == target and hud._duty_panel.visible and hud._metro_nav_panel.visible \
		and hud._metro_target_label.text == name and not hud._metro_mode_button.visible and path.size() > 1 and path[-1] == target \
		and city.guidance._path == path and city.guidance._destination.position.is_equal_approx(Vector3(target.x, 0.0, target.y))


func _drive(points: PackedVector2Array, reverse := false, check_moving := false) -> bool:
	var curve := Curve2D.new()
	for point in points:
		curve.add_point(point)
	var length := curve.get_baked_length()
	var direction := -1.0 if reverse else 1.0
	var braking := false
	var collision := false
	for frame in 2800:
		var point := _point()
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(offset + 4.2, length), true)
		var car := game.car
		var forward := Vector2(-car.global_basis.z.x, -car.global_basis.z.z)
		var steering := clampf((forward * direction).angle_to(point.direction_to(aim)) * direction * 3.1, -1.0, 1.0)
		_clear_inputs()
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		braking = braking or remaining <= 0.55
		var speed := car.speed_kph / 3.6
		var requested_speed := 4.0 if remaining > 5.0 else 2.2
		if braking:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("reverse" if reverse else "accelerate", clampf((requested_speed - speed) * 0.9, 0.01, 1.0))
		elif speed > requested_speed + 0.3:
			Input.action_press("brake", 0.2)
		await process_frame
		collision = collision or car.obstacle_contact
		if check_moving and remaining < 1.1 and car.speed_kph > 1.0:
			_press(KEY_F)
			_check(duty._phase.is_empty() and duty._load == 0 and duty.detail == "Stop before operating the winch", "Moving truck near the aligned pickup cannot winch")
			check_moving = false
		if braking and car.grounded and car.speed_kph < 0.25:
			_clear_inputs()
			await _frames(6)
			return not collision and not check_moving
	_clear_inputs()
	return false


func _point() -> Vector2:
	return Vector2(game.car.global_position.x, game.car.global_position.z)


func _clear_inputs() -> void:
	for action in RacingGame.DRIVE_ACTIONS:
		Input.action_release(action)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button, relative_x := 0.5) -> void:
	var rect := button.get_global_rect()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = rect.position + rect.size * Vector2(relative_x, 0.5)
		event.pressed = pressed
		root.push_input(event, true)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + label)
	return condition


func _finish() -> void:
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro tow duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
