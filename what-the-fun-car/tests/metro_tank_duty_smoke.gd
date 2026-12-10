extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const TankDuty = preload("res://scripts/metro_tank_duty.gd")
const Building = preload("res://scripts/breakable_building.gd")
const Driver = preload("res://tools/circuit_driver.gd")

var game: RacingGame
var city: City
var duty: TankDuty
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-tank-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("parade_tank"):
		_tap(hud._vehicle)
	_check(hud._vehicle.text == "Parade Tank" and hud._event.text == "Heritage Display", "Garage still offers the coastal Parade Tank duty")
	_tap(hud._event)
	city = game.track as City
	duty = game.duty as TankDuty
	if not _check(city != null and duty != null and hud._course.text == "Metro City"
		and hud._event.text == TankDuty.CALL[1] and hud._drive_button.text.begins_with("TAKE JOB"), "Garage Event offers the tank range in Metro City"):
		await _finish()
		return
	_tap(hud._drive_button)
	await _frames(25)
	var a := duty._targets[0]
	var b := duty._targets[1]
	_check(game.running and game.car.grounded and duty.work_done == 0 and hud._work_button.text.begins_with("FIRE")
		and hud._duty_detail.text == "Two hits per building" and hud._duty_progress.text.begins_with("Targets damaged  ·  0 / 2")
		and _navigation_matches(TankDuty.TARGETS[0].caption) and duty._signs.all(func(sign: Label3D) -> bool: return sign.is_visible_in_tree())
		and Roads.district_at(_point(a.global_position)) == "Transit Quarter" and Roads.district_at(_point(b.global_position)) == "Transit Quarter",
		"Range starts grounded with two marked buildings in the original Transit Quarter")
	_press(KEY_N)
	_check(hud._map.nav_path.is_empty() and not city.guidance._destination.visible and hud._work_button.visible, "Turning off GPS keeps the fire control available")
	_press(KEY_N)
	_check(_navigation_matches(TankDuty.TARGETS[0].caption), "Turning GPS on restores the marked target")

	game.car.reset_to(TankDuty.spawn_transform().translated(Vector3.UP * 5.0))
	await _frames(3)
	_press(KEY_F)
	_check(not game.car.grounded and duty._weapons._projectiles.is_empty() and duty.quality == 0.0
		and hud._duty_detail.text == "Fire from the ground", "Airborne work input does not fire or change progress")
	game.car.reset_to(Transform3D(Basis.IDENTITY, TankDuty.RANGE_START))
	await _frames(25)
	var unrelated := city.get_node("CityBuildings/CityBuilding_153") as Building
	_press(KEY_F)
	await _frames(15)
	_check(city._next_impact_burst > 0 and unrelated._cannon_hits == 0 and unrelated.damage_stage == 0 and duty.work_done == 0
		and duty.quality == 1.0 and duty._hits == PackedInt32Array([0, 0]) and hud._work_button.visible
		and hud._duty_detail.text == "Missed target · Try again", "A real shot into an unmarked building gives feedback and allows retry without damage or progress")

	game.car.reset_to(TankDuty.spawn_transform())
	await _frames(25)
	_press(KEY_F)
	_check(duty._weapons._projectiles.size() == 1 and duty._weapons._muzzle_flash.visible and game.audio._cannon.playing,
		"Desktop F fires the tank’s visible cannon")
	await _frames(12)
	_check(a._cannon_hits == 1 and b._cannon_hits == 0 and duty._hits == PackedInt32Array([1, 0]) and duty.work_done == 0
		and hud._duty_detail.text == "Direct hit  ·  1 / 2", "First actual hit updates the hit count for building A")
	_tap(hud._work_button)
	await _frames(12)
	_check(_visibly_damaged(a) and b.damage_stage == 0 and duty.work_done == 1 and not game.finished
		and _navigation_matches(TankDuty.TARGETS[1].caption) and hud._duty_progress.text.begins_with("Targets damaged  ·  1 / 2"),
		"Touch FIRE visibly damages only building A and points the map to building B")
	var travelled := game.distance_driven
	var parked := await _drive(PackedVector2Array([_point(game.car.global_position), Vector2(123.5, -440.0), Vector2(126.5, -437.0),
		Vector2(131.0, -436.0), Vector2(152.0, -436.0), Vector2(157.5, -434.5), Vector2(160.4, -430.5), Vector2(160.4, -426.8)]))
	if not _check(parked and game.distance_driven > travelled + 40.0 and game.car.damage == 0.0,
		"The tank drives the original North Ring to line up at the second building"):
		await _finish()
		return
	_press(KEY_F)
	await _frames(12)
	_tap(hud._work_button)
	await _frames(12)
	_check(_visibly_damaged(b) and a._cannon_hits == 2 and b._cannon_hits == 2 and duty.work_done == 2 and not game.finished
		and hud._work_button.text.begins_with("HAND OVER") and duty._handover_bay.is_visible_in_tree() and _navigation_matches("Range Handover"),
		"Two hits visibly damage the second building and unlock handover")
	_press(KEY_F)
	_check(not game.finished and duty.detail == "Stop in the marked bay", "Handover at the second façade points the player back to the marked bay")
	parked = await _drive(PackedVector2Array([_point(game.car.global_position), _point(TankDuty.HANDOVER)]), true)
	_check(parked and _point(game.car.global_position).distance_to(_point(TankDuty.HANDOVER)) < 1.0, "The tank backs away from the target and parks in the handover bay")
	game.car.reset_to(duty._handover_bay.global_transform.translated_local(Vector3(2.15, 0.76, 1.9)))
	await _frames(25)
	_check(game.car.grounded and _point(game.car.global_position).distance_to(_point(TankDuty.HANDOVER)) > 2.7,
		"The tank is parked near a corner of the painted bay")
	_tap(hud._work_button)
	_check(game.finished and duty.completed and hud._result_title.text == "DUTY LOG" and hud._result_heading.text == TankDuty.CALL[1].to_upper()
		and hud._result_splits[0].text == "Targets damaged  ·  2 / 2" and hud._result_splits[1].text == "Misses  ·  1"
		and game._record.has_section("dispatch/metro_city/parade_tank/north_ring_range_v1"), "Touch handover at the painted corner records completed damage and misses in the Duty Log")
	var old_duty := duty
	_tap(hud._retry_button)
	await _frames(25)
	duty = game.duty as TankDuty
	_check(game.running and not is_instance_valid(old_duty) and duty.work_done == 0 and duty.quality == 0.0 and duty._hits == PackedInt32Array([0, 0])
		and a.damage_stage == 0 and b.damage_stage == 0 and a.damage_art == null and b.damage_art == null and a._cannon_hits == 0 and b._cannon_hits == 0
		and _projectile_effects_clear() and not duty._handover_bay.visible and _navigation_matches(TankDuty.TARGETS[0].caption),
		"Retry repairs both original buildings, clears effects, and restores the first objective")
	_press(KEY_F)
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as TankDuty
	_check(_projectile_effects_clear() and duty._hits == PackedInt32Array([0, 0]) and a.damage_stage == 0,
		"Retry while firing removes the projectile before it can affect the new attempt")
	await _finish()


func _drive(points: PackedVector2Array, reverse := false) -> bool:
	var path := Curve2D.new()
	for point in points:
		path.add_point(point)
	var length := path.get_baked_length()
	var braking := false
	var car := game.car
	var direction := -1.0 if reverse else 1.0
	for frame in 1500:
		var point := _point(car.global_position)
		var offset := path.get_closest_offset(point)
		var aim := path.sample_baked(minf(offset + 3.0, length))
		var heading := _point(-car.global_basis.z) * direction
		var steering := clampf(heading.angle_to(point.direction_to(aim)) * direction * 3.4, -1.0, 1.0)
		Driver.release()
		Input.action_release("reverse")
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		var remaining := length - offset
		braking = braking or remaining <= 0.65
		var speed := car.speed_kph / 3.6
		var goal_speed := 3.2 if remaining > 5.0 else 1.5
		if braking:
			Input.action_press("brake")
		elif speed < goal_speed:
			Input.action_press("reverse" if reverse else "accelerate", clampf((goal_speed - speed) * 0.8, 0.04, 1.0))
		elif speed > goal_speed + 0.3:
			Input.action_press("brake", 0.16)
		await process_frame
		if braking and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			return true
	Driver.release()
	Input.action_release("reverse")
	return false


func _visibly_damaged(building: Building) -> bool:
	return building.damage_stage == 1 and building.damage_art != null and building.damage_art.get_child_count() > 0 and building.damage_art.is_visible_in_tree()


func _navigation_matches(caption: String) -> bool:
	var hud := game.hud
	var point := _point(duty.target_position)
	var path: PackedVector2Array = hud._map.nav_path
	return city.nav_target_name == caption and city.nav_target_pos == point and hud._duty_panel.visible and not hud._metro_mode_button.visible \
		and hud._metro_target_label.text == caption and not path.is_empty() and path[-1] == point \
		and city.guidance._destination.visible and _point(city.guidance._destination.position) == point


func _projectile_effects_clear() -> bool:
	return duty._weapons._projectiles.is_empty() and not duty._weapons._muzzle_flash.visible \
		and duty._weapons._shells.multimesh.visible_instance_count == 0 and city._next_impact_burst == 0 and city._next_crash_burst == 0


func _point(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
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
	print("Metro tank duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
