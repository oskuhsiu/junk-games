extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Ambulance = preload("res://scripts/metro_ambulance_duty.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/circuit_driver.gd")
const RECORD := "dispatch/metro_city/ambulance/" + Ambulance.CALL[0]
const PULL_IN := [Vector2(-322, 157.6), Vector2(-316, 158.2), Vector2(-311, 161.0), Vector2(-306, 166.2), Vector2(-303.4, 168.8)]
const PULL_OUT := [Vector2(-294, 169.0), Vector2(-291, 168.3), Vector2(-286, 163.0), Vector2(-281, 158.3), Vector2(-270, 157.6)]
const SHORT_ROUTE := [
	Vector2(-254.0, 157.6), Vector2(-246.0, 158.3), Vector2(-242.1, 161.0), Vector2(-240.9, 166.0),
	Vector2(-241.1, 190.0), Vector2(-241.0, 225.0), Vector2(-241.1, 288.0), Vector2(-240.0, 305.0),
	Vector2(-236.6, 311.4), Vector2(-230.4, 315.1), Vector2(-221.0, 316.5),
]
const WIDE_ROUTE := [
	Vector2(-235.0, 157.6), Vector2(-161.0, 157.6), Vector2(-147.0, 158.6), Vector2(-140.0, 161.1),
	Vector2(-136.0, 166.0), Vector2(-135.6, 178.0), Vector2(-132.0, 236.0), Vector2(-131.2, 281.0),
	Vector2(-132.5, 292.0), Vector2(-136.0, 297.5), Vector2(-144.8, 301.9), Vector2(-191.0, 316.2),
	Vector2(-202.0, 317.0),
]

var game: RacingGame
var city: City
var duty: Ambulance
var checks := 0
var failures := 0
var _impact_speed := 0.0
var _edges := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-ambulance-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	var hud := game.hud
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("ambulance"):
		_tap(hud._vehicle)
	_check(hud._vehicle.text == "Ambulance" and hud._event.text == "Smooth Transfer", "Garage keeps the coastal ambulance call")
	_tap(hud._event)
	city = game.track as City
	duty = game.duty as Ambulance
	if not _check(city != null and duty != null and hud._course.text == "Metro City" and hud._event.text == Ambulance.CALL[1]
		and hud._drive_button.text.begins_with("TAKE CALL"), "Garage Event offers the Metro ambulance call"):
		await _finish()
		return
	_tap(hud._drive_button)
	await _frames(25)
	_check(_pickup_ready(), "Taking the City call marks the pickup and shows the waiting patient")
	var bay_half := Vector2(Ambulance.BAY_SIZE.y, Ambulance.BAY_SIZE.x) * 0.5
	var bay_center := _flatten(Ambulance.PICKUP)
	var off_street := true
	for x: float in [-bay_half.x, bay_half.x]:
		for y: float in [-bay_half.y, bay_half.y]:
			var corner := bay_center + Vector2(x, y)
			off_street = off_street and Roads.distance_to_roads(corner).dist_asphalt > 0.0 and Ambulance.PICKUP_APRON.has_point(corner)
	var market_stop: Dictionary = Roads.bus_stop_anchors().filter(func(anchor: Dictionary) -> bool: return anchor.id == "old_town_market")[0]
	_check(off_street and not Ambulance.PICKUP_APRON.grow(5.5).has_point(market_stop.curb_pos)
		and Ambulance.PICKUP_APRON.has_point(_flatten(duty._world._patient.global_position)), "The pickup bay and stretcher sit together on a dedicated pullout clear of the road and bus stop")
	_check(is_equal_approx(Roads.edge_between("old_shortcut_n", "old_alley_w").width, 7.6)
		and is_equal_approx(Roads.edge_between("old_north", "old_lane_t").width, 14.0)
		and is_equal_approx(Roads.edge_between("old_shortcut_n", "old_north").width, 18.0), "Short and wide choices use distinct original roads")
	game.car.reset_to(duty._pickup_bay.global_transform.translated(Vector3(0.0, 0.76, -10.0)))
	await _frames(25)
	_press(KEY_F)
	_check(duty.stage == Ambulance.Phase.PICKUP and not duty.locked and Roads.distance_to_roads(_point()).dist_asphalt < 0.0
		and hud._duty_detail.text == "Pull up by the medical bay", "Stopping on the road beside the apron cannot pick up the patient")
	game.car.reset_to(Transform3D(Basis.IDENTITY, Ambulance.HOSPITAL + Vector3.UP * 0.76))
	await _frames(25)
	_press(KEY_F)
	game.car.collision_event.emit(5.0, Vector3.RIGHT)
	await _frames(5)
	_check(duty.stage == Ambulance.Phase.PICKUP and not game.finished and duty.quality == 0.0
		and not duty._world._handoff.visible, "Work at an early hospital arrival and an unloaded impact leave the call unchanged")
	game.car.reset_to(duty._pickup_bay.global_transform.translated_local(Vector3(0.0, 0.76, 6.1)))
	await _frames(25)
	_check(hud._duty_detail.text == "Ready to pick up", "The ambulance can take the patient near the back edge of the bay")
	_tap(hud._work_button)
	_check(duty.locked and duty.stage == Ambulance.Phase.PICKUP, "The edge position starts the stretcher transfer")
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Ambulance
	if not await _pick_up(true, 4.25):
		await _finish()
		return
	var carried_from := game.distance_driven
	var combined := await _hit_barrier(true)
	_check(combined and duty.quality == 1.0, "A hard brake and physical impact in the same event produce one visible warning (impact %.1f m/s, quality %d)" % [_impact_speed, duty.quality])
	var first_leg: Array = SHORT_ROUTE.slice(0, 5)
	if not _check(await _drive(first_leg), "Driver enters the narrow passage and parks on its straight section (%s)" % _point()):
		await _finish()
		return
	_check(await _hard_brake() and duty.quality == 2.0, "A later full brake held until stopped produces one new warning")
	if not _check(await _drive(SHORT_ROUTE.slice(5, 6)), "Driver continues through the narrow passage (%s)" % _point()):
		await _finish()
		return
	var impact := await _hit_barrier(false)
	_check(impact and duty.quality == 3.0, "A physical impact without braking produces one warning (impact %.1f m/s, quality %d)" % [_impact_speed, duty.quality])
	if not await _deliver(SHORT_ROUTE.slice(6), 3, true):
		await _finish()
		return
	var short_distance := game.distance_driven - carried_from
	var rough_time := game.lap_time
	_check(_edges.has("old_alley_w__old_alley_e") and _edges.has("old_shortcut_s__old_offset_e") and _record_matches(3, rough_time), "The short run covers Market Passage and Crooked Street, and saves both result metrics")
	if not await _retry() or not await _pick_up():
		await _finish()
		return
	carried_from = game.distance_driven
	if not await _deliver(WIDE_ROUTE, 0):
		await _finish()
		return
	var wide_distance := game.distance_driven - carried_from
	var wide_time := game.lap_time
	_check(_edges.has("old_north__old_shortcut_n") and _edges.has("old_lane_t__old_south_e") and not _edges.has("old_alley_w__old_alley_e")
		and wide_distance > short_distance + 70.0 and _record_matches(0, wide_time) and wide_time > rough_time,
		"Wide route is longer (%.1f m vs %.1f m) and the slower smooth run wins (%.2f s vs %.2f s)" % [wide_distance, short_distance, wide_time, rough_time])
	if not await _retry() or not await _pick_up() or not await _deliver(SHORT_ROUTE, 0):
		await _finish()
		return
	_check(game.lap_time < wide_time and _record_matches(0, game.lap_time), "A smooth shortcut wins the equal-quality time comparison")
	print("Metro ambulance routes: rough short %.1f m in %.2f s, calm wide %.1f m in %.2f s, calm short in %.2f s" % [short_distance, rough_time, wide_distance, wide_time, game.lap_time])
	if not await _retry():
		await _finish()
		return
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._duty_objective.text == "接送病患" and hud._duty_progress.text.contains("不平穩次數"), "Traditional Chinese pickup and quality are readable")
	_press(KEY_P)
	_tap(hud._pause_garage)
	_tap(hud._event, 0.10)
	_check(not game.track is City and hud._event.text == "平穩接送", "Previous Event still returns to Smooth Transfer")
	_tap(hud._free_drive_button)
	_tap(hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	await _frames(15)
	_check(game.running and game.free_drive and game.track is City and game.duty is Ambulance and game.duty.shift_seed >= 0
		and hud._duty_panel.visible and hud._work_button.visible, "Metro Free Drive starts a generated transfer in the ambulance")
	await _finish()


func _pickup_ready() -> bool:
	return game.running and duty.stage == Ambulance.Phase.PICKUP and duty.quality == 0.0 and duty._world._patient.visible \
		and not duty._world._handoff.visible and not duty._route_signs.visible and game.hud._work_button.text.begins_with("PICK UP") \
		and _navigation_matches(Ambulance.PICKUP_NAME, Ambulance.PICKUP)


func _pick_up(check_moving := false, stop_short := 0.0) -> bool:
	var pickup := _flatten(Ambulance.PICKUP)
	var parked := await _drive(PULL_IN + [pickup + Vector2.LEFT * stop_short], check_moving)
	var distance := _point().distance_to(pickup)
	if not _check(parked and game.hud._duty_detail.text == "Ready to pick up"
		and (stop_short == 0.0 or (distance > 4.0 and distance < 5.5)),
		"Driver parks at the patient bay (%s)" % _point()):
		return false
	var patient := duty._world._patient
	var waiting := patient.global_position
	_tap(game.hud._work_button)
	await _frames(24)
	var loading := patient.global_position
	_press(KEY_F)
	if not _check(duty.stage == Ambulance.Phase.PICKUP and duty.locked and game.car.freeze and patient.visible
		and loading.distance_to(waiting) > 0.5 and patient.global_position.is_equal_approx(loading)
		and city.nav_target_pos == pickup and game.hud._duty_detail.text == "Loading the patient",
		"Work rolls the same stretcher from the pickup tent before switching routes. A second press has no effect"):
		return false
	await _finish_patient_transfer()
	_edges.clear()
	if not _check(duty.stage == Ambulance.Phase.TRANSFER and not patient.visible and not game.car.freeze and duty._route_signs.visible
		and duty._route_signs.get_child_count() == 2 and _navigation_matches(Ambulance.HOSPITAL_NAME, Ambulance.HOSPITAL)
		and game.hud._duty_detail.text == Ambulance.ROUTE_DIRECTIONS and game.hud._duty_detail.get_line_count() == 2
		and game.hud._duty_progress.get_line_count() == 1 and game.hud._work_button.text.begins_with("HAND OFF"),
		"Touch pickup loads the patient and shows both routes to one hospital in the HUD and City"):
		return false
	return _check(await _drive(PULL_OUT) and Roads.distance_to_roads(_point()).dist_asphalt < 0.0,
		"The ambulance drives out of the apron and rejoins the street with the patient aboard (%s)" % _point())


func _deliver(route: Array, rough_events: int, check_moving := false) -> bool:
	if not _check(await _drive(route + [_flatten(Ambulance.HOSPITAL)], check_moving) and game.hud._duty_detail.text == "Ready to hand off",
		"Driver parks inside the shared hospital bay (%s)" % _point()):
		return false
	var patient := duty._world._patient
	_press(KEY_F)
	var departing := patient.global_position
	await _frames(24)
	var rolling := patient.global_position
	_press(KEY_F)
	if not _check(duty.stage == Ambulance.Phase.TRANSFER and duty.locked and game.car.freeze and not game.finished
		and patient.visible and rolling.distance_to(departing) > 0.5 and patient.global_position.is_equal_approx(rolling)
		and game.hud._duty_detail.text == "Handing off the patient",
		"Work rolls the original stretcher toward the hospital before the Duty Log. A second press has no effect"):
		return false
	await _finish_patient_transfer()
	var hud := game.hud
	return _check(game.finished and duty.completed and patient.visible and patient.global_position.is_equal_approx(duty._world._handoff.global_position)
		and duty.work_done == 1
		and duty.quality == rough_events and hud._result_title.text == "DUTY LOG" and hud._result_splits[0].text == "Patient delivered"
		and hud._result_splits[1].text == "Rough events  ·  %d" % rough_events and hud._result_time.text == hud.format_time(game.lap_time),
		"A stopped handoff opens Duty Log with %d rough events and elapsed time" % rough_events)


func _finish_patient_transfer() -> void:
	for frame in 360:
		if not duty.locked:
			await _frames(3)
			return
		await process_frame


func _retry() -> bool:
	var old_duty := duty
	_tap(game.hud._retry_button)
	await _frames(25)
	duty = game.duty as Ambulance
	return _check(not is_instance_valid(old_duty) and _pickup_ready() and game.lap_time < 1.0 and _point().distance_to(_flatten(Ambulance.START)) < 0.1,
		"Retry restores the patient, starting road, clock, score and route choices")


func _record_matches(rough: int, elapsed: float) -> bool:
	var saved := ConfigFile.new()
	return saved.load(game.record_path) == OK and saved.get_value(RECORD, "quality", -1) == rough \
		and is_equal_approx(saved.get_value(RECORD, "elapsed_seconds", -1.0), elapsed) \
		and game.hud._result_best.text.begins_with("NEW BEST")


func _navigation_matches(caption: String, target: Vector3) -> bool:
	var point := _flatten(target)
	var path: PackedVector2Array = game.hud._map.nav_path
	return city.nav_target_name == caption and city.nav_target_pos == point and game.hud._metro_target_label.text == caption \
		and path.size() > 1 and path[-1] == point and city.guidance._destination.visible and _flatten(city.guidance._destination.position) == point


func _hit_barrier(brake: bool) -> bool:
	if not await _reach_rough_speed():
		return false
	var car := game.car
	var barrier := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 2.5, 0.18)
	collision.shape = shape
	barrier.add_child(collision)
	root.add_child(barrier)
	var forward := -car.global_basis.z.slide(Vector3.UP).normalized()
	barrier.global_transform = Transform3D(Basis.looking_at(forward), car.global_position + forward * 2.78)
	_impact_speed = 0.0
	car.collision_event.connect(func(impact: float, _direction: Vector3) -> void: _impact_speed = maxf(impact, _impact_speed), CONNECT_ONE_SHOT)
	if brake:
		Input.action_press("brake")
	await _frames(30)
	var sampled_brake := duty._hard_brake_held
	var warning := game.hud._duty_objective.text.begins_with("Rough ride")
	Driver.release()
	barrier.queue_free()
	await _frames(12)
	return _impact_speed > Ambulance.ROUGH_IMPACT_SPEED and warning and sampled_brake == brake


func _hard_brake() -> bool:
	if not await _reach_rough_speed():
		return false
	Input.action_press("brake")
	await _frames(55)
	Driver.release()
	return game.car.speed_kph < 1.0 and game.hud._duty_objective.text.begins_with("Rough ride")


func _reach_rough_speed() -> bool:
	Input.action_press("accelerate_max")
	for frame in 180:
		await process_frame
		if game.car.speed_kph >= 29.0:
			Driver.release()
			return true
	Driver.release()
	return false


func _drive(points: Array, check_moving := false) -> bool:
	var curve := Curve2D.new()
	curve.add_point(_point())
	for point: Vector2 in points:
		curve.add_point(point)
	var length := curve.get_baked_length()
	var braking := false
	var collision := false
	var stage := duty.stage
	for frame in 5400:
		var car := game.car
		var point := _point()
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(offset + 4.2, length), true)
		var steering := clampf(_flatten(-car.global_basis.z).angle_to(point.direction_to(aim)) * 3.1, -1.0, 1.0)
		var speed := car.speed_kph / 3.6
		var requested_speed := 5.3 if remaining > 6.0 else 1.85
		braking = braking or remaining <= 0.55
		Driver.release()
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		if braking:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("accelerate", clampf((requested_speed - speed) * 0.9, 0.01, 1.0))
		elif speed > requested_speed + 0.3:
			Input.action_press("brake", 0.2)
		await process_frame
		collision = collision or car.obstacle_contact
		if frame % 15 == 0:
			_edges[Roads.distance_to_roads(_point()).edge.id] = true
		if check_moving and remaining < 1.4 and car.speed_kph > 1.0:
			_press(KEY_F)
			_check(duty.stage == stage and not duty.completed, "Work while moving through the bay leaves the patient stage unchanged")
			check_moving = false
		if braking and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			await _frames(6)
			return not collision and not check_moving
	Driver.release()
	return false


func _point() -> Vector2:
	return _flatten(game.car.global_position)


func _flatten(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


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
	Driver.release()
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro ambulance duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
