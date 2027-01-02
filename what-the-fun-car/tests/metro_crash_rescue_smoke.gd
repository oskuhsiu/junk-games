extends "res://tests/dispatch_shift_smoke.gd"

const Ambulance = preload("res://scripts/metro_ambulance_duty.gd")


func _run() -> void:
	var storage := DirAccess.create_temp("metro-crash-rescue")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(3)
	var prefs := DrivingPreferences.new()
	prefs.values[&"language"] = AppLocale.LanguageMode.EN
	prefs.values[&"metro_rules"] = 1
	game.hud.preferences_applied.emit(prefs)
	for seed_value: int in [3, (6 << 32) | 3]:
		var district := "" if seed_value == 3 else "Foundry Row"
		var wreck := Vector3.INF
		for id: String in ["patrol_car", "mobile_crane", "ambulance"]:
			_select_vehicle(id)
			_check(game.hud._metro_duty_button.is_visible_in_tree() and game.hud._crash_rescue_button.is_visible_in_tree(),
				id + " offers its regular job and crash rescue together")
			game._shift_random.seed = seed_value
			_tap(game.hud._crash_rescue_button)
			await _frames(18)
			if not _check(game.running and game.duty.district == district and game.track.nav_target_name == "Crash scene",
				id + " receives a crash location in " + (district if district else "the inner city")):
				continue
			if not district.is_empty():
				var scene := game.duty.get_node("CrashSite") as RacingGame.MetroCrashSite
				if wreck == Vector3.INF:
					wreck = scene.coupe.global_position
				var spawn := game.car.global_position
				_check(scene.coupe.global_position.distance_to(wreck) < 0.1 and City.Roads.district_at(Vector2(wreck.x, wreck.z)) == district
					and City.Roads.district_at(Vector2(spawn.x, spawn.z)) == district, id + " starts in the district of the same wreck")
			await _rescue(id)
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro crash rescue: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _rescue(id: String) -> void:
	var order := game.duty
	var district := order.district
	var balance := game.metro_wallet.balance
	var scene := order.get_node("CrashSite")
	var pickup: Node3D
	var destination: Node3D
	var endpoint: String
	if order is Patrol:
		pickup = order._call_bay
		destination = order._station_bay
		endpoint = district + " Police" if district else "Metro Police Station"
	elif order is CraneRescue:
		pickup = order._pickup
		destination = order._bay
		endpoint = district + " Repair" if district else order._station.name
	elif order is Ambulance:
		pickup = order._pickup_bay
		destination = order._hospital_bay
		endpoint = district + " ER" if district else "Metro Hospital"
	else:
		_check(false, id + " starts the matching rescue duty")
		return
	var origin := pickup.global_position
	if not await _drive_into_bay(id + " pickup", pickup, 4.15, -9.0 if order is CraneRescue else 10.5):
		return
	_tap(game.hud._work_button)
	if not _check(order.locked, id + " starts the on-site action after repositioning"):
		return
	for frame in 420:
		if not order.locked:
			break
		await process_frame
	var handoff := destination.global_position
	if not _check(game.track.nav_target_name == endpoint and game.track.nav_target_pos.is_equal_approx(Vector2(handoff.x, handoff.z))
		and not order.completed, id + " directs the driver to " + endpoint):
		return
	_key(KEY_F)
	_check(not order.locked and not order.completed, id + " cannot hand over at the crash site")
	if order is CraneRescue:
		_check(not scene.find_children("*", "StaticBody3D", true, false).is_empty(), "The other crashed vehicle still blocks the road after lifting")
		game.car.reset_to(destination.global_transform.translated_local(Vector3(6.0, 0.76, 0)))
		await _frames(25)
		_key(KEY_F)
		if not _check(not order.locked and order._coupe.get_parent() == game.car,
			"The loaded crane fits inside the shed but cannot unload outside the marked bay"):
			return
	var approach := 5.9 if order is CraneRescue else (9.0 if order is Patrol else 7.1)
	if order is Ambulance and not district.is_empty():
		approach = -7.5
	if not await _drive_into_bay(id + " handover", destination, -4.15, approach):
		return
	_key(KEY_F)
	for frame in 450:
		if order.completed:
			break
		await process_frame
	if not _check(order.completed and game.metro_wallet.balance == balance + 8 and game.metro_wallet.points == 0,
		id + " hands over four metres off centre and earns one payment without a crash penalty"):
		return
	await _next_order(order)
	_check(game.duty != order and game.duty.district != district and game.track.nav_target_name == "Crash scene"
		and game.duty.target_position != origin and not is_instance_valid(scene) and game.metro_wallet.balance == balance + 8,
		id + " continues the shift at another crash scene")


func _drive_into_bay(label: String, bay: Node3D, lateral: float, start: float) -> bool:
	game.car.reset_to(bay.global_transform.translated_local(Vector3(lateral, 0.76, start)))
	await _frames(25)
	_key(KEY_F)
	if not _check(not game.duty.locked and not game.duty.completed, label + " rejects work outside the marked area"):
		return false
	var pedal := "reverse" if start < 0.0 else "accelerate"
	Input.action_press(pedal)
	for frame in 220:
		var distance := bay.to_local(game.car.global_position).z * signf(start)
		if distance <= 1.7 + game.car.linear_velocity.length_squared() / 40.0:
			break
		await process_frame
	Input.action_release(pedal)
	Input.action_press("brake")
	await _frames(55)
	Input.action_release("brake")
	var offset := bay.to_local(game.car.global_position)
	print(label, " offset ", offset, " at ", bay.global_position, "  ", game.duty.detail)
	return _check(absf(offset.z - start) > 1.0 and absf(offset.x) >= 4.0, label + " drives in over four metres off centre")
