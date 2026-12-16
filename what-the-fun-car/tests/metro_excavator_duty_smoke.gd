extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 2
const City = preload("res://scripts/metro_city.gd")
const Excavation = preload("res://scripts/metro_excavator_duty.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/road_input.gd")

var game: RacingGame
var city: City
var duty: Excavation
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-excavation-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("excavator"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == Excavation.TITLE, "Garage offers " + Excavation.TITLE)
	_check(hud._metro_duty_button.get_minimum_size().x <= hud._metro_duty_button.size.x, "The City call title fits the Garage button")
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	city = game.track as City
	duty = game.duty as Excavation
	if not _check(game.running and not game.free_drive and city != null and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(25)
	var spawn := game.car.global_position
	var stowed_arm := _arm_pose()
	_check(game.running and not game.free_drive and duty.work_done == 0 and _navigation_matches(Excavation.BAY_NAMES[0], duty.bays[0].global_position)
		and duty.bays[0].get_node("WorkDirection/Arrow").is_visible_in_tree()
		and Roads.district_at(_point(duty.bays[0].global_position)) == "Midtown Strip" and hud._work_button.text.begins_with("DIG")
		and hud._duty_progress.text.begins_with("Cleared  ·  0/2"), "City duty guides the player to the first Midtown blockage with live progress")
	_press(KEY_N)
	_check(hud._map.nav_path.is_empty() and not city.guidance._destination.visible and hud._work_button.visible, "GPS toggle keeps the work action available")
	_press(KEY_N)
	_check(_navigation_matches(Excavation.BAY_NAMES[0], duty.bays[0].global_position), "GPS restores the current blockage")
	_press(KEY_F)
	_check(_blockage_intact(0), "An empty scoop outside the work bay gives no progress")
	var wrong_heading := duty.bays[0].global_transform.rotated_local(Vector3.UP, PI)
	wrong_heading.origin.y = 0.76
	game.car.reset_to(wrong_heading)
	await _frames(25)
	_press(KEY_F)
	_check(game.car.grounded and _blockage_intact(0), "A parked excavator pointing away cannot scoop")
	for offset: Vector3 in [Vector3(0.0, 0.76, -1.5), Vector3(1.40, 0.76, 0.55), Vector3(-1.40, 0.76, 0.55), Vector3(0.0, 0.76, 2.0)]:
		game.car.reset_to(duty.bays[0].global_transform.translated_local(offset))
		await _frames(25)
		_press(KEY_F)
		_check(game.car.grounded and _blockage_intact(0) and not game.car.freeze and hud._duty_detail.text == "Stop in the marked bay",
			"Dig outside the parking marks at %s leaves the vehicle free to align" % offset)
	for offset: Vector3 in [Vector3(0.0, 0.76, -0.90), Vector3(0.78, 0.76, 0.55), Vector3(0.85, 0.76, 0.55), Vector3(0.85, 0.76, -0.55)]:
		game.car.reset_to(duty.bays[0].global_transform.translated_local(offset))
		await _frames(25)
		_check(_blockage_intact(0) and hud._duty_detail.text == "Ready to dig", "Off-center parking at %s allows digging" % offset)
	game.car.reset_to(duty.bays[0].global_transform.translated_local(Vector3(1.28, 0.76, -1.38)).rotated_local(Vector3.UP, deg_to_rad(39.0)))
	await _frames(25)
	_check(hud._duty_detail.text == "Ready to dig", "The approach arrow leads to an off-center, angled pose with a ready cue")
	_tap(hud._work_button)
	await _frames(55)
	_key(KEY_W, true)
	await _frames(148)
	_key(KEY_W, false)
	_press(KEY_F)
	await _frames(36)
	_check(duty.work_done == 1 and duty._bins[0].visible, "An off-center scoop reaches the hopper and clears the blockage")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Excavation
	for index in duty.bays.size():
		var stationary := await _drive_to(duty.bays[index].global_position, index == 0)
		if not _check(stationary and duty._digger_ready(game.car) and game.distance_driven > 22.0 + 30.0 * index,
			"Excavator drives to blockage %d and lines up the bucket (%s)" % [index + 1, game.car.global_position]):
			await _finish()
			return
		_tap(hud._work_button)
		_press(KEY_F)
		await _frames(22)
		_check(game.car.freeze and duty.work_done == index and duty._load.visible and game.car.work_tip_world().distance_to(duty._pieces[index].global_position) < 0.08,
			"The bucket reaches the actual soil and repeated work cannot skip digging")
		await _frames(32)
		var hopper := duty._bins[index].get_parent_node_3d()
		if not _check(duty._load.visible and not duty._pieces[index].visible and duty.park_lock and game.car.freeze
			and duty.work_done == index and hud._work_button.text.begins_with("TIP"), "Scooping with the work button loads the actual bucket but gives no clearance credit yet"):
			await _finish()
			return
		if index == 0:
			_press(KEY_F)
			await _frames(36)
			_check(_blockage_intact(0) and duty.quality == 1.0 and not game.car.freeze and hud._duty_detail.text == "Spill · dig again", "Tipping away from the hopper spills and restores the blockage")
			_check(hud._duty_progress.get_line_count() == 1, "The progress and spill count fit on one line beside the clock")
			_press(KEY_F)
			await _frames(55)
		var raised := game.car.work_tip_world()
		await _frames(60)
		_check(game.car.work_tip_world().distance_to(raised) < 0.03 and not duty._over_bin(game.car)
			and hud._duty_detail.text == ("GO to swing right" if index == 0 else "BRAKE to swing left"),
			"The loaded bucket waits for the indicated pedal")
		_check(_navigation_matches("Yellow Hopper", hopper.global_position) and duty._load.global_position.distance_to(game.car.work_tip_world()) < 0.035,
			"Hopper guidance moves to the actual receptacle while the scoop rides the bucket")
		if index == 0:
			_key(KEY_SPACE, true)
			await _frames(13)
			_key(KEY_SPACE, false)
			_check(game.car.work_tip_world().x < raised.x - 0.25 and duty.work_done == 0, "The opposite pedal moves away and allows correction")
			_key(KEY_W, true)
		else:
			_brake_touch(true)
		await _frames(120)
		if index == 0:
			_key(KEY_W, false)
		else:
			_brake_touch(false)
		await _frames(20)
		var tip := hopper.to_local(game.car.work_tip_world())
		if not _check(duty._over_bin(game.car) and _point(tip).length() < 0.04 and hud._duty_detail.text == "Hopper aligned · tip now",
			"The indicated pedal holds the bucket over the hopper through release (%s)" % tip):
			await _finish()
			return
		_press(KEY_F)
		_press(KEY_F)
		await _frames(17)
		_check(duty._load.visible and duty._load.global_position.y < raised.y - 0.20 and duty.work_done == index and game.car.freeze,
			"Soil falls from the tipped bucket before work is credited")
		await _frames(19)
		_check(duty.work_done == index + 1 and duty._bins[index].visible and not duty._pieces[index].visible
			and not duty._load.visible and not game.finished, "A scoop tipped into the hopper clears exactly one blockage")
		if index == 0:
			await _frames(2)
			_check(_navigation_matches(Excavation.BAY_NAMES[1], duty.bays[1].global_position)
				and hud._duty_progress.text.begins_with("Cleared  ·  1/2"), "Progress and road markers move to the next blockage")
	_check(duty._closure == Excavation.Closure.STOW and game.car.freeze and hud._work_button.text.begins_with("STOW")
		and not _arm_pose().is_equal_approx(stowed_arm), "Clearing both blockages keeps the bucket deployed for stowing")
	_press(KEY_F)
	_press(KEY_F)
	await _frames(15)
	_check(duty._closure == Excavation.Closure.STOWING and game.car.freeze and not game.finished, "Work cannot hand over while the bucket is retracting")
	await _frames(35)
	_check(duty._closure == Excavation.Closure.HANDOVER and hud._work_button.text.begins_with("HAND OVER")
		and _arm_pose().is_equal_approx(stowed_arm), "The real bucket returns to its driving pose before the handover prompt")
	_tap(hud._work_button)
	_check(game.running and not game.finished and hud._duty_progress.text == "Cleared  ·  2/2   /   Spills  ·  1",
		"Handover shows cleared sites and spills while driving continues")
	var finished_duty := duty
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Excavation
	_check(game.running and not is_instance_valid(finished_duty) and duty.quality == 0.0 and duty.stage == 0 and duty.work_done == 0 and not game.car.freeze
		and _blockage_intact(0) and _blockage_intact(1) and game.car.global_position.distance_to(spawn) < 0.1
		and _arm_pose().is_equal_approx(stowed_arm) and game.lap_time < 1.0
		and _navigation_matches(Excavation.BAY_NAMES[0], duty.bays[0].global_position), "Restart restores the excavator, both blockages, empty hoppers, clock and first marker")
	for seed_value in Excavation.VARIANTS.size():
		await _verify_order(seed_value)
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._metro_target_label.text == "市中心排水溝 A" and hud._work_button.text.begins_with("挖取")
		and hud._duty_progress.text.contains("已清除  ·  0/2") and hud._duty_progress.text.contains("灑落  ·  0"), "City duty instructions, progress and navigation localize together")
	duty = game.duty as Excavation
	game.car.reset_to(duty.bays[0].global_transform.translated_local(Vector3(0.0, 0.76, -1.38)))
	await _frames(25)
	_press(KEY_F)
	await _frames(55)
	_check(hud._duty_detail.text == "踩油門向右轉" and hud._metro_target_label.text == "黃色料斗"
		and hud._work_button.text.begins_with("卸料") and game.car.work_tip_world().is_finite(),
		"At the nearest dig position the lifted bucket and localized swing cue are ready")
	await _finish()


func _verify_order(seed_value: int) -> void:
	var order := Excavation.new()
	order.shift_seed = seed_value
	city.add_child(order)
	order.setup("excavator", city)
	for index in order.bays.size():
		var side := -1.0 if (seed_value + index) % 2 == 0 else 1.0
		var offset := Vector3(1.28 * side, 0.76, -1.38 if seed_value < 2 else 1.88)
		game.car.reset_to(order.bays[index].global_transform.translated_local(offset).rotated_local(Vector3.UP, deg_to_rad(39.0 * side)))
		await _frames(25)
		var parked := game.car.global_transform
		order.operate(game.car)
		for frame in 55:
			order.advance(1.0 / 60.0, game.car, 0.0)
		var site: int = Excavation.VARIANTS[seed_value][index]
		_check(order.locked and order.detail == ("GO to swing right" if site == 0 else "BRAKE to swing left"),
			"Shift %d names the pedal at angled stop %s" % [seed_value, offset])
		order.throttle_input = float(site == 0)
		for frame in 140:
			order.advance(1.0 / 60.0, game.car, float(site == 1))
		order.throttle_input = 0.0
		_check(order._over_bin(game.car) and _point(game.car.work_tip_world()).distance_to(_point(order.target_position)) < 0.04,
			"Shift %d centers the load without repositioning the excavator" % seed_value)
		order.operate(game.car)
		for frame in 36:
			order.advance(1.0 / 60.0, game.car, 0.0)
		_check(game.car.global_transform == parked and order.work_done == index + 1, "Shift %d clears the chosen blockage" % seed_value)
	order.operate(game.car)
	for frame in 45:
		order.advance(1.0 / 60.0, game.car, 0.0)
	order.operate(game.car)
	_check(order.completed and order.quality == 0.0 and not order.locked, "Shift %d permits handover from the same parking pose" % seed_value)
	order.stop_tool()
	order.queue_free()


func _blockage_intact(index: int) -> bool:
	return duty.work_done == 0 and duty._pieces[index].visible and not duty._bins[index].visible and not duty._load.visible and not duty.park_lock


func _arm_pose() -> Vector3:
	var dipper := game.car._fleet_bodywork.work_tip.get_parent_node_3d().get_parent_node_3d()
	var boom := dipper.get_parent_node_3d()
	return Vector3(dipper.rotation.x, boom.rotation.x, boom.get_parent_node_3d().rotation.y)


func _navigation_matches(caption: String, target: Vector3) -> bool:
	var hud := game.hud
	var point := _point(target)
	var path: PackedVector2Array = hud._map.nav_path
	return city.nav_target_name == caption and city.nav_target_pos == point and hud._duty_panel.visible and not hud._metro_mode_button.visible \
		and hud._metro_target_label.text == caption and path.size() > 1 and path[-1] == point \
		and city.guidance._destination.visible and _point(city.guidance._destination.position) == point


func _drive_to(target: Vector3, check_moving: bool) -> bool:
	var braking := false
	var collision := false
	for frame in 1100:
		var car := game.car
		var remaining := car.global_position.z - target.z
		var steering := clampf((target.x - car.global_position.x) * 0.55, -0.5, 0.5)
		Driver.release()
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		braking = braking or remaining <= 0.55
		var speed := car.speed_kph / 3.6
		var requested_speed := 4.0 if remaining > 5.0 else 1.75
		if braking:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("accelerate", clampf((requested_speed - speed) * 0.9, 0.01, 1.0))
		elif speed > requested_speed + 0.2:
			Input.action_press("brake", 0.2)
		await process_frame
		collision = collision or car.obstacle_contact
		if check_moving and remaining < 1.1 and car.speed_kph > 2.5:
			_press(KEY_F)
			_check(_blockage_intact(0), "An aligned bucket cannot take soil while the excavator is still moving")
			check_moving = false
		if braking and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			await _frames(6)
			return not collision and not check_moving
	Driver.release()
	return false


func _point(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)


func _brake_touch(pressed: bool) -> void:
	var pedal := game.hud._brake
	var event := InputEventScreenTouch.new()
	event.position = pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	event.index = 5
	event.pressed = pressed
	root.push_input(event, true)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(key: Key) -> void:
	_key(key, true)
	_key(key, false)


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
	print("Metro excavator duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
