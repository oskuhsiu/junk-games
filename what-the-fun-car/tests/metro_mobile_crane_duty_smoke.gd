extends SceneTree

const Crane = preload("res://scripts/metro_mobile_crane_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const Civic = preload("res://scripts/civic_duty.gd")
const RECORD := "dispatch/metro_city/mobile_crane/" + Crane.CALL[0]

var game: RacingGame
var city: City
var duty: Crane
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-mobile-crane-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	var hud := game.hud
	for index in RacingGame.VEHICLE_IDS.find("mobile_crane"):
		_tap(hud._vehicle)
	_check(game.duty is Civic and hud._event.text == "Unloading Day", "Garage retains the Dock crane assignment")
	_tap(hud._event)
	city = game.track as City
	duty = game.duty as Crane
	if not _check(city != null and duty != null and hud._course.text == "Metro City" and hud._event.text == Crane.CALL[1] and hud._drive_button.text.begins_with("TAKE JOB"),
		"Touch selects the separate City job from the ordinary Garage Event picker"):
		await _finish()
		return
	_tap(hud._drive_button)
	await _frames(25)
	var car := game.car
	var old := duty._units[0]
	var replacement := duty._units[1]
	var old_origin := old.global_position
	var replacement_origin := replacement.global_position
	var spawn := car.global_position
	var stowed_tip := car._fleet_bodywork.body.to_local(car.work_tip_world())
	var supports: Array[Node3D] = car._fleet_bodywork.supports
	var original_support := supports[0].position
	var lane := City.Roads.distance_to_roads(Crane.PASSENGER_LANE.get_center())
	_check(game.running and city.has_node("CentralTerminal/TerminalConcourse") and city.district_at(Crane.PARK_CENTER) == "Transit Quarter"
		and not city.CityLayout.RAIL_ENTRY.intersects(Crane.APRON) and lane.edge.id == "transit_w__transit_e" and lane.dist_asphalt < 0.0
		and duty._signs.values().has("PASSENGER DROP-OFF") and _navigation(Crane.PARK_NAME),
		"The site uses the existing Transit Quarter terminal and the real road beside its independent rail bay")
	_check(duty._base.visible and duty._recycling.visible and Crane.APRON.has_point(_point(old_origin)) and Crane.APRON.has_point(_point(replacement_origin))
		and duty._parking.get_node("WorkDirection/Arrow").is_visible_in_tree()
		and hud._duty_objective.text == "Park facing the arrow" and hud._work_button.text.begins_with("DEPLOY LEGS"),
		"Parking direction, both equipment positions and the opening step are visible")
	_press(KEY_F)
	_check(not duty.locked and duty.quality == 0.0 and duty.detail == "Center the crane on the arrow", "The crane cannot deploy outside the bay")
	car.reset_to(Transform3D(Crane.FACING.rotated(Vector3.UP, PI), Vector3(Crane.PARK_CENTER.x, 0.76, Crane.PARK_CENTER.y)))
	await _frames(25)
	_press(KEY_F)
	_check(not duty.locked and duty.quality == 0.0 and Crane.PARK_OUTLINE.encloses(car.road_footprint()), "A stationary crane facing against the arrow cannot deploy")
	var unreachable := Crane.PARK_CENTER + Vector2(0.63, 0.26)
	car.reset_to(Transform3D(Crane.FACING, Vector3(unreachable.x, 0.76, unreachable.y)))
	await _frames(25)
	_check(car.grounded and car.linear_velocity.length_squared() <= Crane.PARK_SPEED * Crane.PARK_SPEED
		and car.global_basis.z.dot(Crane.FACING.z) >= Crane.PARK_ALIGNMENT and Crane.PARK_OUTLINE.encloses(car.road_footprint()),
		"The reported edge position is grounded, stopped, facing the arrow and entirely inside the bay")
	_press(KEY_F)
	_check(not duty.locked and not car.freeze and duty.quality == 0.0 and duty.detail == "Move closer to the center mark",
		"Parking beyond the hook's reach asks for repositioning before the crane locks")
	var offset_stop := Crane.PARK_CENTER + Vector2(0.48, 0.0)
	car.reset_to(Transform3D(Crane.FACING.rotated(Vector3.UP, deg_to_rad(10.2)), Vector3(offset_stop.x, 0.76, offset_stop.y)))
	await _frames(25)
	_check(hud._duty_detail.text == "Ready to set the legs", "The wider outline and direction arrows show readiness at an off-center, angled pose")
	_tap(hud._work_button)
	_check(duty.locked and car.freeze and duty._phase == Crane.Phase.DEPLOY, "The crane can deploy when parked off the center mark within the work window")
	_press(KEY_R)
	await _frames(25)
	duty = game.duty as Crane
	car = game.car
	old = duty._units[0]
	replacement = duty._units[1]
	supports = car._fleet_bodywork.supports
	if not _check(await _park(), "Drive from the approach into the bay, reject deployment while moving, then park"):
		await _finish()
		return
	_tap(hud._work_button)
	_check(duty.locked and car.freeze and duty._phase == Crane.Phase.DEPLOY, "Touch work locks driving before the legs extend")
	await _frames(36)
	var parked := car.global_transform
	_check(duty._phase == Crane.Phase.LIFT and supports.size() == 4 and supports.all(func(leg: Node3D) -> bool:
		return absf(leg.position.x) > absf(original_support.x) and leg.position.y < original_support.y
	) and _navigation(Crane.UNIT_NAMES[0]), "Four visible legs deploy and the work target switches to the old unit")
	if not _check(await _slew_to(Crane.STAGING, true, true), "Touch Brake slews the real hook over the replacement without moving the parked crane"):
		await _finish()
		return
	_press(KEY_F)
	_check(_hanging(replacement) and car.global_transform.is_equal_approx(parked), "Work latches the replacement when its lifting eye is below the real hook")
	await _slew_to(Crane.BASE, false)
	_press(KEY_F)
	await _frames(2)
	_check(duty.quality == 1.0 and duty._carried == -1 and duty.work_done == 0 and old.global_position == old_origin
		and replacement.global_position == replacement_origin and hud._duty_detail.text == "Old unit still on the base", "Occupied base rejects one drop and leaves both units accessible")
	_tap(hud._work_button)
	await _frames(2)
	_check(_hanging(old) and _navigation(Crane.RECYCLING_NAME), "Touch Work rehooks the old unit and marks its recycling destination")
	var lane_target := Crane.PARK_CENTER + Vector2(-0.30, 2.69)
	if not _check(await _slew_to(lane_target, false), "Keyboard Gas swings the load over the actual open passenger lane"):
		await _finish()
		return
	_press(KEY_F)
	await _frames(2)
	_check(duty.quality == 2.0 and duty._carried == -1 and old.global_position == old_origin
		and hud._duty_detail.text == "Passenger drop-off lane is open" and _lane_is_clear(), "Lane refusal increments once and returns the unit to dry ground, leaving the lane open")
	_press(KEY_F)
	_check(duty._carried == -1 and duty.quality == 2.0, "Work cannot latch a unit with the hook away from the lifting points")
	await _slew_to(Crane.BASE, true)
	_press(KEY_F)
	var off_grid := Vector2(-40.25, -370.87)
	await _slew_to(off_grid, true)
	_press(KEY_F)
	await _frames(2)
	_check(duty.quality == 3.0 and duty._carried == -1 and old.global_position == old_origin
		and hud._duty_detail.text == "Outside the drop outline", "Off-grid refusal increments once and permits another pickup")
	await _slew_to(Crane.BASE, false)
	_press(KEY_F)
	_check(_hanging(old), "Real hook can retrieve the original unit after each rejected drop")
	await _slew_to(Crane.RECYCLING, true, false, true)
	_tap(hud._work_button)
	await _frames(2)
	_check(duty.work_done == 1 and _point(old.global_position) == Crane.RECYCLING and old.global_position.y > Crane.APRON_HEIGHT
		and _navigation(Crane.UNIT_NAMES[1]) and not game.finished, "Old unit seats in the recycling pad before the replacement becomes due")
	await _slew_to(Crane.STAGING, false)
	_tap(hud._work_button)
	_check(_hanging(replacement), "The staged replacement remains available after correcting the sequence")
	await _slew_to(Crane.BASE, false, false, true)
	_press(KEY_F)
	await _frames(2)
	_check(duty.work_done == 2 and _point(replacement.global_position) == Crane.BASE and replacement.global_position.y == old_origin.y
		and car.global_transform.is_equal_approx(parked) and duty.locked and not game.finished and hud._work_button.text.begins_with("STOW SUPPORTS"),
		"Both units are seated with the chassis still locked and results pending")
	_tap(hud._work_button)
	await _frames(11)
	_check(not game.finished and duty.locked and duty._legs < 1.0 and duty._legs > 0.0, "Completion waits while the outriggers visibly retract")
	await _frames(28)
	_check(game.finished and duty.completed and not duty.locked and supports[0].position == original_support
		and car._fleet_bodywork.body.to_local(car.work_tip_world()).distance_to(stowed_tip) < 0.06 and hud._result_title.text == "DUTY LOG"
		and hud._result_splits[0].text == "Units placed  ·  2/2" and hud._result_splits[1].text == "Lift faults  ·  3"
		and game._record.get_value(RECORD, "quality", -1) == 3, "Stowed crane opens the ordinary Duty Log and saves all three faults")
	var finished := duty
	_tap(hud._retry_button)
	await _frames(25)
	duty = game.duty as Crane
	_check(not is_instance_valid(finished) and game.running and duty.work_done == 0 and duty.quality == 0.0 and duty._carried == -1
		and duty._units[0].global_position == old_origin and duty._units[1].global_position == replacement_origin
		and not game.car.freeze and game.car.global_position.distance_to(spawn) < 0.08 and game.car._fleet_bodywork.supports[0].position == original_support
		and _navigation(Crane.PARK_NAME), "Touch Retry restores equipment, crane pose, driving, navigation and fault count")
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._duty_objective.text == "依箭頭方向停車" and hud._work_button.text.begins_with("展開支腿") and hud._duty_progress.text.contains("吊掛失誤"),
		"Localized work and result terms appear in the duty HUD")
	_press(KEY_P)
	_tap(hud._pause_garage)
	hud._event.grab_focus()
	_press(KEY_LEFT)
	_check(game.duty is Civic and not game.track is City, "Keyboard Event selection returns to the original Dock crane assignment")
	await _finish()


func _park() -> bool:
	var car := game.car
	var moving_refused := false
	var collided := false
	var braking := false
	for frame in 450:
		var remaining := Crane.PARK_CENTER.x - car.global_position.x
		var speed := car.speed_kph / 3.6
		collided = collided or car.obstacle_contact
		if not moving_refused and Crane.PARK_OUTLINE.encloses(car.road_footprint()) and speed > 0.4:
			_press(KEY_F)
			moving_refused = not duty.locked and duty.detail == "Stop before setting the legs"
		braking = braking or remaining <= speed * speed / 22.0 + 0.09
		if braking:
			Input.action_release("accelerate")
			Input.action_press("brake")
		elif speed < 2.1:
			Input.action_press("accelerate", clampf((2.1 - speed) * 1.1, 0.06, 1.0))
		if braking and speed < 0.03:
			Input.action_release("accelerate")
			Input.action_release("brake")
			print("PARK ", car.global_position, " footprint ", car.road_footprint(), " contact ", collided)
			return moving_refused and not collided and Crane.PARK_OUTLINE.encloses(car.road_footprint())
		await process_frame
	return false


func _slew_to(target: Vector2, increase: bool, touch := false, keep_clear := false) -> bool:
	var key := KEY_SPACE if increase else KEY_W
	var pedal := game.hud._brake if increase else game.hud._accelerator
	var position := pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	if touch:
		_touch(position, true, 5)
	else:
		_key(key, true)
	var clear := true
	for frame in 440:
		var point := _point(game.car.work_tip_world())
		if keep_clear:
			var load := Rect2(point - Crane.UNIT_SIZE * 0.5, Crane.UNIT_SIZE)
			clear = clear and not Crane.PASSENGER_LANE.intersects(load)
		if point.distance_to(target) < 0.28:
			break
		await process_frame
	if touch:
		_touch(position, false, 5)
	else:
		_key(key, false)
	var tip := _point(game.car.work_tip_world())
	print("SLEW ", tip, " toward ", target, " angle ", duty._angle, " clear ", clear)
	return _check(tip.distance_to(target) < 0.28 and clear, "Physical hook reaches %s with requested lane clearance" % target)


func _lane_is_clear() -> bool:
	var space := city.get_world_3d().direct_space_state
	for x: float in [-50.0, -44.0, -38.0, -36.0]:
		for depth: float in [0.70, 2.0, 4.1]:
			var z := Crane.PASSENGER_LANE.position.y + depth
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, 4.0, z), Vector3(x, 0.15, z))
			if not space.intersect_ray(query).is_empty():
				return false
	return true


func _hanging(unit: Node3D) -> bool:
	return (unit.global_position + Vector3.UP * Crane.LIFT_EYE).distance_to(game.car.work_tip_world()) < 0.04 and unit.global_position.y > 1.0


func _navigation(label: String) -> bool:
	var hud := game.hud
	return city.nav_target_name == label and hud._metro_target_label.text == label and not hud._map.nav_path.is_empty() \
		and hud._map.nav_path[-1] == city.nav_target_pos and city.guidance._destination.visible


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
	var position := button.get_global_rect().get_center()
	_touch(position, true)
	_touch(position, false)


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
	for action in RacingGame.DRIVE_ACTIONS:
		Input.action_release(action)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro Mobile Crane duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
