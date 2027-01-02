extends "res://tests/dispatch_shift_smoke.gd"

const Accident = preload("res://scripts/metro_accident_response.gd")
const Wallet = preload("res://scripts/metro_wallet.gd")
const Recovery = preload("res://scripts/metro_crane_recovery.gd")
var _storage := DirAccess.create_temp("metro-accident-response")


func _run() -> void:
	root.size = Vector2i(1280, 800)
	await _start("physical", "family_sedan")
	await _physical_crash()
	await _start("traffic-tow", "family_sedan")
	await _traffic_tow()
	await _start("transit", "city_bus")
	await _bus()
	await _start("combined", "family_sedan")
	await _crossing("transit_e", true, false)
	await _crossing("fin_e_n", true, true)
	await _crossing("transit_e", true, true)
	await _crossing("fin_e_n", true, false)
	await _crossing("fin_e_n", false, false)
	await _crossing("fin_e_n", false, false, 0.05)
	await _crossing("transit_e", false, false, 0.05)
	await _start("repair", "family_sedan")
	await _tow(0.69, false)
	await _tow(0.70, false)
	await _tow(0.70, true)
	await _tow(1.0, true)
	await _start("mail", "mail_van")
	await _mail()
	await _start("aircraft", "airfield_plane")
	await _disabled_plane()
	game.queue_free()
	await _frames(3)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro accident response: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _start(case_name: String, id: String) -> void:
	if game != null:
		game.queue_free()
		await _frames(2)
	var path := _storage.get_current_dir().path_join(case_name + ".cfg")
	var config := ConfigFile.new()
	config.set_value("driving", "language", AppLocale.LanguageMode.EN)
	config.set_value("driving", "metro_rules", 1)
	config.set_value("driving", "effects_enabled", 0)
	config.save(path)
	Wallet.new(path).earn(1, "duty", 30)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)
	await _frames(3)
	game._shift_random.seed = 24
	await _start_metro_drive(id)
	await _frames(20)


func _impact(velocity: Vector3, other: Vector3, normal: Vector3) -> void:
	var body := (game.track as City).actors.parked_bodies[0]
	body.position = game.car.global_position - normal * 7.0
	body.position.y = 0.04
	game.car.road_contact.emit(body, velocity, other, normal, game.car.global_position - normal)


func _crews() -> bool:
	for frame in 200:
		if game._road_response is Accident:
			break
		await process_frame
	var response := game._road_response as Accident
	return _check(response != null and response.get_node("PatrolResponder").is_visible_in_tree()
		and response.get_node("AccidentCrane").is_visible_in_tree() and game.car.freeze
		and not game.hud._brake.is_visible_in_tree(), "Police and crane arrive together and hold the player")


func _skip() -> void:
	for frame in 180:
		if game._road_response == null or game._road_response.can_skip:
			break
		await process_frame
	_check(game.hud._work_button.text.begins_with(AppLocale.t("SKIP")), "Skip appears after both responders arrive")
	_tap(game.hud._work_button)
	await _frames(3)


func _physical_crash() -> void:
	var car := game.car
	var body := (game.track as City).actors.parked_bodies[0]
	var original := body.position
	var half := (car._road_hull.shape as BoxShape3D).size.z * 0.5 - car._road_hull.position.z
	var pose := body.global_transform.translated_local(Vector3(0.0, 0.76, half + body.damage.hull.z * 0.5 + 0.3))
	car.reset_to(pose)
	await _frames(18)
	car.linear_velocity = -car.global_basis.z * 4
	for frame in 60:
		if game._road_crash.active:
			break
		await process_frame
	var start := Engine.get_physics_frames()
	if not await _crews():
		return
	var scene := game._road_response as Accident
	_check(scene.tow_target == body and car.damage < 0.7, "The contacted parked vehicle is selected at light player damage")
	await _frames(40)
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	var saved := scene.crane.model.global_transform
	var paused_at := Engine.get_physics_frames()
	await _frames(48)
	var paused_ticks := Engine.get_physics_frames() - paused_at
	_check(not game.running and scene.crane.model.global_transform == saved and game.metro_wallet.balance == 30, "Focus loss freezes the response before billing")
	_key(KEY_P)
	var lifted := false
	for frame in 500:
		if game._road_response == null:
			break
		if body.position.y > original.y + 1.0 and scene.get_node("TowSling").visible and scene.get_node("TicketOfficer").visible:
			lifted = true
		await process_frame
	var seconds := float(Engine.get_physics_frames() - start - paused_ticks) / Engine.physics_ticks_per_second
	print("Accident cleared in ", seconds, " seconds of active play")
	_check(seconds >= 6 and seconds <= 9 and lifted, "The officer directs traffic while the crane lifts the car in a 6–9 s scene")
	_check(not body.visible and body.damage.collider.disabled and not car.freeze and game.metro_wallet.balance == 27
		and not game.audio._siren.playing, "Clearing removes the collider and charges one $3 fee")
	Input.action_press("accelerate")
	await _frames(112)
	Input.action_release("accelerate")
	_check((original - car.position).dot(car.global_basis.z) > 0.0 and game.metro_wallet.balance == 27, "The player drives through the old wreck position")


func _traffic_tow() -> void:
	var city := game.track as City
	var actors := city.actors
	var car := game.car
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(65.5, 0.76, -118.0)))
	actors.refresh_traffic(car.global_position)
	var body: City.CityActors.TrafficCar
	for frame in 600:
		for driver in actors.traffic_cars:
			if driver.kind != 5 and driver.speed > 0.0 and driver.pos.distance_to(car.global_position) <= 160.0:
				body = driver.body
				break
		if body != null:
			break
		await process_frame
	if not _check(body != null and not body.damage.collider.disabled, "A moving car is available for a tow in the near circle"):
		return
	var origin := body.global_position
	var forward := -body.global_basis.z
	car.reset_to(body.global_transform.translated_local(Vector3(0, 0.76, 8.0)))
	car.road_contact.emit(body, forward * 12.0, forward * 5.0, -forward, origin)
	body.apply_crash_impact(body.damage.wreck_strength, forward, origin)
	if not await _crews():
		return
	var scene := game._road_response as Accident
	if not _check(scene.tow_target == body, "The crane takes possession of the wrecked driver"):
		return
	for frame in 240:
		if scene.get_node("TowSling").visible:
			break
		await process_frame
	if not _check(body.damage.collider.disabled and scene.get_node("TowSling").visible, "Lifting disconnects the wreck collider"):
		return
	var parked := Node3D.new()
	city.add_child(parked)
	parked.global_position = Vector3(-717.0, 0.76, -233.0)
	actors.set_traffic_focus(parked)
	await _frames(24)
	_check(actors.traffic_center.is_equal_approx(parked.global_position) and scene.tow_target == body
			and body.global_position.y > origin.y and not body.is_in_group(&"metro_city_traffic"),
			"Leaving the area during the lift keeps the same wreck in the sling and outside the pool")
	actors.set_traffic_focus(null)
	parked.free()
	await _frames(24)
	_check(actors.traffic_center.is_equal_approx(car.global_position) and scene.tow_target == body and body.damage.collider.disabled,
			"Returning during the tow keeps the original wreck collision-free")
	await _frames(160)
	_check(not is_instance_valid(body) and game._road_response == null and not game._road_crash.active and not car.freeze,
			"The incident clears once and the towed car is freed")
	actors.refresh_traffic(Vector3(-717.0, 0.76, -233.0))
	actors.refresh_traffic(car.global_position)
	_check(not actors.traffic_cars.is_empty() and actors.traffic_cars.all(func(driver: Dictionary) -> bool: return driver.pos.distance_to(origin) > driver.half_len),
			"A second visit leaves the old wreck site clear")


func _bus() -> void:
	var service := (game.track as City).bus_service
	for id: String in ["midtown_plaza", "financial_core"]:
		var stop := service.stop_state(id).anchor
		game.car.reset_to(Transform3D(Basis.looking_at(Vector3(stop.dir.x, 0, stop.dir.y)), Vector3(stop.pos.x, 0.76, stop.pos.y)))
		for frame in 125:
			if service.fare_total == 1:
				break
			await process_frame
	if not _check(service.fare_total == 1 and service.onboard.size() == 2, "First rider has paid before collision"):
		return
	var phase := service.transfer_progress
	_impact(Vector3.ZERO, Vector3.FORWARD * 5, Vector3.FORWARD)
	if not await _crews():
		return
	_check(service.fare_total == 1 and is_equal_approx(phase, service.transfer_progress), "No transfer or fare while crews are active")
	await _skip()
	await _frames(76)
	_check(service.fare_total == 2 and game.metro_wallet.balance == 32 and game.metro_wallet.points == 0, "A rear-end impact costs nothing and the remaining rider pays once")


func _crossing(junction_id: String, moving: bool, side_impact: bool, creep_speed := 0.0) -> void:
	_key(KEY_R)
	await _frames(15)
	var city := game.track as City
	var junction: Dictionary
	var lane: Dictionary
	for item in MetroCityRoads.signal_intersections():
		if item.id == junction_id:
			junction = item
			for entry: Dictionary in item.approaches:
				if entry.dir.dot(Vector2.DOWN) > 0.99:
					lane = entry
					break
	var line: Vector2 = lane.stop_pos + Vector2.RIGHT * 3
	var before := game.metro_wallet.balance
	city.actors.elapsed = 14 if junction.signal_group == lane.axis else 3
	var bumper := -game.car.road_footprint().position.y + game.car.global_position.z
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(line.x, 0.76, line.y - 2.2 + bumper)))
	var rules := game._traffic_rules
	rules.reset_approach()
	rules.sample(line + Vector2.DOWN, Vector2.UP, 10, city.actors)
	rules.sample(line + Vector2.UP * 1.99, Vector2.UP, 10, city.actors)
	if side_impact:
		_impact(Vector3.FORWARD * 8, Vector3.RIGHT * 6, Vector3.RIGHT)
	elif moving:
		_impact(Vector3.FORWARD * 8, Vector3.ZERO, Vector3.BACK)
	else:
		_impact(Vector3.FORWARD * creep_speed, Vector3.FORWARD * 8, Vector3.FORWARD)
	if not await _crews():
		return
	var camera := junction_id == "fin_e_n"
	await _skip()
	var fee := 0 if side_impact or not moving else 3
	var expected := before - fee - (2 if moving and not camera else 0)
	_check(game.metro_wallet.balance == expected and game.metro_wallet.pending.size() == int(moving and camera), "Distinct red and crash decisions at %s moving=%s side=%s creep=%s" % [junction_id, moving, side_impact, creep_speed])
	if moving and not camera:
		_check(game.hud._message.text.contains("Red light $2") and game.hud._message.text.contains("Total $%d" % (fee + 2))
			and game.hud._metro_delta.text.contains("$%d" % (fee + 2)), "Skipping shows the entire combined invoice")
	if camera and moving:
		await _frames(1210)
		_check(game.metro_wallet.balance == expected - 2 and game.metro_wallet.pending.is_empty(), "Camera waits through the crash and delivers afterward")


func _damage(amount: float) -> void:
	var car := game.car
	var target := game.track.get_node("RepairStations/Midtown/BackWall") as StaticBody3D
	var impact := 4.0 + car.mass * 0.0009 + (amount - car.damage + 0.001) * ArcadeCar.CRUSH_SPEED_RANGE
	game._on_free_drive_impact(target, car.mass * impact, Vector3.FORWARD)
	if amount < 1.0:
		car.damage = amount
		game.hud.set_free_drive_damage(amount)


func _tow(damage: float, recover: bool) -> void:
	_key(KEY_R)
	await _frames(16)
	var car := game.car
	car.reset_to(Transform3D(Basis.IDENTITY, Vector3(2.4, 0.76, 430)))
	await _frames(20)
	_damage(damage)
	_impact(Vector3.ZERO, Vector3.FORWARD * 5, Vector3.FORWARD)
	if not await _crews():
		return
	var crane := (game._road_response as Accident).crane.model
	_key(KEY_K)
	_key(KEY_K)
	_check(game._metro_crane == null, "No early duplicate tow during clearance")
	await _skip()
	if damage < 0.70:
		_check(not car.freeze and game._road_response == null and game._metro_crane == null, "69 percent releases without tow")
		return
	if damage < 1.0:
		_check(game.hud._work_button.text.begins_with("CONTINUE") and game.hud._metro_crane_button.text.begins_with("TOW TO REPAIR"), "70 percent offers a choice")
		if not recover:
			_key(KEY_F)
			await _frames(2)
			_check(not car.freeze and game._metro_crane == null and game._road_response == null, "Continue preserves control without towing")
			return
		_tap(game.hud._metro_crane_button)
	_key(KEY_K)
	_key(KEY_F)
	await _frames(4)
	if not _check(game._metro_crane != null and game._metro_crane._crane.model == crane and game._metro_crane.phase == Recovery.Phase.LIFTING, "Direct lift reuses the same on-site crane at %s" % damage):
		return
	var flashing := false
	var drive_seconds := game._metro_crane._route_length / Recovery.ROAD_SPEED
	var recovery_frames := ceili((drive_seconds + 25.0) * Engine.physics_ticks_per_second)
	for frame in recovery_frames:
		if game._metro_crane == null:
			break
		for lamp in game._metro_crane._beacons:
			flashing = flashing or lamp.material_override.emission_energy_multiplier > 0.2
		await process_frame
	_check(not flashing, "No bright beacon on a transferred crane with visual effects off")
	await _frames(20)
	if not _check(game._metro_crane == null and game.car == car and game.hud._work_button.text.begins_with("REPAIR"), "Tow delivers the same car to a repair bay"):
		return
	_key(KEY_F)
	await _frames(195)
	_check(car.damage == 0 and not car.freeze and game.hud._driving_enabled and game.metro_wallet.balance == 30, "Repair restores driving without another fee")


func _mail() -> void:
	var city := game.track as City
	game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(city.nav_target_pos.x, 0.76, city.nav_target_pos.y)))
	await _frames(15)
	_key(KEY_F)
	await _frames(48)
	var destination := city.nav_target_pos
	_damage(0.42)
	_key(KEY_J)
	var detour := city.nav_target_pos
	_impact(Vector3.FORWARD * 8, Vector3.ZERO, Vector3.BACK)
	if not await _crews():
		return
	await _skip()
	_check(game.duty.work_done == 1 and city.repair_navigation_active and city.nav_target_pos == detour, "Mail progress and repair detour survive the scene")
	_key(KEY_J)
	_check(city.nav_target_pos == destination, "The original mailbox is still the next destination")
	_impact(Vector3.FORWARD * 8, Vector3.ZERO, Vector3.BACK)
	await _frames(9)
	_key(KEY_R)
	await _frames(24)
	_check(game._road_response == null and not game.car.freeze and game.metro_wallet.balance == 24, "Restart during the merge window settles once")


func _disabled_plane() -> void:
	_damage(1.0)
	_impact(Vector3.ZERO, Vector3.FORWARD * 5, Vector3.FORWARD)
	if not await _crews():
		return
	await _skip()
	_check(game._metro_crane == null and not game.hud._driving_enabled, "Disabled aircraft never starts the road tow")
	_key(KEY_R)
	await _frames(20)
	_check(game.car.damage == 0 and game.hud._driving_enabled, "Aircraft restart restores road controls")
