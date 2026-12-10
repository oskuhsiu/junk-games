extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Excavation = preload("res://scripts/metro_excavator_duty.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/circuit_driver.gd")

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
	_check(hud._event.text == "Drain Clearance", "Selecting Excavator still offers Drain Clearance first")
	_tap(hud._event)
	_check(hud._event.text == "Drain & Deliver", "The existing Drain & Deliver call is still next")
	_tap(hud._event)
	city = game.track as City
	duty = game.duty as Excavation
	if not _check(city != null and duty != null and hud._course.text == "Metro City"
		and hud._event.text == Excavation.CALL[1] and hud._drive_button.text.begins_with("TAKE JOB"), "Garage Event offers a separate Metro City excavator call"):
		await _finish()
		return
	var event_font := hud._event.get_theme_font("font")
	var title_width := event_font.get_string_size(hud._event.text, HORIZONTAL_ALIGNMENT_CENTER, -1, hud._event.get_theme_font_size("font_size")).x
	var left_arrow := hud._event.get_child(0) as Label
	_check(title_width < hud._event.size.x - 2.0 * left_arrow.get_rect().end.x, "The City call title fits between the Event arrows")
	_tap(hud._drive_button)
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
	for offset: Vector3 in [Vector3(0.0, 0.76, -0.90), Vector3(0.78, 0.76, 0.55), Vector3(0.85, 0.76, 0.55), Vector3(0.85, 0.76, -0.55)]:
		game.car.reset_to(duty.bays[0].global_transform.translated_local(offset))
		await _frames(25)
		_press(KEY_F)
		_check(game.car.grounded and _blockage_intact(0) and not game.car.freeze and hud._duty_detail.text == "Stop in the marked bay",
			"Dig rejects the unreachable stopped pose at %s and leaves the vehicle free to align" % offset)
	game.car.reset_to(duty.bays[0].global_transform.translated_local(Vector3(0.64, 0.76, 0.55)).rotated_local(Vector3.UP, deg_to_rad(9.5)))
	await _frames(25)
	_check(hud._duty_detail.text == "Ready to dig", "The approach arrow leads to an off-center, angled pose with a ready cue")
	_tap(hud._work_button)
	for frame in 240:
		if duty._over_bin(game.car):
			break
		await process_frame
	_press(KEY_F)
	_check(duty.work_done == 1 and duty._bins[0].visible, "An off-center scoop reaches the hopper and clears the blockage")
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
		var hopper := duty._bins[index].get_parent_node_3d()
		if not _check(duty._load.visible and not duty._pieces[index].visible and duty.park_lock and game.car.freeze
			and duty.work_done == index and hud._work_button.text.begins_with("TIP"), "Scooping with the work button loads the actual bucket but gives no clearance credit yet"):
			await _finish()
			return
		if index == 0:
			_press(KEY_F)
			_check(_blockage_intact(0) and duty.quality == 1.0 and not game.car.freeze, "Tipping away from the hopper spills and restores the blockage")
			_check(hud._duty_progress.get_line_count() == 1, "The progress and spill count fit on one line beside the clock")
			_press(KEY_F)
		await _frames(10)
		_check(_navigation_matches("Yellow Hopper", hopper.global_position) and duty._load.global_position.distance_to(game.car.work_tip_world()) < 0.035,
			"Hopper guidance moves to the actual receptacle while the scoop rides the bucket")
		for frame in 240:
			if duty._over_bin(game.car):
				break
			await process_frame
		var tip := hopper.to_local(game.car.work_tip_world())
		if not _check(duty._over_bin(game.car), "The swinging bucket reaches the yellow hopper (%s)" % tip):
			await _finish()
			return
		_press(KEY_F)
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
	_check(game.finished and hud._overlay_kind == "result" and hud._result_title.text == "DUTY LOG"
		and hud._result_splits[0].text == "Cleared  ·  2/2" and hud._result_splits[1].text == "Spills  ·  1"
		and game._record.has_section("dispatch/metro_city/excavator/metro_excavation_v1"), "Handover opens the City call's own Duty Log and saves the result")
	var finished_duty := duty
	_tap(hud._retry_button)
	await _frames(25)
	duty = game.duty as Excavation
	_check(game.running and not is_instance_valid(finished_duty) and duty.quality == 0.0 and duty.stage == 0 and duty.work_done == 0 and not game.car.freeze
		and _blockage_intact(0) and _blockage_intact(1) and game.car.global_position.distance_to(spawn) < 0.1
		and _arm_pose().is_equal_approx(stowed_arm) and game.lap_time < 1.0
		and _navigation_matches(Excavation.BAY_NAMES[0], duty.bays[0].global_position), "Retry restores the excavator, both blockages, empty hoppers, clock and first marker")
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._metro_target_label.text == "市中心排水溝 A" and hud._work_button.text.begins_with("挖取")
		and hud._duty_progress.text.contains("已清除  ·  0/2") and hud._duty_progress.text.contains("灑落  ·  0"), "City duty instructions, progress and navigation localize together")
	await _finish()


func _blockage_intact(index: int) -> bool:
	return duty.work_done == 0 and duty._pieces[index].visible and not duty._bins[index].visible and not duty._load.visible and not duty.park_lock


func _arm_pose() -> Vector3:
	var bucket := game.car._fleet_bodywork.work_tip.get_parent_node_3d()
	var boom := bucket.get_parent_node_3d()
	return Vector3(bucket.rotation.x, boom.rotation.x, boom.get_parent_node_3d().rotation.y)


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
		if check_moving and remaining < 1.1 and car.speed_kph > 1.0:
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
	print("Metro excavator duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
