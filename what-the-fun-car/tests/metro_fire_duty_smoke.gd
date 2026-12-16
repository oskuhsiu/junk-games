extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 3
const Driver = preload("res://tools/road_input.gd")
const City = preload("res://scripts/metro_city.gd")
const Fires = preload("res://scripts/metro_fire_duty.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const APPROACH_A := [Vector2(-241.2, 184.0), Vector2(-241.0, 191.0), Vector2(-243.2, 200.0)]
const APPROACH_B := [Vector2(-239.2, 289.0), Vector2(-236.8, 280.0)]
const PASSAGE_SOUTH := [
	Vector2(-241.0, 210.0), Vector2(-241.4, 245.0), Vector2(-241.6, 293.0), Vector2(-240.0, 306.0),
	Vector2(-236.5, 311.5), Vector2(-230.5, 315.2), Vector2(-217.0, 316.0),
]
const SOUTH_REVERSE := [Vector2(-229.0, 315.4), Vector2(-236.0, 317.7), Vector2(-240.3, 324.2), Vector2(-240.3, 332.0)]
const BACK_TO_NORTH_MOUTH := [
	Vector2(-236.2, 225.3), Vector2(-240.1, 221.5), Vector2(-246.0, 221.4),
	Vector2(-294.5, 228.8), Vector2(-300.3, 227.0), Vector2(-303.2, 220.0),
	Vector2(-310.0, 165.0), Vector2(-308.3, 159.6), Vector2(-302.0, 157.7),
	Vector2(-250.5, 157.7), Vector2(-244.7, 160.0), Vector2(-241.3, 166.0),
]

var game: RacingGame
var city: City
var duty: Fires
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-fire-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("fire_engine"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == Fires.TITLE, "Garage offers " + Fires.TITLE)
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	city = game.track as City
	duty = game.duty as Fires
	if not _check(game.running and not game.free_drive and city != null and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(25)
	var spawn := _point()
	_check(game.running and not game.free_drive and duty.work_done == 0 and _navigation_matches(Fires.BAY_NAMES[0], Fires.BAY_A)
		and hud._duty_objective.text == "Water  ·  100%   /   Passage Refill" and hud._duty_progress.text.begins_with("A  ·  0%   /   B  ·  0%")
		and hud._duty_progress.get_line_count() == 1, "Duty HUD shows both fires, the tank, refill and a one-line status")
	for position: Vector3 in [Fires.START, Fires.BAY_A, Fires.BAY_B, Fires.REFILL]:
		_check(Roads.district_at(_flatten(position)) == "Old Town Alleys", "Start, both bays and refill are in the original Old Town")
	var direction := duty._bays[0].get_node_or_null("WorkDirection") as Node3D
	_check(direction != null and direction.is_visible_in_tree() and (-direction.global_basis.z).dot(
		direction.global_position.direction_to(duty._world._fire_positions[0])) > 0.95, "A ground arrow points toward the fire")
	_press(KEY_N)
	_check(hud._map.nav_path.is_empty() and not city.guidance._destination.visible and hud._work_button.visible, "GPS toggle keeps the pump action available")
	_press(KEY_N)
	_check(_navigation_matches(Fires.BAY_NAMES[0], Fires.BAY_A), "GPS toggle restores the current fire bay")
	_press(KEY_F)
	_check(not duty.pump_on and duty._water == Fires.TANK_CAPACITY, "Work away from a fire bay does not start the pump")
	var parked := await _drive(APPROACH_A, 0)
	if not _check(parked and duty._parked_at(duty._bays[0], game.car) and game.distance_driven > 24.0, "Truck drives into Fire Bay A (%s)" % _point()):
		await _finish()
		return
	await _place(duty._bays[0], 5.1)
	_tap(hud._work_button)
	_check(not duty.pump_on, "The pump rejects a stopped truck outside the painted bay")
	await _place(duty._bays[0], 4.15, 0.28)
	_tap(hud._work_button)
	_check(duty.pump_on and game.car.freeze and game.audio._pump.playing, "Touch work starts the pump near the back of the marked bay with the cab at an angle")
	await _frames(55)
	_check(duty._remaining[0] < Fires.WATER_PER_FIRE and is_equal_approx(duty._water + Fires.WATER_PER_FIRE - duty._remaining[0], Fires.TANK_CAPACITY)
		and duty._world._water[0].visible and duty._world._flames[0].visible and duty.quality == 0.0
		and duty._world._water.back().global_position.distance_to(duty._world._fire_positions[0]) < 1.0,
		"The angled spray visibly reaches and reduces the assigned fire")
	_press(KEY_F)
	var paused_water := duty._water
	await _frames(20)
	_check(not duty.pump_on and not game.car.freeze and not game.audio._pump.playing and duty._water == paused_water, "Work toggles the pump off and holds partial progress")
	_press(KEY_F)
	await _frames(145)
	_check(_out(0) and not _out(1) and duty.work_done == 1 and not duty.pump_on and _navigation_matches(Fires.BAY_NAMES[1], Fires.BAY_B), "Extinguishing A marks it out and guides to B")
	_check(direction != null and not direction.is_visible_in_tree(), "The direction arrow clears with the fire")
	_press(KEY_F)
	_check(not duty.pump_on and duty._site_water(1) == Fires.WATER_PER_FIRE, "The same bay cannot extinguish the other fire")
	parked = await _drive_to_b()
	if not _check(parked and duty._parked_at(duty._bays[1], game.car), "Truck parks at the opposite Fire Bay B (%s)" % _point()):
		await _finish()
		return
	Input.action_press("brake")
	await _frames(3)
	_press(KEY_F)
	await _frames(30)
	_check(duty.pump_on and game.car.freeze and hud._duty_detail.text == "Release pedals" and is_equal_approx(duty._water, 64.0),
		"The parking brake does not pick a side when the pump starts")
	Input.action_release("brake")
	await _frames(24)
	var parked_pose := game.car.global_transform
	var left := duty._world._fire_positions[1]
	var right := duty._world._fire_positions[2]
	_check(not duty._bays[1].get_node("BaySign").visible and Roads.distance_to_roads(_flatten(left)).dist_walk <= 0.0
		and Roads.distance_to_roads(_flatten(right)).dist_walk <= 0.0,
		"Both carts stay on the road or sidewalk and the pump hides the bay sign")
	_check(hud._duty_detail.text == "Brake left  ·  GO right" and duty._world._flames[1].visible and duty._world._flames[2].visible
		and left.distance_to(right) > 3.0 and left.lerp(right, 0.5).is_equal_approx(duty.hose_focus()),
		"Both carts burn separately with a choice of pedals")
	_pedal(hud._brake, true)
	await _frames(4)
	_pedal(hud._brake, false)
	await _frames(35)
	_check(duty._world._water.back().global_position.distance_to(left) < 1.0 and duty._remaining[Fires.Spot.LEFT] < 18.0 and duty._remaining[Fires.Spot.RIGHT] == 18.0,
		"A short Brake tap snaps to the left cart and holds without continued input")
	await _frames(95)
	_check(duty._fire_directions[1].visible and not duty._world._flames[1].visible and duty._world._flames[2].visible
		and not duty._world._water[0].visible and is_equal_approx(duty._water, 46.0) and duty.quality == 0.0 and duty.work_done == 1
		and hud._duty_progress.text.contains("B  ·  50%") and hud._duty_detail.text == "GO to sweep right",
		"The other cart remains at full strength while the nozzle waits without using water")
	_pedal(hud._accelerator, true)
	await _frames(14)
	_check(duty._world._water.back().global_position.distance_to(duty.hose_focus()) < 1.0 and is_equal_approx(duty._water, 46.0),
		"The stream visibly sweeps through the middle without charging for the transition")
	await _frames(36)
	_check(duty._world._water.back().global_position.distance_to(right) < 1.0 and duty._remaining[Fires.Spot.RIGHT] < 18.0,
		"GO redirects the stream to the right cart")
	await _frames(90)
	_check(not duty.pump_on and not game.audio._pump.playing and game.car.freeze and game.car.global_transform.is_equal_approx(parked_pose)
		and hud._duty_detail.text == "Release pedals", "Holding GO past the last flame leaves the truck parked and pump silent")
	_pedal(hud._accelerator, false)
	await _frames(6)
	_check(duty._bays[1].get_node("BaySign").visible and not game.car.freeze and _out(0) and _out(1) and duty._refills == 0 and is_equal_approx(duty._water, 28.0)
		and hud._work_button.text.begins_with("HAND OVER") and not game.finished, "Efficient route puts out both fires with water to spare")
	await _place(duty._bays[1], 3.8)
	_tap(hud._work_button)
	_check(_result_matches(0, "Wasted  ·  0.0%"), "Handover inside the painted bay shows zero wasted water and zero refills")
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Fires
	_check(_reset(spawn), "Restart restores the truck, both fires, full water, record counters and first destination")
	parked = await _drive_to_b()
	if not _check(parked and duty._parked_at(duty._bays[1], game.car) and _navigation_matches(Fires.BAY_NAMES[1], Fires.BAY_B), "The driver can pass A and take B first (%s)" % _point()):
		await _finish()
		return
	_press(KEY_F)
	Input.action_press("accelerate")
	await _frames(100)
	Input.action_release("accelerate")
	await _frames(3)
	_check(hud._duty_detail.text == "Brake to sweep left" and duty._world._flames[1].visible and not duty._world._flames[2].visible
		and duty.work_done == 0 and duty.quality == 0.0, "Taking the right cart first prompts the opposite pedal")
	_press(KEY_F)
	await _frames(5)
	_press(KEY_F)
	_check(duty.pump_on and hud._duty_detail.text == "Brake to sweep left", "Restarting the pump remembers which cart was cleared")
	Input.action_press("brake")
	await _frames(3)
	Input.action_release("brake")
	await _frames(96)
	_check(_out(1) and not _out(0) and duty.work_done == 1 and is_equal_approx(duty._water, 64.0), "B can be extinguished while A is untouched")
	parked = await _drive([Vector2(-236.7, 267.0), Vector2(-238.2, 252.0), Vector2(-239.0, 226.0), Vector2(-241.0, 210.0), Vector2(-243.2, 200.0)])
	if not _check(parked and duty._parked_at(duty._bays[0], game.car), "Truck can park within Fire Bay A while facing away (%s)" % _point()):
		await _finish()
		return
	_press(KEY_F)
	await _frames(85)
	_check(duty.pump_on and duty._water < 64.0 and is_equal_approx(duty.quality + duty._water, 64.0)
		and duty._remaining[0] == Fires.WATER_PER_FIRE and _out(1), "Misaimed spray only lowers the available water")
	await _frames(200)
	_check(not duty.pump_on and not game.audio._pump.playing and not game.car.freeze and not duty._world._water[0].visible
		and duty._water == 0.0 and _out(1) and not _out(0) and _navigation_matches(Fires.REFILL_NAME, Fires.REFILL), "An empty tank shuts down the pump and points to the refill bay")
	_press(KEY_F)
	_check(not duty.pump_on and duty._refills == 0 and duty._water == 0.0, "Refill cannot work from the fire bay")
	parked = await _drive([Vector2(-240.5, 213.0), Vector2(-239.2, 223.0), Vector2(-234.0, 240.0)], -1, true)
	if not _check(parked and duty._parked_at(duty._refill_bay, game.car), "Truck backs into the reachable refill bay (%s)" % _point()):
		await _finish()
		return
	await _place(duty._refill_bay, 3.8)
	_tap(hud._work_button)
	_check(duty._refills == 1 and duty._water == Fires.TANK_CAPACITY and _out(1) and not _out(0)
		and hud._duty_objective.text.contains("100%"), "Refilling near the back of the marked bay leaves the extinguished fire cleared")
	await _place(duty._refill_bay, 0.0)
	parked = await _drive(BACK_TO_NORTH_MOUTH + APPROACH_A)
	if not _check(parked and duty._parked_at(duty._bays[0], game.car), "Truck returns from refill to Fire Bay A (%s)" % _point()):
		await _finish()
		return
	_press(KEY_F)
	await _frames(150)
	_press(KEY_F)
	_check(_result_matches(1, "Wasted  ·  64.0%"), "Shift summary shows wasted water and refills after finishing B then A")
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Fires
	_check(_reset(spawn), "Restart after refill clears the full attempt")
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._duty_objective.text.contains("市場巷補水格") and hud._metro_target_label.text == "消防作業格 A" and hud._work_button.text.begins_with("開啟水泵")
		and hud._duty_progress.text.contains("偏離耗水") and hud._duty_progress.get_line_count() == 1, "Traditional Chinese readouts fit and localize")
	await _place(duty._bays[1], 4.15, deg_to_rad(42.0))
	_press(KEY_F)
	await _frames(50)
	var screen_left := game.camera.unproject_position(duty._world._fire_positions[Fires.Spot.LEFT])
	var screen_right := game.camera.unproject_position(duty._world._fire_positions[Fires.Spot.RIGHT])
	var view := root.get_visible_rect()
	_check(view.has_point(screen_left) and view.has_point(screen_right) and screen_right.x - screen_left.x > view.size.x * 0.05
		and not hud._duty_panel.get_global_rect().has_point(screen_left) and not hud._map.get_global_rect().has_point(screen_right),
		"Chase view keeps the two targets apart and clear of the HUD from an angled stop")
	_check(hud._duty_detail.text == "煞車往左  ·  油門往右" and hud._duty_detail.get_line_count() == 1,
		"Traditional Chinese labels explain both controls in one line")
	_press(KEY_F)
	_press(KEY_P)
	_tap(hud._pause_garage)
	_check(game.free_drive and not game.running and hud._overlay_kind == "start" and hud.selected_free_drive_map == DrivingHud.Destination.METRO_CITY,
		"Returning to the Garage keeps Metro City selected for Free Drive")
	_tap(hud._drive_button)
	await _frames(18)
	_check(game.running and game.free_drive and game.track is City and game.duty is Fires and game.duty.shift_seed >= 0
		and hud._duty_panel.visible and hud._work_button.visible, "Metro Free Drive starts a generated fire call in the fire engine")
	city = game.track as City
	for seed_value in Fires.VARIANTS.size():
		await _verify_order(seed_value)
	await _finish()


func _verify_order(seed_value: int) -> void:
	var order := Fires.new()
	order.shift_seed = seed_value
	city.add_child(order)
	order.setup("fire_engine", city)
	var required: Array = Fires.VARIANTS[seed_value]
	var fps := 120
	for index in required.size():
		if required[index] == 0.0:
			_check(not order._world._flames[index].visible and (index == 0 or not order._world._flames[2].visible),
				"Order %d starts without any unassigned flames" % seed_value)
			continue
		await _place(order._bays[index], 4.15, deg_to_rad(42.0))
		order.operate(game.car)
		for frame in 4 * fps:
			order.advance(1.0 / fps, game.car, 1.0 if index == 1 else 0.0)
		if index == 1:
			order.throttle_input = 1.0
			for frame in 2 * fps:
				order.advance(1.0 / fps, game.car, 0.0)
			order.throttle_input = 0.0
			order.advance(1.0 / fps, game.car, 0.0)
	order.operate(game.car)
	_check(order.completed and order.quality == 0.0 and order._refills == 0
		and is_zero_approx(order._water - (Fires.TANK_CAPACITY - required[0] - required[1])),
		"Order %d completes with its assigned water budget from angled stops" % seed_value)
	order.queue_free()


func _place(bay: Node3D, distance: float, yaw := 0.0) -> void:
	var pose := bay.global_transform.translated_local(Vector3(0.0, 0.76, distance))
	pose.basis = pose.basis.rotated(Vector3.UP, yaw)
	game.car.reset_to(pose)
	await _frames(25)


func _out(index: int) -> bool:
	return duty._site_water(index) == 0.0 and not duty._world._flames[index].visible and (index == 0 or not duty._world._flames[2].visible)


func _reset(spawn: Vector2) -> bool:
	return (game.running and duty.stage == 0 and duty.work_done == 0 and duty.quality == 0.0 and duty._refills == 0
		and duty._water == Fires.TANK_CAPACITY and _point().distance_to(spawn) < 0.1 and game.lap_time < 1.0
		and duty._world._flames[0].visible and duty._world._flames[1].visible and duty._world._flames[2].visible and not duty.pump_on
		and _navigation_matches(Fires.BAY_NAMES[0], Fires.BAY_A))


func _result_matches(refills: int, waste: String) -> bool:
	var hud := game.hud
	return game.running and not game.finished and duty.completed \
		and hud._duty_progress.text == "Fires out  ·  2/2   /   Refills  ·  %d   /   %s" % [refills, waste]


func _navigation_matches(caption: String, target: Vector3) -> bool:
	var path: PackedVector2Array = game.hud._map.nav_path
	var point := _flatten(target)
	return (city.nav_target_name == caption and city.nav_target_pos == point and game.hud._metro_target_label.text == caption
		and path.size() > 1 and path[-1] == point and city.guidance._destination.visible and _flatten(city.guidance._destination.position) == point)


func _drive_to_b() -> bool:
	if not await _drive(PASSAGE_SOUTH):
		return false
	if not await _drive(SOUTH_REVERSE, -1, true):
		return false
	return await _drive([Vector2(-240.3, 315.0), Vector2(-240.1, 298.0)] + APPROACH_B)


func _drive(points: Array, try_moving_work := -1, reverse := false) -> bool:
	var curve := Curve2D.new()
	curve.add_point(_point())
	for point: Vector2 in points:
		curve.add_point(point)
	var length := curve.get_baked_length()
	var direction := -1.0 if reverse else 1.0
	var braking := false
	var collision := false
	for frame in 3800:
		var car := game.car
		var point := _point()
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(offset + 4.2, length), true)
		var forward := _flatten(-car.global_basis.z)
		var steering := clampf((forward * direction).angle_to(point.direction_to(aim)) * direction * 3.1, -1.0, 1.0)
		Driver.release()
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		braking = braking or remaining <= 0.55
		var speed := car.speed_kph / 3.6
		var requested_speed := 5.0 if remaining > 6.0 else 1.85
		if braking:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("reverse" if reverse else "accelerate", clampf((requested_speed - speed) * 0.9, 0.01, 1.0))
		elif speed > requested_speed + 0.3:
			Input.action_press("brake", 0.2)
		await process_frame
		collision = collision or (remaining < 10.0 and car.obstacle_contact)
		if try_moving_work >= 0 and remaining < 1.4 and car.speed_kph > 1.0:
			_press(KEY_F)
			_check(not duty.pump_on and duty._remaining[try_moving_work] == Fires.WATER_PER_FIRE, "Work in motion cannot start the pump")
			try_moving_work = -1
		if braking and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			await _frames(6)
			return not collision and try_moving_work < 0
	Driver.release()
	return false


func _point() -> Vector2:
	return _flatten(game.car.global_position)


func _flatten(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _pedal(pedal: TouchScreenButton, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 5
	event.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	event.pressed = pressed
	root.push_input(event, true)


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
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro fire duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
