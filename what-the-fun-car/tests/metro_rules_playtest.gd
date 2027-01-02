extends "res://tests/metro_accident_response_smoke.gd"

const Mail = preload("res://scripts/metro_mail_duty.gd")
const Station = preload("res://scripts/metro_station_escort.gd")
const SEDAN_APPROACHES := [Vector3(65.5, 0.76, -118), Vector3(170, 0.76, -235)]
var _mail_route := PackedVector3Array()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	for violate in [false, true]:
		await _mail_and_signals(violate)
	await _ledger_example()
	await _four_events(true)
	await _four_events(false)
	for stage in ["ticket", "clearance", "station"]:
		await _interrupt(stage)
	await _taxi_trip()
	await _gallery_delivery()
	game.queue_free()
	await _frames(4)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro rules playtest: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _launch(name: String, restore := false, cash := 0) -> void:
	if game != null:
		game.queue_free()
		await _frames(3)
	var path := _storage.get_current_dir().path_join(name + ".cfg")
	if not restore:
		var settings := ConfigFile.new()
		settings.set_value("driving", "metro_rules", 1)
		settings.set_value("driving", "language", AppLocale.LanguageMode.EN)
		settings.save(path)
		if cash > 0:
			Wallet.new(path).earn(1, "duty", cash)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)
	await _frames(3)
	game._shift_random.seed = 2711
	_select_vehicle("mail_van")
	_tap(game.hud._metro_duty_button)
	await _frames(18)
	_check(game.running and game.metro_rules_active and game.duty is Mail, "The Garage starts an isolated rules-mode mail order")


func _seconds(tick: int) -> float:
	return float(Engine.get_physics_frames() - tick) / Engine.physics_ticks_per_second


func _pedal(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drive_to(z: float) -> void:
	var reverse := z > game.car.position.z
	var key := KEY_S if reverse else KEY_W
	_pedal(key, true)
	for frame in 1500:
		if game._road_response != null or (game.car.position.z >= z if reverse else game.car.position.z <= z):
			break
		await process_frame
	_pedal(key, false)
	_check(game._road_response != null or absf(game.car.position.z - z) < 3.0, "Reach boulevard marker at Z=%.1f" % z)


func _stop() -> void:
	_pedal(KEY_SPACE, true)
	for frame in 160:
		await process_frame
		if game.car.speed_kph < 0.1:
			break
	_pedal(KEY_SPACE, false)
	_check(game.car.speed_kph < 0.1, "Brake the van to a stop")


func _wait_for_green() -> float:
	await _stop()
	_check(game._traffic_rules.waiting and game.hud._rules_signal_text.text.begins_with("Red"), "Stopped near the white line while red")
	var tick := Engine.get_physics_frames()
	for frame in 850:
		if game.hud._rules_signal_text.text.begins_with("Green"):
			break
		await process_frame
	_check(game.hud._rules_signal.is_visible_in_tree() and game.hud._rules_signal_text.text.begins_with("Green"), "Green agrees with the approach countdown")
	return _seconds(tick)


func _set_red(id: String) -> void:
	for junction in MetroCityRoads.signal_intersections():
		if junction.id == id:
			for lane: Dictionary in junction.approaches:
				if lane.dir == Vector2.DOWN:
					(game.track as City).actors.elapsed = 14.0 if lane.axis == junction.signal_group else 3.0
					return
	assert(false)


func _post(index: int, wait_for_delivery := true) -> void:
	var order := game.duty as Mail
	var bay := order._bays[index]
	game.car.reset_to(bay.global_transform.translated_local(Vector3(0.0, 0.75, 16.0)))
	await _frames(12)
	_pedal(KEY_W, true)
	for frame in 140:
		if game.car.position.distance_to(bay.position) < 9.0:
			break
		await process_frame
	_pedal(KEY_W, false)
	_check(game.car.speed_kph > 5 and game.hud._duty_detail.text.begins_with("Throw now"), "Pass the mailbox at speed")
	_key(KEY_F)
	if wait_for_delivery:
		for frame in 75:
			if order.work_done == index + 1:
				break
			await process_frame
		_check(order.work_done == index + 1, "Postcard reaches the mailbox")


func _mail_and_signals(violate: bool) -> void:
	await _launch("violate" if violate else "obey")
	var wallet := game.metro_wallet
	var start := Engine.get_physics_frames()
	var route := PackedVector3Array()
	for i in 3:
		route.append(game.duty.target_position)
		await _post(i)
	if not violate:
		_mail_route = route
	_check(route == _mail_route and wallet.balance == 8 and wallet.history.size() == 1, "Same three stops and $8 gross in both trials")
	var job_seconds := _seconds(start)
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(62.4, 0.76, -190.0)))
	await _frames(14)
	_key(KEY_N)
	_key(KEY_C)
	_set_red("fin_e_n")
	await _drive_to(-206)
	var waiting := await _wait_for_green()
	await _drive_to(-256)
	await _stop()
	_check(wallet.balance == 8 and wallet.pending.is_empty(), "Legal Garden Avenue crossing pays no fine")
	await _drive_to(-194)
	await _stop()
	_key(KEY_C)
	_set_red("fin_e_n")
	if not violate:
		await _drive_to(-206)
		waiting += await _wait_for_green()
	await _drive_to(-285)
	_check(wallet.pending.size() == int(violate) and wallet.balance == 8, "Only the red pass creates a pending letter")
	_set_red("transit_e")
	if not violate:
		await _drive_to(-316)
		waiting += await _wait_for_green()
	await _drive_to(-383)
	var takeover := Engine.get_physics_frames()
	if violate:
		_check(game._road_response != null and wallet.pending.size() == 2, "The officer arrives while the camera letter is still pending")
		for frame in 400:
			if game._road_response == null:
				break
			await process_frame
	else:
		await _stop()
	var held := _seconds(takeover) if violate else 0.0
	var route_seconds := _seconds(start)
	if violate:
		_check(wallet.balance == 6 and wallet.history[-1].kind == "patrol", "Officer charges $2 before camera delivery")
		for frame in 1280:
			if wallet.pending.is_empty():
				break
			await process_frame
	_check(wallet.balance == (4 if violate else 8) and wallet.history.size() == (3 if violate else 1) and wallet.pending.is_empty(), "Final net matches the two enforcement channels")
	print("MAIL %s job=%.2fs route=%.2fs stopped_at_red=%.2fs takeover=%.2fs gross=$8 net=$%d" % ["red" if violate else "legal", job_seconds, route_seconds, waiting, held, wallet.balance])


func _ledger_example() -> void:
	await _launch("book", false, 8)
	var wallet := game.metro_wallet
	var ticket := wallet.open_case("camera", -2, "fin_e_n", {"remaining": 20.0, "vehicle_id": "mail_van"})
	_check(wallet.balance == 8 and wallet.due == 0, "A capture only records the bill")
	wallet.settle(ticket)
	_check(wallet.balance == 6 and wallet.points == 0, "Camera delivery is not a collision")
	for hit in 3:
		_impact(Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK)
		if not await _crews():
			return
		await _skip()
		if hit < 2:
			_check(wallet.balance == 3 - hit * 3 and wallet.points == hit + 1, "Each responsible collision charges $3 and one point")
			_key(KEY_R)
			await _frames(24)
	if not _check(game._road_response is Station, "The third vehicle triggers station processing"):
		return
	await _skip()
	_check(wallet.points == 0 and wallet.balance == 0 and wallet.due == 4 and game.hud._station_summary.text.contains("Waived  $2"), "A $6 invoice leaves $4 due and waives $2")
	_tap(game.hud._station_restart)
	await _frames(18)
	for i in 3:
		await _post(i)
	_check(wallet.balance == 4 and wallet.due == 0 and wallet.history[-1].repaid == 4, "First duty after release pays off the balance and leaves $4")


func _four_events(skip: bool) -> void:
	await _launch("skip" if skip else "natural")
	var wallet := game.metro_wallet
	for i in 3:
		await _post(i, i != 2)
	var order := game.duty as Mail
	order._elapsed = Mail.THROW_SECONDS - 0.001
	wallet.open_case("camera", -2, "fin_e_n", {"remaining": 0.001, "vehicle_id": "mail_van"})
	game.hud.show_camera_capture(wallet.pending[0], false, game.car.model)
	var city := game.track as City
	var lane: Dictionary
	for junction in MetroCityRoads.signal_intersections():
		if junction.id == "transit_e":
			for option: Dictionary in junction.approaches:
				if option.dir == Vector2.DOWN:
					lane = option
	var line: Vector2 = lane.stop_pos + Vector2.RIGHT * 3
	var car := game.car
	var nose := car.position.z - car.road_footprint().position.y
	car.global_transform = Transform3D(Basis.IDENTITY, Vector3(line.x, 0.76, line.y - 2.2 + nose))
	car.linear_velocity = Vector3.FORWARD * 6
	_set_red("transit_e")
	game._traffic_rules.reset_approach()
	game._traffic_rules.sample(line + Vector2.DOWN, Vector2.UP, 10, city.actors)
	game._traffic_rules.sample(line + Vector2.UP * 1.9, Vector2.UP, 10, city.actors)
	_impact(Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK)
	if not await _crews():
		return
	_check(order.work_done == 2 and wallet.pending.size() == 3 and wallet.history.is_empty(), "A crash and red entry suspend imminent handover and camera mail")
	if skip:
		await _skip()
	else:
		for frame in 500:
			if game._road_response == null:
				break
			await process_frame
	await _frames(6)
	var sources := PackedStringArray()
	for row in wallet.history:
		sources.append(row.kind)
	print("SAME STEP skip=", skip, " ", sources, " balance=", wallet.balance, " due=", wallet.due)
	_check(sources == PackedStringArray(["patrol", "crash", "duty", "camera"]) and wallet.balance == 2 and wallet.due == 0, "A resumed delivery earns before the due letter and both traffic charges settle once")


func _interrupt(stage: String) -> void:
	await _launch(stage, false, 8)
	await _post(0)
	var wallet := game.metro_wallet
	if stage == "ticket":
		game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(62.4, 0.76, -309)))
		await _frames(15)
		_set_red("transit_e")
		await _drive_to(-380)
		for frame in 300:
			if game.hud._response_text.text.begins_with("Red light"):
				break
			await process_frame
		_check(game.hud._response_text.text.begins_with("Red light") and wallet.balance == 8, "Interrupt during handover")
	else:
		wallet.points = 2 if stage == "station" else 0
		_impact(Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK)
		if not await _crews():
			return
		if stage == "station":
			await _skip()
			await _skip()
			_check(game.hud._overlay_kind == "metro_station", "Interrupt on the settled station screen")
		else:
			_check(not wallet.pending.is_empty() and game._road_response is Accident, "Interrupt during clearance before payment")
	await _launch(stage, true)
	wallet = game.metro_wallet
	var expected := 6 if stage == "ticket" else (5 if stage == "clearance" else 2)
	_check(wallet.balance == expected and wallet.pending.is_empty() and wallet.due == 0 and wallet.points == int(stage == "clearance")
		and game.duty.work_done == 0 and game._road_response == null, "Reload settles only the interrupted incident and drops unfinished work")
	_key(KEY_R)
	await _frames(10)
	_check(game.metro_wallet.balance == expected, "A second restart never repeats the settlement")


func _traffic_contact(position: Vector3, player_at_fault: bool) -> bool:
	var actors := (game.track as City).actors
	game.car.reset_to(Transform3D(Basis.IDENTITY, position))
	actors.refresh_traffic(game.car.global_position)
	var body: PhysicsBody3D
	for frame in 600:
		for driver in actors.traffic_cars:
			if driver.kind == 0 and driver.speed > 0 and driver.pos.distance_to(game.car.global_position) <= 160.0:
				body = driver.body
				break
		if body != null:
			break
		await process_frame
	if not _check(body != null and body.is_visible_in_tree() and not body.damage.collider.disabled,
			"A moving sedan enters the near circle at %s" % position):
		return false
	var forward := -body.global_basis.z
	var pose := body.global_transform.translated(forward * (-8 if player_at_fault else 8))
	pose.origin.y = 0.76
	game.car.reset_to(pose)
	var player := forward * 12 if player_at_fault else Vector3.ZERO
	game.car.road_contact.emit(body, player, forward * 6, -forward if player_at_fault else forward, body.position)
	return _check(body in game._road_crash.involved, "The incident takes ownership of the contacted sedan")


func _taxi_trip() -> void:
	await _start("taxi", "metro_taxi")
	var city := game.track as City
	var service := city.taxi_service
	var fare := service.hailers[0]
	var pickup: Vector2 = fare.pickup.pos
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(pickup.x, 0.76, pickup.y)))
	await _frames(45)
	if not _check(service.active_fare == fare, "Taxi starts with the original passenger"):
		return
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(-56.5, 0.76, -33)))
	city.actors.elapsed = 12
	await _frames(18)
	var deadline := service.trip_remaining
	await _frames(60)
	_check(deadline == service.trip_remaining and game.hud._rules_signal_text.text.begins_with("Red"), "Waiting at red holds the fare deadline")
	for i in 2:
		if not await _traffic_contact(SEDAN_APPROACHES[i], i == 1):
			return
		deadline = service.trip_remaining
		if not await _crews():
			return
		_check(service.trip_remaining == deadline, "Responders do not consume passenger time")
		await _skip()
		_check(service.active_fare == fare and game.metro_wallet.balance == 30 - i * 3, "Only the driver-caused crash costs money")
	var destination: Vector2 = fare.destination.pos
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(destination.x, 0.76, destination.y)))
	await _frames(65)
	_check(service.delivered_total == 1 and service.fare_total > 0 and game.metro_wallet.balance == 27 + service.fare_total
		and game.metro_wallet.history.size() == 4, "One dropoff records exactly one fare after both incidents")


func _gallery_delivery() -> void:
	await _start("gallery", "box_truck")
	var dock: Node3D
	for seed_value in range(1, 30):
		var order := game.duty as BoxTruck
		var index := order._sites.find_custom(func(site: Dictionary) -> bool: return site.name == "Gallery Receiving")
		if index > 0:
			dock = order._bays[index]
			await _park(order._bays[0], 5.0)
			_key(KEY_F)
			await _frames(140)
			break
		game._shift_random.seed = seed_value
		_key(KEY_R)
		await _frames(12)
	if not _check(dock != null and game.duty.stage == 1 and game.metro_wallet.points == 0, "Loaded Gallery delivery begins at zero points"):
		return
	var location := dock.position
	for accident in 3:
		if accident == 0:
			_impact(Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK)
		elif not await _traffic_contact(SEDAN_APPROACHES[accident - 1], true):
			return
		if not await _crews():
			return
		await _skip()
		if accident < 2:
			_check(game.metro_wallet.points == accident + 1 and game.duty.stage == 1, "The load and points survive release")
	if not _check(game._road_response is Station, "Third struck vehicle triggers the escort"):
		return
	await _skip()
	var station := (game.track as City).police_station
	_check(game.hud._overlay_kind == "metro_station" and station.visible and not is_instance_valid(dock)
		and station.position.distance_to(location) < 0.1 and game.metro_wallet.balance == 18
		and game.metro_wallet.points == 0, "Police replace the Gallery dock after three charges plus the station fee, with no unearned delivery")
