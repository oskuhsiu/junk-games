extends SceneTree

const ForkliftDuty = preload("res://scripts/metro_forklift_duty.gd")
const WorksDuty = preload("res://scripts/works_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const Driver = preload("res://tools/circuit_driver.gd")
const RECORD := "dispatch/metro_city/forklift/" + ForkliftDuty.CALL[0]
const PARK_OFFSET := 1.23

var game: RacingGame
var duty: ForkliftDuty
var city: City
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-forklift-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(1)
	var hud := game.hud
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("forklift"):
		_tap(hud._vehicle)
	_check(game.duty is WorksDuty and hud._event.text == "Shelf Restock", "The original Shelf Restock garage event is still available")
	_tap(hud._event)
	duty = game.duty as ForkliftDuty
	city = game.track as City
	if not _check(duty != null and city != null and hud._event.text == ForkliftDuty.CALL[1] and hud._course.text == "Metro City",
		"Touch Garage Event selects Harbor Pallet Storage"):
		await _finish()
		return
	_tap(hud._drive_button)
	await _frames(25)
	var car := game.car
	var spawn := car.global_position
	var stowed_height := car.work_tip_world().y
	var pallet_a := duty._pallets[0]
	var pallet_b := duty._pallets[1]
	var floor_a := pallet_a.global_transform
	var floor_b := pallet_b.global_transform
	_check(game.running and city.district_at(_point(spawn)) == "Harborfront" and duty._pallets.size() == 2 and duty._racks.size() == 2
		and _navigation("Pallet A") and hud._duty_detail.text == "Pallet A  ·  Rack A Low" and hud._duty_objective.get_line_count() == 1
		and hud._duty_progress.get_line_count() == 1, "The City shift starts in Harborfront and names the pallet and shelf in the HUD")
	_press(KEY_N)
	await _frames(2)
	_check(hud._map.nav_path.is_empty() and not city.guidance._destination.visible and hud._work_button.visible,
		"Route Assist can be disabled without hiding Work")
	_press(KEY_N)
	_press(KEY_F)
	_check(duty._phase == ForkliftDuty.Phase.PICKUP and duty.quality == 0.0, "Work away from the pallet cannot pick it up")
	if not _check(await _drive(_park_at(floor_a) - Vector2(0.75, 0.0)), "Drive to a stop just short of the pallet"):
		await _finish()
		return
	_press(KEY_F)
	await _frames(5)
	_check(duty._phase == ForkliftDuty.Phase.PICKUP and hud._duty_detail.text == "Move forward a little",
		"Stopped short, Work keeps the pallet in place and the approach hint remains visible")
	if not _check(await _drive(_park_at(floor_a), [], false, true), "Drive to pallet A and stop with the actual forks aligned"):
		await _finish()
		return
	_check(hud._duty_detail.text == "Ready to pick up pallet" and duty._fork_stop.visible
		and duty._fork_stop.has_node("WorkDirection/Arrow") and _point(duty._fork_stop.global_position).distance_to(_park_at(floor_a)) < 0.1,
		"The painted marks and arrow indicate where aligned forks are ready to pick up the pallet")
	var shallow_insertion := floor_a.translated_local(Vector3(0, 0, 1.65)).rotated_local(Vector3.UP, deg_to_rad(12.5))
	shallow_insertion.origin.y = 0.76
	car.reset_to(shallow_insertion)
	await _frames(25)
	_tap(hud._work_button)
	await _frames(2)
	_check(duty._phase == ForkliftDuty.Phase.CARRY and _navigation("Rack A Low") and _carrying(pallet_a),
		"Touch Work picks up the original pallet with shallow, slightly angled forks and guides to Rack A Low")
	var route_chevrons := city.guidance._chevrons
	_check(hud._map.nav_path.size() == 2 and ForkliftDuty.APRON.has_point(hud._map.nav_path[0])
		and route_chevrons.visible and route_chevrons.multimesh.visible_instance_count > 0
		and route_chevrons.position.y + City.Guidance.CHEVRON_HEIGHT > ForkliftDuty.APRON_HEIGHT,
		"The local route stays in the apron on the map and draws chevrons above the apron surface")
	var travel_height := car.work_tip_world().y
	_press(KEY_F)
	_check(not duty.locked and is_equal_approx(car.work_tip_world().y, travel_height), "The forks can only be adjusted at a rack")

	var rack_a := duty._rack_socket(0, 0)
	var rack_b := duty._rack_socket(1, 1)
	var rack_b_low := duty._rack_socket(1, 0)
	if not _check(await _drive(_park_at(rack_b), [Vector2(257, 247), Vector2(262, 251.5), Vector2(266, 256), Vector2(270, 257.5)])
		and _carrying(pallet_a), "Turn through the marked loading lane carrying the original pallet to Rack B"):
		await _finish()
		return
	_check(hud._duty_detail.text == "Ready to adjust forks", "Aligned forks show a rack is available before Work")
	_tap(hud._work_button)
	await _frames(2)
	var lift_park := car.global_position
	_check(duty.locked and car.freeze and hud._work_button.text.begins_with("SET DOWN"), "Touch Work enters lift mode at a rack")
	await _height(rack_b_low.origin.y + ForkliftDuty.PALLET_BASE_OFFSET + 0.19, true, false)
	var raised := car.work_tip_world().y
	await _height(rack_b_low.origin.y + ForkliftDuty.PALLET_BASE_OFFSET, false, true)
	_check(raised > rack_b_low.origin.y + ForkliftDuty.PALLET_BASE_OFFSET + 0.14
		and absf(car.work_tip_world().y - rack_b_low.origin.y - ForkliftDuty.PALLET_BASE_OFFSET) < 0.06
		and car.global_position.is_equal_approx(lift_park) and _carrying(pallet_a), "Keyboard gas raises and touch brake lowers the forks and pallet without driving")
	_press(KEY_F)
	await _frames(3)
	_check(duty.quality == 1 and duty.work_done == 0 and pallet_a.global_transform.is_equal_approx(rack_b_low)
		and hud._duty_objective.text == "Misplaced  ·  Rack B Low" and _navigation("Rack B Low") and city.nav_color == ForkliftDuty.ERROR_COLOR,
		"The correct height at the wrong rack leaves pallet A at Rack B Low and records one mistake")
	_tap(hud._work_button)
	if not _check(duty._phase == ForkliftDuty.Phase.WITHDRAW and await _reverse_clear(rack_b_low)
		and duty._phase == ForkliftDuty.Phase.CARRY and _carrying(pallet_a) and duty.quality == 1,
		"Touch Work re-forks A from the occupied shelf and reversing clears the rack with no second mistake"):
		await _finish()
		return
	if not _check(await _drive(Vector2(252.5, 246.5), [Vector2(269, 257.5), Vector2(266, 256), Vector2(262, 251.5), Vector2(258, 246.5)], true)
		and await _drive(_park_at(rack_a), [Vector2(263, 246.5), Vector2(268, 246.5)]), "Reverse into the apron and drive A to the assigned rack"):
		await _finish()
		return
	_press(KEY_F)
	await _height(rack_a.origin.y + ForkliftDuty.PALLET_BASE_OFFSET, true, true)
	_tap(hud._work_button)
	await _frames(16)
	_check(duty.work_done == 0 and pallet_a.global_transform.is_equal_approx(rack_a) and game.car.work_tip_world().distance_to(rack_a.origin) < 0.8
		and hud._duty_objective.text == "Reverse to clear forks", "A correctly seated pallet is visible while the inserted forks leave the count unchanged")
	_key(KEY_S, true)
	await _frames(9)
	_key(KEY_S, false)
	Input.action_press("brake")
	await _frames(9)
	Driver.release()
	_check(duty.work_done == 0 and (rack_a.affine_inverse() * car.work_tip_world()).z < ForkliftDuty.Equipment.PALLET_HALF_DEPTH,
		"Selecting reverse and moving only part of the fork depth gives no credit")
	if not _check(await _reverse_clear(rack_a) and duty.work_done == 1 and pallet_a.global_transform.is_equal_approx(rack_a)
		and _navigation("Pallet B"), "A is counted after physical fork withdrawal and guidance advances to B"):
		await _finish()
		return
	if not _check(await _drive(Vector2(247.9, 257.5), [Vector2(268.5, 246.5), Vector2(264, 248), Vector2(259, 253), Vector2(254, 257.5)], true)
		and await _drive(_park_at(floor_b)), "Turn in reverse across the lane and line up on pallet B"):
		await _finish()
		return
	_tap(hud._work_button)
	if not _check(_carrying(pallet_b) and await _drive(_park_at(rack_a), [Vector2(257, 257.5), Vector2(261, 255.5), Vector2(265, 249), Vector2(270, 246.5)]),
		"Touch Work picks up B and the forklift can attempt the occupied A rack"):
		await _finish()
		return
	_press(KEY_F)
	await _height(rack_a.origin.y + ForkliftDuty.PALLET_BASE_OFFSET, true, false)
	_press(KEY_F)
	await _frames(2)
	var rejected_b := pallet_b.global_transform
	var rejected_bounds := _mesh_bounds(pallet_b)
	_check(duty.quality == 2 and duty.work_done == 1 and pallet_a.global_transform.is_equal_approx(rack_a)
		and not duty.locked and hud._duty_objective.text == "Misplaced  ·  Recovery Bay" and _navigation("Recovery Bay"),
		"Attempting occupied Rack A Low records one fault and directs to the floor recovery bay")
	_check(not rejected_bounds.intersects(_mesh_bounds(pallet_a))
		and not rejected_bounds.intersects(_mesh_bounds(duty._racks[0])) and not rejected_bounds.intersects(_mesh_bounds(duty._racks[1]))
		and rejected_b.origin.distance_to(duty._recovery_bay.global_position) < 2.1,
		"The rejected pallet rests clear of stored A and both rack structures")
	_press(KEY_F)
	_check(duty.quality == 2 and duty.work_done == 1 and pallet_b.global_transform.is_equal_approx(rejected_b),
		"Pressing Work at the occupied rack cannot retrieve B remotely or charge another fault")
	if not _check(await _drive(Vector2(255.5, 252.0), [Vector2(269, 246.5), Vector2(265, 247.5), Vector2(261, 251.5), Vector2(259, 252)], true)
		and await _drive(_park_at(rejected_b)), "Back away from Rack A and approach B in the recovery bay without contact"):
		await _finish()
		return
	_tap(hud._work_button)
	_check(_carrying(pallet_b) and duty.quality == 2 and duty.work_done == 1 and pallet_a.global_transform.is_equal_approx(rack_a),
		"Touch Work re-forks the original B while A stays delivered")
	if not _check(await _drive(Vector2(255.0, 257.5), [Vector2(269, 252), Vector2(266, 253), Vector2(262, 256.5), Vector2(259, 257.5)], true)
		and await _drive(_park_at(rack_b), [Vector2(262, 257.5), Vector2(269, 257.5)]) and _carrying(pallet_b),
		"Back out from the recovery bay with B and carry it to Rack B"):
		await _finish()
		return
	_press(KEY_F)
	await _height(rack_b_low.origin.y + ForkliftDuty.PALLET_BASE_OFFSET, true, false)
	_press(KEY_F)
	_check(duty.quality == 3 and duty.work_done == 1 and pallet_b.global_transform.is_equal_approx(rack_b_low)
		and hud._duty_objective.text == "Misplaced  ·  Rack B Low", "The correct rack at the wrong height records exactly one additional mistake")
	_press(KEY_F)
	if not _check(await _reverse_clear(rack_b_low) and _carrying(pallet_b) and await _drive(_park_at(rack_b)),
		"B can be collected from the wrong shelf and driven back into the same rack"):
		await _finish()
		return
	_tap(hud._work_button)
	await _height(rack_b.origin.y + ForkliftDuty.PALLET_BASE_OFFSET, true, true)
	_check(absf(car.work_tip_world().y - rack_b.origin.y - ForkliftDuty.PALLET_BASE_OFFSET) < 0.035,
		"The touch accelerator reaches the stated high rack height")
	_tap(hud._work_button)
	if not _check(duty.work_done == 1 and pallet_b.global_transform.is_equal_approx(rack_b)
		and await _reverse_clear(rack_b) and duty.work_done == 2 and not game.finished and _navigation("Handover"),
		"B remains on the high shelf and only credits the delivery after reversing clear"):
		await _finish()
		return
	_press(KEY_F)
	_check(not game.finished, "Handover refuses Work outside the marked bay")
	if not _check(await _drive(Vector2(251.5, 252.0), [Vector2(269, 257.5), Vector2(265, 255.5), Vector2(261, 252.5), Vector2(257, 252)], true)
		and await _drive(_point(duty._handover.global_position)), "Drive into the handover bay from the rack"):
		await _finish()
		return
	_check(hud._duty_detail.text == "Ready to hand over" and not duty._fork_stop.visible, "The handover bay confirms readiness and clears the fork marks")
	_tap(hud._work_button)
	_check(game.finished and hud._result_title.text == "DUTY LOG" and hud._result_splits[0].text == "Stored  ·  2/2"
		and hud._result_splits[1].text == "Wrong drops  ·  3" and game._record.get_value(RECORD, "quality", -1) == 3,
		"The handover writes the correct count and mistakes to Duty Log and the record")
	_tap(hud._retry_button)
	await _frames(25)
	duty = game.duty as ForkliftDuty
	_check(game.running and not is_instance_valid(pallet_a) and not is_instance_valid(pallet_b) and duty.work_done == 0 and duty.quality == 0
		and duty._pallets[0].global_transform.is_equal_approx(floor_a) and duty._pallets[1].global_transform.is_equal_approx(floor_b)
		and game.car.global_position.distance_to(spawn) < 0.1 and absf(game.car.work_tip_world().y - stowed_height) < 0.05
		and _navigation("Pallet A") and game._record.get_value(RECORD, "quality", -1) == 3,
		"Touch Retry returns both pallets to unloading, clears the racks and resets lift and shift progress")
	preferences.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	hud.preferences_applied.emit(preferences)
	await _frames(2)
	_check(hud._work_button.text.begins_with("叉起棧板") and hud._duty_detail.text.contains("A 架低層")
		and hud._duty_progress.text.contains("錯放") and hud._duty_progress.get_line_count() == 1,
		"The work, shelf and mistake labels fit the localized HUD")
	_press(KEY_P)
	_tap(hud._pause_garage)
	hud._event.grab_focus()
	_press(KEY_LEFT)
	_check(game.duty is WorksDuty and not game.track is City, "The keyboard Event selector returns to the original shift")
	_press(KEY_RIGHT)
	hud._drive_button.grab_focus()
	_press(KEY_ENTER)
	await _frames(25)
	_check(game.running and game.duty is ForkliftDuty and game.car.global_position.distance_to(spawn) < 0.1,
		"The keyboard Event selector and Enter start the Harborfront job")
	await _finish()


func _park_at(socket: Transform3D) -> Vector2:
	return _point(socket.origin + socket.basis.z * PARK_OFFSET)


func _mesh_bounds(assembly: Node3D) -> AABB:
	var bounds := AABB()
	for mesh: MeshInstance3D in assembly.find_children("*", "MeshInstance3D", true, false):
		var part := mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(part) if bounds.has_volume() else part
	assert(bounds.has_volume())
	return bounds


func _carrying(pallet: Node3D) -> bool:
	var car := game.car
	var on_forks := car.work_tip_world() + car.global_basis.z * ForkliftDuty.FORK_CENTER_DEPTH
	return (pallet.global_position + Vector3.UP * ForkliftDuty.PALLET_BASE_OFFSET).distance_to(on_forks) < 0.10


func _reverse_clear(socket: Transform3D) -> bool:
	var target := _point(socket.origin + socket.basis.z * 2.9)
	_key(KEY_S, true)
	for frame in 100:
		if _point(game.car.global_position).x <= target.x:
			break
		await process_frame
	_key(KEY_S, false)
	Input.action_press("brake")
	await _frames(12)
	Driver.release()
	return (socket.affine_inverse() * game.car.work_tip_world()).z > ForkliftDuty.Equipment.PALLET_HALF_DEPTH


func _drive(target: Vector2, waypoints: Array[Vector2] = [], reversing := false, test_moving := false) -> bool:
	var car := game.car
	var curve := Curve2D.new()
	curve.add_point(_point(car.global_position))
	for waypoint: Vector2 in waypoints:
		curve.add_point(waypoint)
	curve.add_point(target)
	var length := curve.get_baked_length()
	var tangent := Vector2.LEFT if reversing else Vector2.RIGHT
	var drive_action := "reverse" if reversing else "accelerate"
	var collided := false
	var stopping := false
	for frame in 1150:
		var position := _point(car.global_position)
		var offset := curve.get_closest_offset(position)
		var remaining := length - offset
		var speed := car.speed_kph / 3.6
		var lookahead := 2.4 + speed * 0.18
		var aim := curve.sample_baked(minf(length, offset + lookahead)) + tangent * maxf(0.0, lookahead - remaining)
		var heading := _point(car.global_basis.z) if reversing else _point(-car.global_basis.z)
		var steer := clampf(heading.angle_to(position.direction_to(aim)) * (-3.2 if reversing else 3.2), -1.0, 1.0)
		var speed_limit := 0.86 if remaining < 3.2 else 2.6
		stopping = stopping or remaining < 0.10
		Driver.release()
		Input.action_release("reverse")
		Input.action_press("steer_right", maxf(steer, 0.0))
		Input.action_press("steer_left", maxf(-steer, 0.0))
		if stopping or speed > speed_limit + 0.19:
			Input.action_press("brake", 1.0 if stopping else 0.4)
		else:
			Input.action_press(drive_action, clampf((speed_limit - speed) * 0.58, 0.025, 0.82))
		await process_frame
		collided = collided or car.obstacle_contact
		if test_moving and remaining < 0.28 and speed > 0.45:
			_press(KEY_F)
			_check(duty._phase == ForkliftDuty.Phase.PICKUP and game.hud._duty_detail.text == "Stop before using the forks",
				"Moving through the pickup marks shows a stop instruction and Work cannot take the pallet")
			test_moving = false
		if stopping and car.speed_kph < 0.12:
			break
	Driver.release()
	Input.action_release("reverse")
	await _frames(5)
	var final_position := _point(car.global_position)
	var facing := _point(-car.global_basis.z)
	print("Drive %s to %s | parked %s | heading %s | collision %s" % ["reverse" if reversing else "forward", target, final_position, facing, collided])
	return stopping and final_position.distance_to(target) < 0.28 and facing.dot(Vector2.RIGHT) > 0.982 and not collided and not test_moving


func _height(target: float, raising: bool, touch: bool) -> void:
	var key := KEY_W if raising else KEY_SPACE
	var pedal := game.hud._accelerator if raising else game.hud._brake
	var position := pedal.get_global_transform_with_canvas() * (pedal.texture_normal.get_size() * 0.5)
	if touch:
		_touch(position, true, 5)
	else:
		_key(key, true)
	for frame in 210:
		var height := game.car.work_tip_world().y
		if (raising and height >= target - 0.028) or (not raising and height <= target + 0.028):
			break
		await process_frame
	if touch:
		_touch(position, false, 5)
	else:
		_key(key, false)
	print("Fork height %.3f m | target %.3f m | %s" % [game.car.work_tip_world().y, target, game.hud._duty_detail.text])


func _navigation(label: String) -> bool:
	var hud := game.hud
	var path: PackedVector2Array = hud._map.nav_path
	return city.nav_target_name == label and city.nav_target_pos == _point(duty.target_position) and hud._metro_target_label.text == label \
		and not path.is_empty() and path[-1] == city.nav_target_pos and city.guidance._destination.visible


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
	Driver.release()
	Input.action_release("reverse")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro Forklift duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
