extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 3
const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Refuse = preload("res://scripts/metro_refuse_duty.gd")
const Driver = preload("res://tools/road_input.gd")

var game: RacingGame
var duty: Refuse
var city: City
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-refuse-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	var hud := game.hud
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("refuse_truck"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == Refuse.TITLE, "Garage offers " + Refuse.TITLE)
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	duty = game.duty as Refuse
	city = game.track as City
	if not _check(game.running and not game.free_drive and city != null and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(25)
	await _check_shift()
	await _finish()


func _check_shift() -> void:
	var hud := game.hud
	_check(game.running and _navigation(0, [0, 1, 2, 3]) and _has_progress(0, 0) and hud._work_button.text.begins_with("LIFT BIN"),
		"Taking the job shows all three pickup points, the transfer station and empty progress")
	var closest_markers := INF
	for first in Refuse.STOPS.size():
		for second in range(first + 1, Refuse.STOPS.size()):
			closest_markers = minf(closest_markers, hud._map._map_point(_bay_point(first)).distance_to(hud._map._map_point(_bay_point(second))))
	_check(closest_markers >= 3.6, "All stop markers have separate minimap centers (closest pair %.2f px apart)" % closest_markers)
	for index in Refuse.STOPS.size():
		var stop: Array = Refuse.STOPS[index]
		var route := Roads.distance_to_roads(_bay_point(index))
		_check(route.edge.id == Roads.edge_between(stop[0], stop[1]).id and city.district_at(_bay_point(index)) == "Old Town Alleys",
			"Stop %d uses its original Old Town road (%s)" % [index + 1, city.district_at(_bay_point(index))])
	var directions := duty.find_children("WorkDirection", "Node3D", true, false)
	_check(directions.size() == Refuse.STOPS.size() and directions.all(func(marking: Node3D) -> bool:
		return marking.is_visible_in_tree() and marking.get_child_count() == 2), "Every lift and transfer bay has two visible approach arrows")
	_press(KEY_F)
	_check(not duty.locked and duty._collected.is_empty() and duty.quality == 0, "Work away from a stop leaves the equipment and counters idle")
	if not _check(await _drive_to(0, [], false, true), "Drive from the normal spawn and park at the first bin"):
		return
	var bay := duty._bays[0].global_transform
	game.car.reset_to(bay.translated_local(Vector3(-1.7, 0.76, 2.3)))
	await _frames(25)
	_tap(hud._work_button)
	_check(game.car.grounded and not duty.locked and duty._collected.is_empty(), "Work rejects a stopped truck beyond the side of the bay")
	game.car.reset_to(bay.translated_local(Vector3(0, 0.76, 0)).rotated_local(Vector3.UP, PI))
	await _frames(25)
	_check(hud._duty_detail.text.ends_with("Park facing the arrow"), "Parking backwards shows the required heading before Work")
	_tap(hud._work_button)
	_check(game.car.grounded and not duty.locked and duty._collected.is_empty() and duty.quality == 0
		and hud._duty_detail.text.ends_with("Park facing the arrow"), "Work explains the wrong direction without a penalty")
	_press(KEY_L)
	await _frames(2)
	_check(city.nav_target_pos == _bay_point(1) and hud._duty_objective.text == "Market Bin 1" and hud._duty_detail.text.ends_with("Park facing the arrow"),
		"The heading hint follows the parked bin even when GPS points elsewhere")
	game.car.reset_to(bay.translated_local(Vector3(-0.35, 0.76, 3.10)).rotated_local(Vector3.UP, deg_to_rad(31.0)))
	await _frames(25)
	var bin_position := duty._items[0].global_position
	var retracted_tip := game.car.work_tip_world()
	_press(KEY_F)
	await _frames(45)
	_check(duty.locked and duty.detail == "Lift and compact" and duty._items[0].global_position.y > bin_position.y + 1.05
		and game.car.work_tip_world().distance_to(retracted_tip) > 0.35 and duty._tool_samples.has("bin_compact"),
		"F visibly lifts the bin and operates the compactor from the edge of the marked bay")
	await _frames(65)
	_check(duty._collected == [0] and not duty._items[0].visible and _has_progress(1, 0) and _navigation(1, [1, 2, 3]),
		"The lifted bin counts once and Route Assist moves to bin two")
	_tap(hud._work_button)
	_check(not duty.locked and duty._collected == [0] and _has_progress(1, 0), "Work at a collected bin does not count it again")
	if not _check(await _drive_to(1), "The loaded truck drives and parks at the second bin"):
		return
	_tap(hud._work_button)
	await _frames(110)
	_check(duty._collected == [0, 1] and _has_progress(2, 0) and _navigation(3, [2, 3]) and not hud._metro_mode_button.visible and hud._work_button.text.begins_with("UNLOAD"),
		"Touch work fills the two-bin body and makes the transfer station active")
	var corner := [Vector2(-302.9, 278.0), Vector2(-301.0, 292.0), Vector2(-298.7, 300.0), Vector2(-294.6, 305.8), Vector2(-288.5, 310.0)]
	if not _check(await _drive_to(2, corner), "Drive the loaded truck around the Lantern Street turn to the third bin"):
		return
	bin_position = duty._items[2].global_position
	_press(KEY_F)
	await _frames(22)
	_check(duty.quality == 1 and duty._collected == [0, 1] and duty._items[2].visible and duty._items[2].global_position == bin_position
		and hud._duty_detail.text.ends_with("Body full · empty at transfer") and _has_progress(2, 0) and _navigation(3, [2, 3]),
		"One full-load attempt shows the transfer hint and leaves the third bin in place")
	var crooked_street := [Vector2(-236.7, 315.6), Vector2(-202.4, 319.3), Vector2(-195.0, 319.8), Vector2(-188.9, 318.0)]
	if not _check(await _drive_to(3, crooked_street), "Drive the full truck into the marked transfer bay"):
		return
	_press(KEY_F)
	await _frames(40)
	_check(duty.locked and duty._waste[0].visible and duty._waste[1].visible and duty.work_done == 0 and not game.finished,
		"The transfer visibly tips the waste while completion waits for unload")
	await _frames(43)
	_check(not duty.locked and _has_progress(0, 2) and _navigation(2, [2, 3]) and not game.finished,
		"The first transfer clears the load and routes back to the final bin")
	var return_street := crooked_street.duplicate()
	return_street.reverse()
	if not _check(await _drive_to(2, return_street, true), "Drive back to the third bin and park aligned"):
		return
	_tap(hud._work_button)
	await _frames(110)
	_check(duty._collected == [0, 1, 2] and not duty._items[2].visible and _has_progress(1, 2) and _navigation(3, [3]) and not game.finished,
		"Collecting the final bin still requires delivery at the station")
	if not _check(await _drive_to(3, crooked_street), "Return to the station with the last bin"):
		return
	_tap(hud._work_button)
	await _frames(83)
	_check(game.running and not game.finished and duty.completed and duty._load == 0 and duty._waste[2].visible
		and hud._duty_progress.text == "3/3 delivered   /   1 full-load attempt",
		"Only the final unload reports three deliveries and one full-load attempt")
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Refuse
	city = game.track as City
	_check(game.running and not game.finished and duty.stage == 0 and duty.quality == 0 and duty._collected.is_empty() and not duty.locked
		and _has_progress(0, 0) and _navigation(0, [0, 1, 2, 3]) and _point().distance_to(_xz(Refuse.spawn_transform().origin)) < 0.15,
		"Restart resets the truck, counters, route and spawn")
	for index in Refuse.TRANSFER:
		_check(duty._items[index].visible and duty._items[index].position.is_equal_approx(Vector3(1.5, 0, 2.9)) and not duty._waste[index].visible,
			"Restart restores bin %d and clears the transfer hopper" % [index + 1])

	_tap(hud._metro_mode_button)
	_check(_navigation(1, [0, 1, 2, 3]) and _has_progress(0, 0) and duty.stage == 0,
		"Next Stop selects the second bin without collecting it")
	_press(KEY_L)
	_press(KEY_L)
	_check(_navigation(0, [0, 1, 2, 3]), "An empty truck cycles past the transfer station")
	await _park_at(2)
	_check(hud._duty_objective.text == "Market Bin 3" and hud._duty_detail.text.ends_with("Ready to lift")
		and city.nav_target_pos == _bay_point(0), "The HUD identifies the parked bin while the GPS keeps its selection")
	_press(KEY_F)
	await _frames(30)
	_press(KEY_L)
	_check(duty.locked and _navigation(2, [0, 1, 2, 3]) and not hud._metro_mode_button.visible,
		"An off-route lift targets the actual bin and locks navigation during work")
	await _frames(80)
	_check(duty._collected == [2] and duty.drive_factor < 1.0 and not duty._items[2].visible
		and duty._bays[2].get_node("BaySign").text == "Bin collected" and _navigation(0, [0, 1, 3]),
		"Only the third bin leaves the map and its sign marks the collection")
	_press(KEY_F)
	_check(not duty.locked and _has_progress(1, 0) and duty.detail == "Bin collected", "Repeating the off-route lift leaves the partial load unchanged")
	_press(KEY_L)
	_press(KEY_L)
	_check(_navigation(3, [0, 1, 3]) and hud._work_button.text.begins_with("UNLOAD"), "A partial load enables a transfer waypoint")
	_press(KEY_L)
	await _park_at(3)
	_check(hud._duty_objective.text == "Transfer Station" and hud._work_button.text.begins_with("UNLOAD"),
		"Parking at the transfer station offers an early unload without selecting it")
	_tap(hud._work_button)
	await _frames(83)
	_check(_has_progress(0, 1) and duty.drive_factor == 1.0 and duty._waste[2].visible
		and not duty._waste[0].visible and _navigation(0, [0, 1, 3]), "Early transfer tips just the collected bin and restores full acceleration")
	for index: int in [1, 0, 3]:
		await _park_at(index)
		_press(KEY_F)
		await _frames(110)
	_check(game.running and duty.completed and duty._collected == [2, 1, 0] and duty.work_done == 3 and not duty.can_cycle_stop()
		and game._clean_streak == 1, "A clean reverse-order route completes after final transfer and starts a clean streak")


func _park_at(index: int) -> void:
	game.car.reset_to(duty._bays[index].global_transform.translated_local(Vector3(0, 0.76, 0)))
	await _frames(25)


func _drive_to(index: int, waypoints: Array = [], reverse := false, check_moving := false) -> bool:
	var bay := duty._bays[index]
	var direction := _xz(-bay.global_basis.z) * (-1.0 if reverse else 1.0)
	var target := _bay_point(index)
	var curve := Curve2D.new()
	curve.add_point(_point())
	for point: Vector2 in waypoints:
		curve.add_point(point)
	curve.add_point(target - direction * 3.5)
	curve.add_point(target)
	var length := curve.get_baked_length()
	var stopping := false
	var collided := false
	for frame in 2600:
		var car := game.car
		var point := _point()
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(length, offset + 3.7), true) + direction * maxf(0.0, 3.7 - remaining)
		var facing := _xz(car.global_basis.z) if reverse else _xz(-car.global_basis.z)
		var steering := clampf(facing.angle_to(point.direction_to(aim)) * (-3.1 if reverse else 3.1), -1.0, 1.0)
		var speed := car.speed_kph / 3.6
		var target_speed := 4.5 if remaining > 4.0 else 1.6
		stopping = stopping or remaining <= 0.48
		Driver.release()
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		if stopping or speed > target_speed + 0.25:
			Input.action_press("brake", 1.0 if stopping else 0.22)
		else:
			Input.action_press("reverse" if reverse else "accelerate", clampf((target_speed - speed) * 0.95, 0.01, 1.0))
		await process_frame
		collided = collided or car.obstacle_contact
		if check_moving and remaining < 1.4 and car.speed_kph > 1.0:
			_press(KEY_F)
			_check(not duty.locked and duty._collected.is_empty() and duty.quality == 0, "Moving work inside the first bay does not lift the bin")
			check_moving = false
		if stopping and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			await _frames(6)
			var local := bay.to_local(car.global_position)
			var heading := car.global_basis.z.dot(bay.global_basis.z)
			print("Stop %d: local %s, heading %.3f, collision %s" % [index + 1, local, heading, collided])
			return not collided and not check_moving and absf(local.x) < 1.0 and absf(local.z) < 1.75 and heading > 0.94
	Driver.release()
	print("Stop %d: stalled at %s" % [index + 1, _point()])
	return false


func _has_progress(load: int, delivered: int) -> bool:
	var hud := game.hud
	return duty._load == load and duty.work_done == delivered and hud._duty_progress.text.begins_with("%d/3 delivered" % delivered) \
		and hud._duty_progress.get_line_count() == 1 and hud._duty_detail.text.begins_with("%d/2 loaded" % load) and hud._duty_detail.get_line_count() <= 2


func _navigation(active: int, remaining: Array) -> bool:
	var markers := game.hud._map.poi_markers
	if (city.nav_target_pos != _bay_point(active) or game.hud._duty_objective.text != Refuse.STOPS[active][3]
		or not city.guidance._destination.visible or markers.size() != remaining.size() or markers[0].kind != "destination"):
		return false
	for index in remaining:
		if not markers.any(func(marker: Dictionary) -> bool: return marker.pos == _bay_point(index)):
			return false
	return true


func _bay_point(index: int) -> Vector2:
	return _xz(duty._bays[index].global_position)


func _point() -> Vector2:
	return _xz(game.car.global_position)


func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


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
	print("Metro refuse truck duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
