extends "res://tests/dispatch_shift_smoke.gd"

const Roads = preload("res://scripts/metro_city_roads.gd")
const Wallet = preload("res://scripts/metro_wallet.gd")
var _stop_tick := 0


func _run() -> void:
	var storage := DirAccess.create_temp("metro-patrol-response")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(prefs)
	game.metro_wallet.earn(1, "duty", 30)
	game._shift_random.seed = 41
	await _start_metro_drive("family_sedan")
	await _corridor(false)
	_check(game.metro_wallet.balance == 30 and game.metro_wallet.pending.is_empty(), "Green at both junctions permits passage")
	await _full_stop()
	await _interrupted()
	for id: String in ["city_bus", "jet_airliner", "mail_van", "patrol_car", "baggage_tug"]:
		await _resume_task(id)
	Input.action_release("accelerate")
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro police response: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _phase(id: String, red: bool) -> void:
	var city := game.track as City
	for junction in Roads.signal_intersections():
		if junction.id != id:
			continue
		for lane: Dictionary in junction.approaches:
			if lane.dir.dot(Vector2.DOWN) > 0.99:
				city.actors.elapsed = (34.0 if red else 23.0) - (0.0 if lane.axis == junction.signal_group else 11.0)
				return
	assert(false)


func _corridor(red: bool) -> bool:
	var city := game.track as City
	for traffic in city.actors.traffic_cars:
		if not traffic.body in game.car.get_collision_exceptions():
			game.car.add_collision_exception_with(traffic.body)
	var start := -202.0 if RacingGame.VEHICLE_IDS[game.vehicle_index] == "family_sedan" else -309.0
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(62.4, 0.76, start)))
	_phase("fin_e_n", false)
	await _frames(22)
	var north := false
	Input.action_press("accelerate")
	for frame in 1400:
		if not north and game.car.global_position.z < -285:
			north = true
			_phase("transit_e", red)
		if game._road_response != null or game.car.global_position.z < -372.0:
			break
		await process_frame
	Input.action_release("accelerate")
	_stop_tick = Engine.get_physics_frames()
	return _check(north and (game._road_response != null) == red and (red or game.car.global_position.z < -372),
		"Actual drive follows lights at Garden and Transit, red=%s, pos=%s" % [red, game.car.global_position])


func _full_stop() -> void:
	var car := game.car
	var hud := game.hud
	var layer := car.collision_layer
	var mask := car.collision_mask
	_key(KEY_L)
	_key(KEY_N)
	var city := game.track as City
	var target := city.nav_target_name
	if not await _corridor(true):
		return
	var stop := game._road_response
	var officer := stop.get_node("TicketOfficer") as Node3D
	_check(stop.get_node("PatrolResponder").is_visible_in_tree() and not officer.visible and hud._response_banner.is_visible_in_tree()
		and game.audio._siren.playing, "The patrol arrives visibly and sounds a separate siren")
	_check(car.freeze and not hud._work_button.visible and not hud._brake.visible and not hud._metro_gps_button.visible
		and game.metro_wallet.balance == 30, "Takeover disables driving, tasks and GPS before the stop")
	_key(KEY_C)
	_key(KEY_N)
	_key(KEY_F)
	var motion := game._motion_scale
	_key(KEY_T)
	_key(KEY_M)
	_check(hud._message.text != "WHEEL CENTRED" and game._motion_scale == motion, "Takeover suppresses calibration and motion preference shortcuts")
	_check(game.camera_mode == 1 and not city.route_assist_enabled and game._road_response == stop, "View, GPS and early skip cannot replace the stop")
	var distance := game.distance_driven
	await _frames(35)
	var paused_pose := car.global_transform
	_key(KEY_P)
	var paused_frames := Engine.get_physics_frames()
	await _frames(42)
	_check(not game.running and car.global_transform == paused_pose and not game.audio._siren.playing, "Pause preserves the staging and silences the patrol")
	_key(KEY_P)
	var paused := Engine.get_physics_frames() - paused_frames
	Input.action_press("accelerate")
	for frame in 450:
		if not is_instance_valid(stop) or stop.can_skip:
			break
		await process_frame
	_check(officer.is_visible_in_tree() and hud._work_button.text.begins_with("SKIP") and not game.audio._siren.playing, "Officer steps out and skip becomes available")
	for frame in 250:
		if not is_instance_valid(stop) or hud._response_text.text.begins_with("Red light"):
			break
		await process_frame
	_check(stop.find_child("TrafficTicket", true, false).is_visible_in_tree() and hud._response_text.text.contains("$2"), "Handover displays the fine and physical ticket")
	for frame in 160:
		if game._road_response == null:
			break
		await process_frame
	var duration := float(Engine.get_physics_frames() - _stop_tick - paused) / Engine.physics_ticks_per_second
	print("Patrol handoff in ", duration, " seconds of unpaused play")
	_check(duration >= 4.0 and duration <= 6.0 and game.metro_wallet.balance == 28 and game.metro_wallet.pending.is_empty(), "One fine after a 4–6 s stop")
	_check(car.collision_layer == layer and car.collision_mask == mask and not car.freeze and not hud._response_banner.visible
		and city.nav_target_name == target and not city.route_assist_enabled, "Release restores original layers and previous GPS destination and preference")
	await _frames(25)
	_check(car.speed_kph < 1 and absf(game.distance_driven - distance) < 0.5, "Holding GO never launches the car or earns forced mileage")
	Input.action_release("accelerate")
	await _frames(5)
	Input.action_press("accelerate")
	await _frames(25)
	Input.action_release("accelerate")
	_check(car.speed_kph > 3, "Fresh throttle after release works")
	Input.action_press("brake")
	await _frames(1230)
	Input.action_release("brake")
	_check(game.metro_wallet.balance == 28 and game.metro_wallet.history.size() == 2, "No duplicate letter after 20 seconds")
	_key(KEY_R)
	await _frames(12)
	_check(game.metro_wallet.balance == 28, "No second debit on restart")


func _interrupted() -> void:
	for during in [true, false]:
		var before := game.metro_wallet.balance
		if not await _corridor(true):
			return
		Input.action_press("accelerate")
		if not during:
			await _frames(350)
		_key(KEY_R)
		await _frames(48)
		_check(game._road_response == null and game.metro_wallet.balance == before - 2 and game.metro_wallet.pending.is_empty()
			and not game.car.freeze and game.car.collision_mask != 0, "Restart settles once and restores collision")
		_check(game.car.speed_kph < 0.5 and game.distance_driven < 0.1, "Restart keeps held throttle suppressed during and after handoff")
		Input.action_release("accelerate")
		await _frames(4)


func _resume_task(id: String) -> void:
	await _start_metro_drive(id)
	if id == "patrol_car":
		_key(KEY_H)
	var city := game.track as City
	var prefs := DrivingPreferences.new()
	prefs.values.assign(game._driving_preferences.values)
	prefs.values[&"effects_enabled"] = 0
	prefs.values[&"audio_volume"] = 0
	prefs.values[&"camera_motion"] = 0
	prefs.values[&"language"] = AppLocale.LanguageMode.ZH_TW
	game.hud.preferences_applied.emit(prefs)
	var balance := game.metro_wallet.balance
	if id == "city_bus":
		var first := city.bus_service.next_stop_anchor()
		game.car.reset_to(Transform3D(Basis.looking_at(Vector3(first.dir.x, 0, first.dir.y)), Vector3(first.pos.x, 0.76, first.pos.y)))
		await _frames(90)
		_check(city.bus_service.onboard.size() == 3, "Three riders board before the stop")
	elif id == "baggage_tug":
		var tug := game.duty as RacingGame.MetroBaggageDuty
		await _park(tug._bays[0])
		_key(KEY_F)
		await _frames(65)
		_check(tug.work_done == 1, "One baggage cart coupled")
	elif id == "mail_van":
		game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(city.nav_target_pos.x, 0.76, city.nav_target_pos.y)))
		await _frames(22)
		_key(KEY_F)
		await _frames(48)
		_check(game.duty.work_done == 1, "One postcard delivered")
	var target := city.nav_target_name
	var work := game.duty.work_done if game.duty else 0
	if not await _corridor(true):
		return
	var order := game._road_response
	var elapsed := game.lap_time
	for frame in 250:
		if order.can_skip:
			break
		await process_frame
	_check(game.hud._response_banner.visible and order.get_node("TicketOfficer").visible and order.get_node("PatrolResponder") != game.car.model,
		id + " distinguishes responder in muted, reduced motion mode")
	if id == "baggage_tug":
		var tug := game.duty as RacingGame.MetroBaggageDuty
		_check(tug._items[0].global_position.distance_to(game.car.work_tip_world()) < 3, "The cart follows the tug while pulled over")
	_check(game.lap_time == elapsed and game.hud._work_button.text.begins_with("略過"), id + " keeps mission clock and localized skip")
	_tap(game.hud._work_button)
	await _frames(10)
	_check(game._road_response == null and not game.car.freeze and game.metro_wallet.balance == balance - 2
		and city.nav_target_name == target and (not game.duty or game.duty.work_done == work), id + " resumes same task after skip")
	if id == "city_bus":
		_check(city.bus_service.onboard.size() == 3, "The riders and their destinations are retained")
