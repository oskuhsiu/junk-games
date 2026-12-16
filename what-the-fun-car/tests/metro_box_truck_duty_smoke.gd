extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 49
const BoxTruck = preload("res://scripts/metro_box_truck_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/road_input.gd")

var game: RacingGame
var city: City
var duty: BoxTruck
var checks := 0
var failures := 0
var _collision_events := 0
var _impact_speed := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-box-truck-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	var hud := game.hud
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("box_truck"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == BoxTruck.TITLE, "Garage offers " + BoxTruck.TITLE)
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	city = game.track as City
	duty = game.duty as BoxTruck
	if not _check(game.running and not game.free_drive and city != null and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(25)
	_check(_load_ready() and _sites_off_road() and not hud._metro_mode_button.visible and hud._map.poi_markers.size() == 4,
		"The job opens at Harborfront and marks four freight bays outside road lanes")
	_check(hud._duty_progress.get_line_count() == 1, "Delivery count and cargo rating fit together above the clock")
	_tap(hud._work_button)
	_check(duty.stage == 0 and hud._duty_detail.text == "Pull up beside the freight dock", "Work at the approach explains how to reach the load position")
	await _park_at(0, 0.0, 13.5)
	_press(KEY_F)
	_check(duty.stage == 0, "A stopped truck in the road cannot load")
	await _park_at(0, 0.0, 0.0, 3.6)
	_press(KEY_F)
	_check(not duty.park_lock and hud._duty_detail.text == "Pull up beside the freight dock", "The truck must be beside the dock to load")
	await _park_at(0, 0.0, 5.0)
	_check(hud._duty_detail.text == "Ready to load", "A truck stopped just behind the marked bay can load from the apron")
	var original_cargo := duty._cargo.duplicate()
	var starting_pose: Transform3D = original_cargo[0].global_transform
	_tap(hud._work_button)
	_press(KEY_F)
	await _frames(58)
	_check(duty.stage == 0 and game.car.freeze and hud._duty_detail.text == "Loading cargo"
		and original_cargo[0].visible and not original_cargo[0].global_transform.is_equal_approx(starting_pose),
		"Loading moves the original crates through the yard before the route changes")
	await _frames(80)
	_check(_all_aboard() and _navigation(1) and hud._work_button.text.begins_with("DELIVER CARGO"),
		"Touch Work loads all three original crates and sets the Arts District target")
	_press(KEY_F)
	_check(_all_aboard() and duty.work_done == 0, "A second Work press at Harborfront adds no cargo")
	var loaded_factor := duty.drive_factor
	_press(KEY_L)
	_check(_navigation(2) and _all_aboard() and duty.drive_factor == loaded_factor and loaded_factor < 1.0 and hud._map.poi_markers.size() == 3
		and hud._metro_mode_button.is_visible_in_tree() and hud._metro_mode_button.text.begins_with("NEXT STOP"),
		"L selects Financial Core without moving cargo or changing the load")
	_tap(hud._metro_mode_button)
	_check(_navigation(3) and duty.work_done == 0, "Touch selects the third delivery")
	_check(await _strike_barrier(), "A %.1f m/s physical collision reports one cargo fault and the truck can drive away" % _impact_speed)
	for index: int in [2, 3, 1]:
		await _frames(ceili(BoxTruck.FEEDBACK_SECONDS * 60))
		await _park_at(index, 0.0, 4.4)
		var before := duty.work_done
		var factor := duty.drive_factor
		_check(hud._duty_objective.text == BoxTruck.VARIANTS[index].cargo and hud._duty_detail.text == "Ready to unload",
			"The parked dock identifies its own cargo even off the GPS route")
		_press(KEY_F)
		await _frames(33)
		_press(KEY_L)
		_check(duty.work_done == before and original_cargo[index - 1].visible and game.car.freeze and _navigation(index)
			and not hud._metro_mode_button.visible and hud._duty_detail.text == "Unloading cargo",
			"The GPS stays at the unloading dock until the original crate is delivered")
		await _frames(55)
		_check(duty.work_done == before + 1 and duty.drive_factor > factor and original_cargo[index - 1].get_parent() == duty._bays[index]
			and duty._signs[index].text == "Cargo received", "Delivery leaves the correct crate and a receipt at %s" % BoxTruck.VARIANTS[index].district)
		if not duty.completed:
			_press(KEY_F)
			_check(not duty.locked and duty.work_done == before + 1 and _navigation(1) and hud._duty_detail.text == "Cargo received"
				and hud._map.poi_markers.size() == 3 - duty.work_done and hud._metro_mode_button.visible == (duty.work_done == 1),
				"A duplicate visit cannot unload another crate and completed stops leave the map")
	_check(duty.drive_factor == 1.0 and not duty.can_cycle_stop(), "The empty truck regains full acceleration")
	_check(_result(1, "Cargo damage  ·  1"), "The handover reports all three stops and the cargo damage")
	var previous_duty := duty
	var damaged_time := game.lap_time
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as BoxTruck
	_check(not is_instance_valid(previous_duty) and _load_ready() and game.lap_time < 1.0,
		"Restart restores the initial stack, route, clock and damage count")
	if not await _drive_the_manifest():
		await _finish()
		return
	_check(_result(0, "No cargo damage") and game.lap_time > damaged_time
		and game._clean_streak == 1, "A slower but clean road run earns the first streak bonus")
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as BoxTruck
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(3)
	_check(hud._duty_objective.text == "展覽物資" and hud._duty_detail.text == "請開到裝卸台旁"
		and hud._duty_progress.text.contains("無貨損") and duty._signs[1].text == "易碎展品",
		"Traditional Chinese HUD and road signs identify the shipment")
	_press(KEY_P)
	_tap(hud._pause_garage)
	_check(game.free_drive and not game.running and hud._overlay_kind == "start" and hud.selected_free_drive_map == DrivingHud.Destination.METRO_CITY,
		"Returning to the Garage keeps Metro City selected for Free Drive")
	_tap(hud._drive_button)
	await _frames(15)
	duty = game.duty as BoxTruck
	city = game.track as City
	_check(game.running and game.free_drive and city != null and duty != null and duty.shift_seed >= 0
		and duty.stage == 0 and city.nav_target_pos == _flat(duty.target_position) and hud._duty_panel.visible,
		"Box Truck Free Drive opens with a seeded freight order and guidance to its loading bay")
	await _finish()


func _sites_off_road() -> bool:
	for index in BoxTruck.VARIANTS.size():
		var bay := duty._bays[index]
		if city.district_at(_flat(bay.global_position)) != BoxTruck.VARIANTS[index].district:
			return false
		for across: float in [-0.5, 0.5]:
			for along: float in [-0.5, 0.5]:
				var point := _at(bay, across * BoxTruck.BAY_SIZE.x, along * BoxTruck.BAY_SIZE.y)
				if Roads.distance_to_roads(point).dist_asphalt <= 0.0:
					return false
	return true


func _load_ready() -> bool:
	return game.running and duty.stage == 0 and duty.work_done == 0 and duty.quality == 0.0 and _navigation(0) \
		and game.hud._work_button.text.begins_with("LOAD CARGO") and duty._cargo.all(func(parcel: Node3D) -> bool:
			return parcel.visible and parcel.get_parent() == duty._bays[0])


func _all_aboard() -> bool:
	return duty.stage == 1 and duty._cargo.all(func(parcel: Node3D) -> bool:
		return parcel.get_parent() == duty._cargo_space)


func _delivered(index: int) -> bool:
	var parcel := duty._cargo[index - 1]
	return duty.work_done == index and parcel.visible and parcel.get_parent() == duty._bays[index] \
		and (duty.completed if index == duty._cargo.size() else _navigation(index + 1))


func _result(damage: int, rating: String) -> bool:
	var hud := game.hud
	return game.running and not game.finished and duty.completed and duty.quality == damage \
		and hud._duty_progress.text == "Delivered  ·  3/3   /   " + rating


func _navigation(index: int) -> bool:
	var site: Dictionary = BoxTruck.VARIANTS[index]
	var position := _flat(duty._bays[index].global_position)
	var hud := game.hud
	var route := hud._map.nav_path
	return city.nav_target_name == site.name and city.nav_target_pos == position and hud._metro_target_label.text == site.name \
		and hud._duty_objective.text == site.cargo and hud._duty_progress.text.begins_with("Delivered  ·  %d/3" % duty.work_done) \
		and not route.is_empty() and route[-1] == position and city.guidance._destination.visible


func _park_at(index: int, yaw := 0.0, along := 0.0, across := 0.0) -> void:
	var pose := duty._bays[index].global_transform.translated_local(Vector3(across, 0.67, along))
	pose.basis = pose.basis.rotated(Vector3.UP, yaw)
	game.car.reset_to(pose)
	await _frames(25)


func _strike_barrier() -> bool:
	var car := game.car
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(-60.0, 0.76, -480.0)))
	await _frames(25)
	var barrier := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 2.4, 0.2)
	collider.shape = shape
	barrier.add_child(collider)
	root.add_child(barrier)
	barrier.global_transform = car.global_transform.translated_local(Vector3(0.0, 0.0, -140.0))
	car.collision_event.connect(func(impact: float, direction: Vector3) -> void:
		if absf(direction.y) < 0.6:
			_collision_events += 1
			_impact_speed = maxf(_impact_speed, impact))
	Input.action_press("accelerate_max")
	for frame in 720:
		await process_frame
		if _collision_events > 0:
			break
	Driver.release()
	Input.action_press("brake")
	await _frames(20)
	Driver.release()
	barrier.queue_free()
	var warning := game.hud._duty_detail.text.contains("Cargo damaged") \
		and game.hud._duty_progress.text.ends_with("Cargo damage  ·  1")
	Input.action_press("reverse")
	await _frames(45)
	Input.action_release("reverse")
	var wreck_speed := 4.0 + car.mass * 0.0009 + ArcadeCar.CRUSH_SPEED_RANGE
	return _collision_events == 1 and duty.quality == 1.0 and _all_aboard() and game.running \
		and warning and _impact_speed > wreck_speed and car.damage < 1.0 and car.reverse_gear and car.speed_kph > 3.0


func _drive_the_manifest() -> bool:
	var load := duty._bays[0]
	var arts := duty._bays[1]
	var finance := duty._bays[2]
	var transit := duty._bays[3]
	var routes: Array = [
		[_flat(load.global_position)],
		["mid_e", "liberty_e", Vector2(187.0, -75.0), Vector2(184.0, -93.0),
			_at(arts, 0.0, 9.0), _flat(arts.global_position)],
		["arts_hub", "art_cross", "fin_e_n", "fin_w_n", Vector2(-60.0, -213.0),
			Vector2(-56.0, -195.0), _at(finance, 0.0, 9.0), _flat(finance.global_position)],
		[Vector2(-54.5, -254.0), Vector2(-54.5, -304.0), Vector2(-51.0, -317.0),
			_at(transit, 0.0, 8.0), _flat(transit.global_position)],
	]
	var exits: Array = [
		[_at(load, 0.0, 13.0), Vector2(269.0, 54.2), Vector2(272.0, 50.5), Vector2(281.0, 48.0)],
		_exit_into_lane(arts, 13.5),
		_exit_into_lane(finance, 15.5),
	]
	for index in routes.size():
		if index > 0:
			var reverse := game.car.global_basis.z.dot(duty._bays[index - 1].global_basis.z) > 0.0
			if not _check(await _drive(exits[index - 1], false, reverse),
				"The truck can leave the %s freight bay (%s)" % [BoxTruck.VARIANTS[index - 1].district, _flat(game.car.global_position)]):
				return false
		if not _check(await _drive(routes[index], index == 0),
			"Driving controls park at %s (%s)" % [BoxTruck.VARIANTS[index].district, _flat(game.car.global_position)]):
			return false
		_press(KEY_F)
		await _frames(133 if index == 0 else 87)
		if not _check(_all_aboard() and _navigation(1) if index == 0 else _delivered(index),
			"Keyboard Work advances the manifest at %s" % BoxTruck.VARIANTS[index].district):
			return false
	return true


func _exit_into_lane(bay: Node3D, lane_distance: float) -> Array:
	var backward := _flat(bay.global_basis.z)
	var along_road := _flat(bay.global_basis.x)
	var center := _flat(bay.global_position)
	var radius := 6.0
	var turn_start := center + backward * (lane_distance - radius)
	var points: Array = [turn_start]
	for index in range(1, 5):
		var angle := index * PI / 8.0
		points.append(turn_start + backward * (radius * sin(angle)) + along_road * (radius * (1.0 - cos(angle))))
	points.append(Vector2(points[-1]) + along_road * 8.0)
	return points


func _drive(waypoints: Array, check_moving := false, reverse := false) -> bool:
	var path: Array[Vector2] = [_flat(game.car.global_position)]
	for waypoint: Variant in waypoints:
		path.append(Roads.node_by_id(waypoint).pos if waypoint is String else waypoint)
	var curve := Curve2D.new()
	curve.add_point(path[0])
	for index in range(1, path.size() - 1):
		var corner := path[index]
		var entry := corner.move_toward(path[index - 1], minf(11.0, corner.distance_to(path[index - 1]) * 0.36))
		var exit := corner.move_toward(path[index + 1], minf(11.0, corner.distance_to(path[index + 1]) * 0.36))
		for step in 6:
			var ratio := float(step) / 5.0
			curve.add_point(entry.lerp(corner, ratio).lerp(corner.lerp(exit, ratio), ratio))
	curve.add_point(path[-1])
	var length := curve.get_baked_length()
	var direction := -1.0 if reverse else 1.0
	var braking := false
	var parked := false
	for frame in 7800:
		var car := game.car
		var point := _flat(car.global_position)
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(offset + (3.2 if reverse else 4.7), length), true)
		var steering := clampf((_flat(-car.global_basis.z) * direction).angle_to(point.direction_to(aim)) * direction * 3.1, -1.0, 1.0)
		var speed := car.speed_kph / 3.6
		var requested := 3.2 if reverse else (7.4 if remaining > 12.0 else 2.6)
		braking = braking or remaining <= 0.38
		Driver.release()
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		if braking:
			Input.action_press("brake")
		elif speed < requested:
			Input.action_press("reverse" if reverse else "accelerate", clampf((requested - speed) * 0.9, 0.01, 1.0))
		elif speed > requested + 0.3:
			Input.action_press("brake", 0.22)
		await process_frame
		if check_moving and remaining < 1.3 and speed > BoxTruck.PARK_SPEED:
			_press(KEY_F)
			_check(duty.stage == 0 and not duty.park_lock, "Work while rolling through the load bay keeps the cargo on the dock")
			check_moving = false
		if braking and car.grounded and car.speed_kph < 0.25:
			parked = point.distance_to(path[-1]) < 1.0 and not check_moving
			break
	Driver.release()
	return parked


func _at(bay: Node3D, across: float, along: float) -> Vector2:
	return _flat(bay.to_global(Vector3(across, 0.0, along)))


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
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
	print("Metro Box Truck duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
