extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 2
const BucketDuty = preload("res://scripts/metro_bucket_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/road_input.gd")

var game: RacingGame
var duty: BucketDuty
var city: City
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-bucket-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(1)
	var hud := game.hud
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("bucket_truck"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == BucketDuty.TITLE, "Garage offers " + BucketDuty.TITLE)
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	duty = game.duty as BucketDuty
	city = game.track as City
	if not _check(game.running and not game.free_drive and city != null and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(25)
	var spawn := game.car.global_position
	var stowed_height := game.car.work_tip_world().y
	var heights := [city.bucket_lamps[0].global_position.y, city.bucket_lamps[1].global_position.y]
	_check(game.running and game.camera.environment != null and game._sun.light_energy < 0.35
		and city.district_at(_point(city.bucket_lamps[0].global_position)) == "Old Town Alleys"
		and city.district_at(_point(city.bucket_lamps[1].global_position)) == "Transit Quarter"
		and heights[1] - heights[0] > 1.0 and _lamps(false, false), "The City shift opens at dusk with two differently sized unlit streetlamps")
	var corner: Vector2 = Roads.node_by_id("ring_w_old").pos
	_check(_point(city.bucket_lamps[0].global_position).distance_to(corner) < 30.0, "The first fixture serves the Old Town street corner")
	var crosswalk: Vector2
	for intersection in Roads.signal_intersections():
		if intersection.id == "transit_park":
			for approach: Dictionary in intersection.approaches:
				if approach.edge_id == "transit_outer_w__transit_park":
					crosswalk = approach.cross_pos
	_check(_point(city.bucket_lamps[1].global_position).distance_to(crosswalk) < 24.0, "The second fixture serves the Transit Quarter crossing")
	_check(_navigation(0) and duty.site.bays[0].get_node("WorkDirection/Arrow").is_visible_in_tree()
		and hud._work_button.text.begins_with("DEPLOY") and hud._duty_detail.text.ends_with("%.1f m" % heights[0]),
		"Route Assist and the HUD identify the first parking bay and lamp height")
	_press(KEY_N)
	_check(hud._map.nav_path.is_empty() and not city.guidance._destination.visible and hud._work_button.visible,
		"Disabling Route Assist keeps the work controls available")
	_press(KEY_N)
	_press(KEY_F)
	_check(_navigation(0) and not duty.locked and not game.car.freeze and duty.quality == 0.0, "Outside the bay, Work cannot deploy the bucket")
	if not _check(await _drive_to(0, [], true), "Drive from spawn into the Old Town bay and stop"):
		await _finish()
		return
	game.car.reset_to(duty.site.bays[0].global_transform.translated_local(Vector3(1.6, 0.76, 2.25)))
	await _frames(25)
	_check(game.car.grounded and hud._duty_detail.text == "Ready to deploy", "A truck parked with its centre in the bay can deploy even with a wheel outside")
	var parked := game.car.global_position
	_press(KEY_F)
	await _frames(2)
	_check(duty.locked and game.car.freeze and hud._work_button.text.begins_with("REPAIR"), "Keyboard Work deploys only once parked")
	_tap(hud._work_button)
	await _frames(4)
	_check(duty.quality == 1.0 and duty.work_done == 0 and _lamps(false, false) and duty.locked
		and hud._duty_objective.text == "Wrong height. Adjust and retry", "One wrong-height work press leaves the lamp dark and allows adjustment")
	_key(KEY_W, true)
	await _frames(105)
	_check(absf(game.car.work_tip_world().y - heights[0]) < 0.05 and hud._duty_objective.text == "Ready to repair"
		and not duty._boom_moving, "Holding GO stops the basket at the lamp and confirms the repair window")
	_key(KEY_W, false)
	await _frames(3)
	_key(KEY_SPACE, true)
	await _frames(25)
	_key(KEY_SPACE, false)
	await _frames(3)
	_check(game.car.work_tip_world().y < heights[0] - 0.25, "The first brake press lowers the bucket after an automatic stop")
	_key(KEY_W, true)
	await _frames(60)
	_key(KEY_W, false)
	await _frames(3)
	_key(KEY_W, true)
	for frame in 190:
		if game.car.work_tip_world().y > heights[0] + 0.48:
			break
		await process_frame
	_key(KEY_W, false)
	var raised := game.car.work_tip_world().y
	var brake := hud._brake
	_touch(_pedal_center(brake), true, 7)
	await _reach_height(heights[0], false)
	_touch(_pedal_center(brake), false, 7)
	print("First lift | raised %.3f m | lowered %.3f m | target %.3f m | %s" % [raised, game.car.work_tip_world().y, heights[0], hud._duty_detail.text])
	_check(raised > heights[0] + 0.4 and absf(game.car.work_tip_world().y - heights[0]) < 0.14
		and hud._duty_detail.text.ends_with("%.2f / %.2f m" % [game.car.work_tip_world().y, heights[0]])
		and game.car.global_position.is_equal_approx(parked) and is_zero_approx(game.car.speed_kph),
		"Keyboard accelerator raises and touch brake lowers the actual basket while the truck stays parked")
	_tap(hud._work_button)
	_check(duty.work_done == 1 and _lamps(true, false) and game.car.freeze and _navigation(0, false)
		and hud._work_button.text.begins_with("STOW BUCKET") and hud._duty_progress.get_line_count() == 1,
		"At the correct height, touch Work restores the actual lens and light and asks to stow")
	_key(KEY_W, true)
	await _frames(20)
	_key(KEY_W, false)
	_check(game.car.global_position.is_equal_approx(parked), "The vehicle stays locked after the repair until the bucket is stowed")
	_press(KEY_F)
	await _frames(2)
	_check(duty.stage == 1 and not duty.locked and not game.car.freeze and _navigation(1)
		and absf(game.car.work_tip_world().y - stowed_height) < 0.1
		and hud._duty_detail.text.ends_with("%.1f m" % heights[1]), "Stowing restores the travel pose and activates Transit Crosswalk guidance")
	var route := [Vector2(-435.0, 109.0), Vector2(-435.0, -333.0), Vector2(-435.0, -340.0),
		Vector2(-433.5, -344.7), Vector2(-430.0, -348.1), Vector2(-424.0, -349.6), Vector2(-373.0, -349.6),
		Vector2(-363.0, -347.7), Vector2(-354.0, -346.2)]
	if not _check(await _drive_to(1, route) and game.distance_driven > 540.0, "Drive between the two districts and park in the crosswalk bay"):
		await _finish()
		return
	_check(hud._duty_detail.text == "Ready to deploy", "The second bay confirms readiness before Work")
	_tap(hud._work_button)
	await _frames(2)
	var gas := hud._accelerator
	_touch(_pedal_center(gas), true, 3)
	await _frames(150)
	_check(absf(game.car.work_tip_world().y - heights[1]) < 0.05 and hud._duty_objective.text == "Ready to repair",
		"Touch GO holds the second lamp height, too")
	_touch(_pedal_center(gas), false, 3)
	await _frames(3)
	_touch(_pedal_center(gas), true, 3)
	await _reach_height(heights[1] + 0.38, true)
	_touch(_pedal_center(gas), false, 3)
	raised = game.car.work_tip_world().y
	_key(KEY_SPACE, true)
	await _reach_height(heights[1], false)
	_key(KEY_SPACE, false)
	_check(raised > heights[1] + 0.30 and absf(game.car.work_tip_world().y - heights[1]) < 0.14 and game.car.freeze,
		"Touch accelerator and keyboard brake reach the different Transit Quarter height")
	_press(KEY_F)
	_check(_lamps(true, true) and duty.work_done == 2 and duty.quality == 1.0 and game.car.freeze and not game.finished,
		"The second real light comes on and the shift still requires stowing")
	_tap(hud._work_button)
	_check(game.running and not game.finished and not duty.locked and hud._duty_progress.text == "Lamps lit  ·  2/2   /   Height errors  ·  1",
		"Final stow reports two restored lamps and one height error")
	var finished_duty := duty
	var old_glow := duty.site.glows[0]
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as BucketDuty
	_check(game.running and not is_instance_valid(finished_duty) and not is_instance_valid(old_glow) and _lamps(false, false)
		and duty.stage == 0 and duty.work_done == 0 and duty.quality == 0.0 and not game.car.freeze and _navigation(0)
		and game.car.global_position.distance_to(spawn) < 0.12 and absf(game.car.work_tip_world().y - stowed_height) < 0.1,
		"Restart resets both City fixtures, the score, spawn, route and travel pose")
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._metro_target_label.text == "舊城街口" and hud._work_button.text.begins_with("展開高空斗")
		and hud._duty_progress.text.contains("高度失誤"), "The City location, work action and metric localize together")
	hud.pause_requested.emit()
	_tap(hud._pause_garage)
	_check(game.free_drive and not game.running and hud._overlay_kind == "start" and hud.selected_free_drive_map == DrivingHud.Destination.METRO_CITY,
		"Returning to the Garage keeps Metro City selected for Free Drive")
	hud.open_free_drive_maps()
	_click(hud._destination_buttons[DrivingHud.Destination.PORT_ALDER])
	await _frames(2)
	_check(not game.track is City and game.camera.environment == null and game._sun.light_energy > 0.70, "Driving in Port Alder after the City shift restores daylight")
	await _finish()


func _drive_to(index: int, waypoints: Array, check_moving := false) -> bool:
	var bay := duty.site.bays[index]
	var target := _point(bay.global_position)
	var direction := _point(-bay.global_basis.z)
	var curve := Curve2D.new()
	curve.add_point(_point(game.car.global_position))
	for waypoint: Vector2 in waypoints:
		curve.add_point(waypoint)
	curve.add_point(target)
	var length := curve.get_baked_length()
	var stopping := false
	var collided := false
	for frame in 6000:
		var car := game.car
		var position := _point(car.global_position)
		var offset := curve.get_closest_offset(position)
		var remaining := length - offset
		var speed := car.speed_kph / 3.6
		var lookahead := 3.7 + speed * 0.23
		var aim := curve.sample_baked(minf(length, offset + lookahead), true) + direction * maxf(0.0, lookahead - remaining)
		var steer := clampf(_point(-car.global_basis.z).angle_to(position.direction_to(aim)) * 3.1, -1.0, 1.0)
		var speed_limit := 1.4 if remaining < 5.0 else (14.0 if index == 1 and position.y > -322.0 else 5.0)
		stopping = stopping or remaining < 0.40
		Driver.release()
		Input.action_press("steer_right", maxf(steer, 0.0))
		Input.action_press("steer_left", maxf(-steer, 0.0))
		if stopping or speed > speed_limit + 0.25:
			Input.action_press("brake", 1.0 if stopping else 0.35)
		else:
			Input.action_press("accelerate", clampf((speed_limit - speed) * 0.65, 0.01, 1.0))
		await process_frame
		collided = collided or car.obstacle_contact
		if check_moving and remaining < 0.95 and car.speed_kph > 1.5:
			_press(KEY_F)
			_check(not duty.locked and duty.quality == 0.0 and game.hud._duty_detail.text == "Stop before deploying the bucket",
				"A moving truck in the bay gets a stop instruction and cannot deploy the lift")
			check_moving = false
		if stopping and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			await _frames(6)
			print("Lamp bay %d | truck %s | driven %.1f m | collision %s" % [index + 1, car.global_position, game.distance_driven, collided])
			return duty._parked_for_bucket(car) and not collided and not check_moving
	Driver.release()
	print("Lamp bay %d not reached | truck %s | collision %s" % [index + 1, game.car.global_position, collided])
	return false


func _reach_height(target: float, raising: bool) -> void:
	for frame in 210:
		var height := game.car.work_tip_world().y
		if (raising and height >= target - 0.05) or (not raising and height <= target + 0.05):
			return
		await process_frame


func _navigation(index: int, expect_route := true) -> bool:
	var hud := game.hud
	var target := _point(duty.site.bays[index].global_position)
	var path: PackedVector2Array = hud._map.nav_path
	return city.nav_target_name == BucketDuty.LAMP_NAMES[index] and city.nav_target_pos == target and hud._metro_target_label.text == BucketDuty.LAMP_NAMES[index] \
		and (not expect_route or (path.size() > 1 and path[-1] == target)) and city.guidance._destination.visible \
		and _point(city.guidance._destination.position) == target and hud._map.poi_markers[0].pos == target


func _lamps(old_town: bool, transit: bool) -> bool:
	for index in 2:
		var on := old_town if index == 0 else transit
		var lens := city.bucket_lamps[index]
		var material := lens.material_override as StandardMaterial3D
		var glow := duty.site.glows[index]
		if duty.site.lamps[index] != lens or material.emission_enabled != on or glow.visible != on or glow.global_position.distance_to(lens.global_position) > 0.12:
			return false
	return true


func _point(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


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


func _tap(button: Button) -> void:
	_touch(button.get_global_rect().get_center(), true)
	_touch(button.get_global_rect().get_center(), false)


func _click(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)


func _pedal_center(pedal: TouchScreenButton) -> Vector2:
	return pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)


func _touch(position: Vector2, pressed: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	event.index = index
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
	print("Metro Bucket Truck duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
