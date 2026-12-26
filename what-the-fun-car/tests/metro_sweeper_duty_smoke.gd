extends SceneTree

const Shift = preload("res://tests/metro_shift_check.gd")
const SHIFT_SEED := 2
const City = preload("res://scripts/metro_city.gd")
const Sweeper = preload("res://scripts/metro_sweeper_duty.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const Driver = preload("res://tools/road_input.gd")
const BRUSH_LANE := Sweeper.CURB_OFFSET - 0.87

var game: RacingGame
var duty: Sweeper
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-sweeper-duty-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	var hud := game.hud
	hud.preferences_applied.emit(preferences)
	for index in RacingGame.VEHICLE_IDS.find("street_sweeper"):
		_tap(hud._vehicle)
	_check(hud._metro_duty_button.is_visible_in_tree() and hud._metro_duty_button.text == Sweeper.TITLE, "Garage offers " + Sweeper.TITLE)
	game._shift_random.seed = SHIFT_SEED
	_tap(hud._metro_duty_button)
	duty = game.duty as Sweeper
	if not _check(game.running and not game.free_drive and game.track is City and duty != null and duty.shift_seed >= 0,
		"Tapping the job starts a generated Metro City shift"):
		await _finish()
		return
	await _frames(28)
	_check(game.running and hud._duty_objective.text == Sweeper.CURB_NAMES[0] and hud._duty_progress.text.begins_with("0/16 cleaned")
		and hud._duty_progress.get_line_count() == 1 and hud._work_button.text.begins_with("LOWER BRUSH")
		and (game.track as City).nav_target_name == Sweeper.CURB_NAMES[0], "Taking the job presents the first curb, current progress, route marker and work control")
	_check(duty._litter.size() == 16 and _trail_on_road(0) and _trail_on_road(1), "Both visible litter trails use separate original Lantern Street edges")
	var direction := duty._litter[0].get_parent().get_node_or_null("WorkDirection") as Node3D
	_check(direction != null and direction.is_visible_in_tree() and direction.position.x < 0.0
		and direction.global_basis.z.dot(Sweeper._street_pose(0, 0, 0, 0).basis.z) > 0.99,
		"The sweeping arrows mark the side of the trail and point along the street")
	var lifted_y := game.car.work_tip_world().y
	_check(await _drive_along(0, 8, 4) and duty.work_done == 0 and is_zero_approx(duty.quality), "Driving along the trail with the brush raised leaves it intact")
	await _place(0, -9, BRUSH_LANE - 1.25)
	_key(KEY_F)
	await _frames(3)
	_check(duty._brush_down and game.car.work_tip_world().y < lifted_y - 0.20 and game.car.to_local(game.car.work_tip_world()).x > 0.80
		and hud._work_button.text.begins_with("RAISE BRUSH"), "F lowers the physical brush on the right")
	_check(await _drive_along(0, 8, 4) and duty.work_done == 0 and duty.quality > 1.0, "A pass outside the strip leaves litter and accumulates empty brush time")
	_tap(hud._work_button)
	await _frames(3)
	_check(not duty._brush_down and game.car.work_tip_world().y > lifted_y - 0.08, "Touching the work button raises the same brush")
	await _place(0, 9, -3.3, true)
	_tap(hud._work_button)
	_check(await _drive_along(0, -8, 4) and duty.work_done == 0, "A lowered brush in the legal opposing lane fails to reach the marked curb")
	_key(KEY_F)
	await _place(0, -7, BRUSH_LANE - 0.95)
	_check(hud._duty_detail.text == "Lower the brush now", "The road-side edge of the strip offers the brush cue")
	_tap(hud._work_button)
	if not _check(await _drive_along(0, 8, 4) and duty.work_done == 8 and _visible_trail(0) == 0 and _visible_trail(1) == 8
		and hud._duty_objective.text == Sweeper.CURB_NAMES[1] and (game.track as City).nav_target_name == Sweeper.CURB_NAMES[1],
		"A straight pass at the edge of the brush cue clears the first trail and advances the live target (%d cleaned)" % duty.work_done):
		await _finish()
		return
	_key(KEY_F)
	await _place(0, 8, BRUSH_LANE)
	if not await _check_crossing():
		await _finish()
		return
	_tap(hud._work_button)
	_check(await _drive_along(1, 8, 4) and duty.completed and _result(1), "Driving back onto the curb completes the duty and logs all three results")
	_check(await Shift.next_order(game), "A different order arrives automatically in the same vehicle and city")
	game._shift_random.seed = SHIFT_SEED
	_key(KEY_R)
	await _frames(28)
	duty = game.duty as Sweeper
	_check(game.running and duty.stage == 0 and duty.work_done == 0 and _visible_trail(0) == 8 and _visible_trail(1) == 8 and not duty._brush_down
		and is_zero_approx(duty.quality) and duty._pause_entries == 0 and duty._crossing_elapsed < 0 and not duty._crossing_sign.visible
		and is_equal_approx(duty._walkers[0].node.position.x, Sweeper.CROSSING_SIDEWALK), "Restart restores both trails, the brush, counters and pedestrians")
	await _place(0, -9, BRUSH_LANE + 0.95)
	_check(await _drive_along(0, 8, 4, true) and duty.work_done == 8 and duty.quality == 0.0,
		"Following the cue near the sidewalk clears the first curb without empty time between pieces of litter")
	_check(await _drive_along(1, -17, 7) and duty._paused and await _wait_until_clear() and duty._pause_entries == 0,
		"Stopping outside the crossing with the brush up lets pedestrians finish with zero incidents")
	_check(await _drive_along(1, 8, 4, true) and duty.completed and _result(0) and hud._duty_objective.text == "Clean job",
		"A clean pass after the pedestrians have crossed earns the clean finish")
	_key(KEY_P)
	_tap(hud._pause_garage)
	_check(game.free_drive and not game.running and hud._overlay_kind == "start" and hud.selected_free_drive_map == DrivingHud.Destination.METRO_CITY,
		"Returning to the Garage keeps Metro City selected for Free Drive")
	await _finish()


func _check_crossing() -> bool:
	var hud := game.hud
	var arrived := await _drive_along(1, -17, 7)
	await _frames(45)
	if not _check(arrived and duty._paused and hud._duty_detail.text.begins_with("Pedestrians crossing")
		and duty._crossing_sign.visible and duty._crossing_sign.text == "PAUSE WORK" and duty._walkers[0].node.position.x < Sweeper.CROSSING_SIDEWALK,
		"Approaching curb two shows a pause notice and pedestrians actually moving across the lane"):
		return false
	var crossing_direction := duty._litter[Sweeper.PATCHES_PER_CURB].get_parent().get_node_or_null("WorkDirection") as Node3D
	_check(crossing_direction != null and not crossing_direction.is_visible_in_tree(), "Sweeping arrows wait for the pedestrians")
	_key(KEY_F)
	var entered := await _drive_along(1, 0, 7)
	await _frames(45)
	_check(entered and duty._paused and duty._pause_entries == 1 and duty.work_done == 8 and _visible_trail(1) == 8
		and _brush_over_litter() and hud._duty_detail.text.begins_with("Pause entry counted"), "A brush-down crossing overlaps litter, preserves the first curb and counts exactly once")
	_tap(hud._work_button)
	var empty_time := duty.quality
	_check(await _wait_until_clear() and is_equal_approx(duty.quality, empty_time) and duty._pause_entries == 1
		and is_equal_approx(duty._walkers[2].node.position.x, -Sweeper.CROSSING_SIDEWALK) and _visible_trail(1) == 8
		and hud._duty_detail.text.begins_with("Crossing clear"), "Raising the brush holds metrics steady until the last pedestrian leaves")
	_check(crossing_direction != null and crossing_direction.is_visible_in_tree(), "Sweeping arrows return when the crossing is clear")
	return _check(await _return_to_curb(), "Driving around the market block returns to the remaining litter on the legal lane")


func _wait_until_clear() -> bool:
	for frame in 720:
		if not duty._paused:
			await process_frame
			return true
		await process_frame
	return false


func _return_to_curb() -> bool:
	var target := Sweeper._street_pose(1, -9, BRUSH_LANE, 0)
	var approach := Sweeper._street_pose(1, -20, BRUSH_LANE, 0)
	var point := Vector2(game.car.position.x, game.car.position.z)
	var curve := Curve2D.new()
	curve.add_point(point)
	for waypoint: Vector2 in [
		Vector2(-305, 290), Vector2(-303, 302), Vector2(-299, 306), Vector2(-291, 309), Vector2(-263, 312),
		Vector2(-247, 313), Vector2(-241, 311), Vector2(-238, 306), Vector2(-238, 292), Vector2(-238, 233),
		Vector2(-239, 224), Vector2(-241, 219), Vector2(-246, 219), Vector2(-257, 220), Vector2(-289, 225),
		Vector2(-302, 227), Vector2(-308, 230), Vector2(-310, 236), Vector2(approach.origin.x, approach.origin.z), Vector2(target.origin.x, target.origin.z),
	]:
		curve.add_point(waypoint)
	var length := curve.get_baked_length()
	var stopping := false
	var touched_obstacle := false
	for frame in 6500:
		var car := game.car
		point = Vector2(car.global_position.x, car.global_position.z)
		var offset := curve.get_closest_offset(point)
		var remaining := length - offset
		var aim := curve.sample_baked(minf(length, offset + 3.4), true)
		if remaining < 3.4:
			aim -= Vector2(target.basis.z.x, target.basis.z.z) * (3.4 - remaining)
		var forward := Vector2(-car.global_basis.z.x, -car.global_basis.z.z)
		var steering := clampf(forward.angle_to(point.direction_to(aim)) * 3.1, -1.0, 1.0)
		stopping = stopping or remaining < 0.40
		_drive_input(4.0 if remaining > 4 else 1.6, steering, stopping)
		await process_frame
		touched_obstacle = touched_obstacle or car.obstacle_contact
		if stopping and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			var error := target.affine_inverse() * car.position
			var alignment := car.global_basis.z.dot(target.basis.z)
			print("Market return position %s lane error %.2f alignment %.4f obstacle %s" % [car.position, error.x, alignment, touched_obstacle])
			return not touched_obstacle and absf(error.x) < 0.30 and alignment > 0.995
	Driver.release()
	print("Market return stalled at %s" % game.car.position)
	return false


func _drive_along(curb: int, until: float, speed: float, follow_cue := false) -> bool:
	var frame := Sweeper._street_pose(curb, 0, 0, 0)
	var inverse := frame.affine_inverse()
	var direction := signf(game.car.global_basis.z.dot(frame.basis.z))
	var lane := (inverse * game.car.global_position).x
	var stopping := false
	for i in 2100:
		var car := game.car
		if follow_cue and not duty._brush_down and duty.detail.ends_with("Lower the brush now") and duty.stage == curb:
			_key(KEY_F)
		if follow_cue and duty._brush_down and duty.stage != curb:
			_key(KEY_F)
		if duty.completed:
			Driver.release()
			return true
		var local := inverse * car.global_position
		var remaining := (until + local.z) * direction
		var aim := frame * Vector3(lane, local.y, local.z - 4.0 * direction)
		var forward := Vector2(-car.global_basis.z.x, -car.global_basis.z.z)
		var steering := clampf(forward.angle_to(Vector2(aim.x - car.global_position.x, aim.z - car.global_position.z)) * 3.1, -1.0, 1.0)
		stopping = stopping or remaining <= 0.50
		_drive_input(speed if remaining > 2.8 else 1.8, steering, stopping)
		await process_frame
		if stopping and car.grounded and car.speed_kph < 0.25:
			Driver.release()
			return true
	Driver.release()
	print("Market pass stalled on curb %d at %s; target %.2f" % [curb + 1, game.car.position, until])
	return false


func _drive_input(target: float, steering: float, stopping: bool) -> void:
	var speed := game.car.speed_kph / 3.6
	Input.action_press("steer_right", maxf(steering, 0.0))
	Input.action_press("steer_left", maxf(-steering, 0.0))
	if stopping or speed > target + 0.3:
		Input.action_release("accelerate")
		Input.action_press("brake", 1.0 if stopping else 0.22)
	else:
		Input.action_release("brake")
		Input.action_press("accelerate", clampf((target - speed) * 0.94, 0.01, 1.0))


func _place(curb: int, along: float, lateral: float, reverse := false) -> void:
	var pose := Sweeper._street_pose(curb, along, lateral, 0.76)
	if reverse:
		pose.basis = pose.basis.rotated(Vector3.UP, PI)
	game.car.reset_to(pose)
	await _frames(25)


func _trail_on_road(curb: int) -> bool:
	var names: Array = Sweeper.CURBS[curb]
	var edge := Roads.edge_between(names[0], names[1])
	for index in Sweeper.PATCHES_PER_CURB:
		var patch := duty._litter[curb * Sweeper.PATCHES_PER_CURB + index]
		var route := Roads.distance_to_roads(Vector2(patch.global_position.x, patch.global_position.z))
		if not patch.visible or route.edge.id != edge.id:
			return false
	return edge.name == "Lantern Street"


func _visible_trail(curb: int) -> int:
	var visible := 0
	for i in Sweeper.PATCHES_PER_CURB:
		visible += int(duty._litter[curb * Sweeper.PATCHES_PER_CURB + i].visible)
	return visible


func _brush_over_litter() -> bool:
	for patch in duty._litter:
		if patch.visible and game.car.work_tip_world().distance_to(patch.global_position) < 0.55:
			return true
	return false


func _result(incidents: int) -> bool:
	var hud := game.hud
	return game.running and not game.finished and hud._duty_progress.text == \
		"16/16 cleaned · Pause entries · %d   /   Empty brush · %.1f s" % [incidents, duty.quality]


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)


func _key(key: Key) -> void:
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
	print("Metro street sweeper duty: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
