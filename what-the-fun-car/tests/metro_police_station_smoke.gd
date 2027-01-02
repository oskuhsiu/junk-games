extends "res://tests/metro_accident_response_smoke.gd"

const Driver = preload("res://tools/road_input.gd")
const Station = preload("res://scripts/metro_station_escort.gd")


func _run() -> void:
	root.size = Vector2i(1280, 800)
	await _start("points", "family_sedan")
	await _safe_driving()
	await _start("freight", "box_truck")
	await _gallery()
	await _start("witness", "patrol_car")
	await _witness()
	await _start("passengers", "city_bus")
	await _passengers()
	await _start("mail", "mail_van")
	await _handoff()
	await _start("threshold", "family_sedan")
	await _contact_distance()
	await _start("pushed", "family_sedan")
	await _pushed_distance()
	await _start("rescue", "mobile_crane")
	await _cranes()
	_verify_titles()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro station: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _hit(count: int, first := 0) -> void:
	var city := game.track as City
	for i in count:
		var target := city.actors.parked_bodies[first + i]
		target.position = game.car.position + Vector3((i - 1) * 4, 0, -7)
		target.position.y = 0.04
		game.car.road_contact.emit(target, Vector3.FORWARD * 6, Vector3.ZERO, Vector3.BACK, target.position)


func _safe_driving() -> void:
	var wallet := game.metro_wallet
	for i in 2:
		_hit(1, i)
		if not await _crews():
			return
		await _skip()
		_check(wallet.points == i + 1, "A single responsible vehicle adds one point")
	_check(game.hud._metro_points_warning.is_visible_in_tree() and game.hud._metro_points_warning.text.contains("500 m"), "The second point warns before a third crash")
	await _frames(40)
	_check(wallet.safe_metres < 0.05, "Standing still earns no safe metres")
	var city := game.track as City
	for traffic in city.actors.traffic_cars:
		game.car.add_collision_exception_with(traffic.body)
	game.car.reset_to(Transform3D(Basis(Vector3.UP, PI), Vector3(-650.0, 0.76, -220)))
	await _frames(20)
	_check(wallet.safe_metres < 0.05, "Relocation earns no safe metres")
	var throttle := Driver.cruise_action(game.car)
	Input.action_press(throttle)
	for frame in 2200:
		if wallet.points < 2:
			break
		await process_frame
	Input.action_release(throttle)
	Input.action_press("brake")
	await _frames(90)
	Input.action_release("brake")
	print("Safe drive ended at ", game.car.position, ", points ", wallet.points, ", remainder ", wallet.safe_metres)
	if not _check(game.car.global_position.z >= 279 and wallet.points == 1 and wallet.safe_metres > 0 and not game.hud._metro_points_warning.visible, "Actual 500 m drive removes a point and retains overshoot"):
		return
	var metres := wallet.safe_metres
	_key(KEY_P)
	_check(absf(Wallet.new(game.record_path).safe_metres - metres) < 0.001, "Pause saves partial safety progress")
	_key(KEY_R)
	await _frames(24)
	_check(wallet.points == 1 and absf(wallet.safe_metres - metres) < 0.05, "Restart preserves points and remaining distance")
	_damage(0.72)
	_key(KEY_K)
	await _frames(230)
	_check(game._metro_crane != null and absf(wallet.safe_metres - metres) < 0.05, "A lift earns no safe distance")
	_key(KEY_P)
	game.hud.open_preferences(game._driving_preferences)
	game.hud._adjust_preference(&"metro_rules", -1)
	game.hud._apply_preferences()
	_key(KEY_R)
	Input.action_press("accelerate")
	await _frames(100)
	Input.action_release("accelerate")
	_check(not game.metro_rules_active and game.distance_driven > 4 and absf(wallet.safe_metres - metres) < 0.05, "Rules off keeps the wallet unchanged")


func _escort(points: int, hits: int, total := 6) -> bool:
	var wallet := game.metro_wallet
	var before := wallet.balance
	wallet.points = points
	wallet.safe_metres = 0.0
	_hit(hits)
	if not await _crews():
		return false
	var crane := (game._road_response as Accident).crane.model
	await _skip()
	if not _check(game._road_response is Station and game._metro_crane == null and not game.hud._station_restart.is_visible_in_tree(), "Three points start an escort before towing or results"):
		return false
	var scene := game._road_response as Station
	_check(not game.hud._metro_delta.is_visible_in_tree() and game.hud._metro_balance.text.contains("$%d" % wallet.balance),
		"The escort displays the new balance without a partial station-only debit")
	_check(scene.get_node("AccidentCrane") == crane and scene.get_node("EscortedDriver").visible and scene.get_node("TicketOfficer").visible, "The officer escorts the driver with the same crane on site")
	var entry := wallet.history[-1]
	_check(entry.kind == "station" and entry.prior_points == points and entry.responsible == hits and entry.id == wallet.history[-2].id
		and wallet.history[-2].kind == "crash" and wallet.balance == before - total and wallet.points == 0, "Same case bills once and clears points")
	_check(game.duty == null and game.track.nav_target_name.is_empty() and game._shift_wait == 0.0, "Old duty, route and pending dispatch have ended")
	return true


func _show_result(skip: bool) -> void:
	var scene := game._road_response as Station
	if skip:
		await _skip()
	else:
		_key(KEY_P)
		var officer: Node3D = scene.get_node("TicketOfficer")
		var start := officer.global_position
		await _frames(22)
		_check(start == officer.global_position and not game.running, "Pausing the escort freezes its actors")
		_key(KEY_P)
		var resumed := Engine.get_physics_frames()
		while Engine.get_physics_frames() - resumed < 170:
			await process_frame
		_check(game.car.position.y > 0.7 and not scene.get_node("EscortedDriver").visible, "The driver boards and the crane lifts the car")
		while Engine.get_physics_frames() - resumed < 360:
			await process_frame
	var hud := game.hud
	_check(hud._overlay_kind == "metro_station" and not game.running and (game.track as City).police_station.is_visible_in_tree()
		and not game.car.visible and not game.audio._siren.playing, "The station is visible behind the final bill with no player or siren")
	_check(hud._station_summary.text.contains("Crash $3") and hud._station_summary.text.contains("Station $3") and hud._station_restart.is_visible_in_tree(), "The bill splits collision and station fees")
	_tap(hud._station_statement)
	_check(hud._overlay_kind == "metro_wallet", "The statement opens from the station")
	_key(KEY_ESCAPE)
	_check(hud._overlay_kind == "metro_station", "Statement back restores the original station bill")


func _gallery() -> void:
	for seed_value in range(1, 30):
		var order := game.duty as BoxTruck
		if order._sites.slice(1).any(func(site: Dictionary) -> bool: return site.name == "Gallery Receiving"):
			break
		game._shift_random.seed = seed_value
		_key(KEY_R)
		await _frames(12)
	var freight := game.duty as BoxTruck
	await _park(freight._bays[0], 5.0)
	_key(KEY_F)
	await _frames(135)
	var idx := freight._sites.find_custom(func(site: Dictionary) -> bool: return site.name == "Gallery Receiving")
	if not _check(idx > 0 and freight.stage == 1, "Exhibition crates are loaded for Gallery Receiving"):
		return
	var dock := freight._bays[idx]
	var old := dock.global_position
	_damage(1.0)
	if not await _escort(2, 1):
		return
	var scene := game._road_response
	_check(not is_instance_valid(dock) and (game.track as City).police_station.global_position.distance_to(old) < 0.1, "The gallery dock is removed before the station uses its location")
	await _show_result(false)
	_check(game.hud._station_interrupted.text.contains("Exhibition Deliveries") and game.hud._station_summary.text.contains("Total $6"), "The bill identifies abandoned freight without paying it")
	_tap(game.hud._station_restart)
	await _frames(20)
	_check(not is_instance_valid(scene) and game.running and game.car.damage == 0 and not game.car.freeze
		and game.duty is BoxTruck and game.duty.stage == 0 and game.metro_wallet.balance == 24, "Start over releases the site and restores the same healthy truck on a new order")


func _witness() -> void:
	var duty := game.duty as Patrol
	await _park(duty._call_bay)
	_key(KEY_F)
	await _frames(260)
	_check(duty.stage == Patrol.Phase.TRANSPORT, "Witness is aboard before station diversion")
	game._patrol_ticket = game.metro_wallet.open_case("patrol", -2, "transit_e")
	if not await _escort(1, 2, 8):
		return
	await _show_result(true)
	_check(game.hud._station_summary.text.contains("Red light $2") and game.hud._station_summary.text.contains("Total $8")
		and game.hud._station_interrupted.text.contains("Metro Witness Escort"), "Simultaneous on-site fine appears without a witness handoff")
	var old := game._road_response
	_tap(game.hud._station_garage)
	await _frames(4)
	_check(not is_instance_valid(old) and game.hud._overlay_kind == "start" and not game._started and game.metro_wallet.balance == 22, "Garage ends the escort without additional charges")


func _passengers() -> void:
	var city := game.track as City
	var anchor := city.bus_service.next_stop_anchor()
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3(anchor.dir.x, 0, anchor.dir.y)), Vector3(anchor.pos.x, 0.76, anchor.pos.y)))
	await _frames(85)
	_check(city.bus_service.onboard.size() == 3, "Riders are aboard the bus")
	if not await _escort(0, 3):
		return
	_check(city.bus_service.onboard.is_empty() and game.metro_wallet.balance == 24, "Abandoned passengers earn nothing")
	var after := Wallet.new(game.record_path)
	_check(after.balance == 24 and after.points == 0 and after.pending.is_empty(), "A fresh process snapshot cannot repeat station settlement")
	_key(KEY_P)
	game.hud.open_preferences(game._driving_preferences)
	game.hud._adjust_preference(&"metro_rules", -1)
	game.hud._apply_preferences()
	_key(KEY_R)
	await _frames(20)
	_check(not game.metro_rules_active and game.running and game._road_response == null and game.metro_wallet.balance == 24, "Restart during escort applies new preferences and never charges twice")


func _handoff() -> void:
	var city := game.track as City
	for batch in 2:
		for i in 3:
			var pos := city.nav_target_pos
			game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.76, pos.y)))
			await _frames(15)
			_key(KEY_F)
			await _frames(45)
		if batch == 0:
			_check(game._shift_wait > 0 and game.metro_wallet.balance == 38, "First completed order has already paid")
			game.metro_wallet.open_case("camera", -2, "fin_e_n", {"remaining": 20.0, "vehicle_id": "mail_van"})
			if not await _escort(2, 1):
				return
			await _show_result(true)
			_check(game.hud._station_interrupted.text == "Shift ended" and game.metro_wallet.pending.size() == 1, "Waiting for the next order does not mark paid work as incomplete")
			_key(KEY_R)
			await _frames(18)
			_check(game.metro_wallet.balance == 30 and game.metro_wallet.pending.is_empty(), "The remaining camera ticket settles on departure")
	_check(game.metro_wallet.balance == 38 and game._shift_jobs_completed == 1, "A fresh order pays once after leaving the station")


func _contact_distance() -> void:
	var wallet := game.metro_wallet
	wallet.points = 2
	wallet.safe_metres = 499.95
	game._last_position = game.car.position + Vector3.BACK * 0.08
	_hit(1)
	await _frames(15)
	_check(wallet.points == 2 and wallet.safe_metres == 0.0, "Credit the final centimetres before counting a new impact on the same step")


func _pushed_distance() -> void:
	var wallet := game.metro_wallet
	var actors := (game.track as City).actors
	for frame in 600:
		if not actors.traffic_cars.is_empty():
			break
		await process_frame
	if not _check(not actors.traffic_cars.is_empty(), "A nearby driver is available for the nudge"):
		return
	var other: PhysicsBody3D = actors.traffic_cars[0].body
	for direction: Vector3 in [Vector3.RIGHT, Vector3.FORWARD]:
		wallet.points = 2
		wallet.safe_metres = 499.99
		var from := game.car.global_position
		game.car.road_contact.emit(other, Vector3.ZERO, direction * 2.5, direction, from)
		game.car.linear_velocity = direction * 1.1
		await _frames(24)
		print("Push ", direction, " distance ", from.distance_to(game.car.global_position), " points ", wallet.points, " safe ",wallet.safe_metres)
		_check(from.distance_to(game.car.global_position) > 0.01 and wallet.points == 2 and wallet.safe_metres == 499.99,
			"An external low-speed nudge earns no distance without an impact cue")
		Input.action_press("brake")
		await _frames(16)
		Input.action_release("brake")
	Input.action_press("accelerate")
	await _frames(25)
	Input.action_release("accelerate")
	_check(wallet.points == 1, "Fresh driver movement can clear the point")


func _cranes() -> void:
	for free in [true,false]:
		if not free:
			var prefs := DrivingPreferences.new()
			prefs.values.assign(game._driving_preferences.values)
			prefs.values[&"language"] = AppLocale.LanguageMode.ZH_TW
			game.hud.preferences_applied.emit(prefs)
			_tap(game.hud._crane_tow_button)
			await _frames(24)
		var rescue := game.duty as CraneRescue
		await _park(rescue._pickup)
		_key(KEY_F)
		await _frames(175)
		var coupe := rescue._coupe
		_check(rescue.stage == 1 and coupe.get_parent() == game.car, "The mobile crane is carrying a disabled coupe")
		if not await _escort(2, 1):
			return
		_check(not is_instance_valid(coupe), "Interrupted rescue releases the suspended coupe")
		await _skip()
		_check(game.hud._overlay_kind == "metro_station" and game.hud._station_interrupted.text.contains("Crane Rescue" if free else "拖吊救援"), "Both crane rescue entries identify the interrupted job in the active language")
		_tap(game.hud._station_garage)
		await _frames(4)


func _verify_titles() -> void:
	var jobs := RacingGame.METRO_JOBS.values() + RacingGame.METRO_CHALLENGES.values() + [CraneRescue]
	var checked: Array[String] = []
	for job: GDScript in jobs:
		var title: String = job.TITLE
		if title not in checked:
			checked.append(title)
			_check(not title.is_empty() and AppLocale.t(title) != title, title + " provides a localized interruption label")
