extends SceneTree

const BoxTruck = preload("res://scripts/metro_box_truck_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const CraneRescue = preload("res://scripts/metro_crane_tow_duty.gd")
const Patrol = preload("res://scripts/metro_patrol_duty.gd")

var game: RacingGame
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("dispatch-shift")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(4)
	_check(game.hud._garage_version.is_visible_in_tree() and game.hud._garage_version.text == "v%s" % ProjectSettings.get_setting("application/config/version"),
		"The Garage shows the running project version")
	game._shift_random.seed = 2711
	var metro_started := 0
	for id: String in RacingGame.METRO_JOBS:
		if await _start_metro_drive(id):
			metro_started += 1
	_check(metro_started == 18, "All eighteen automatic Metro duty vehicles get their first order in Free Drive")
	await _freight_shift()
	await _rescue_shift(false)
	await _rescue_shift(true)
	await _patrol_shift()
	await _start_metro_drive("city_bus")
	_check(game.duty == null and game.track.active_service_mode == "bus", "City Bus starts Metro transit")
	await _start_metro_drive("metro_taxi")
	_check(game.running and game.duty == null and game.track.active_service_mode == "taxi", "Metro Taxi remains available for regular Free Drive fares")
	_check(game._record.get_sections().is_empty(), "Random shifts do not write single-job records")
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Dispatch shift: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _select_vehicle(id: String) -> int:
	if game.running:
		_key(KEY_P)
	if game._started:
		_tap(game.hud._pause_garage)
	var index := RacingGame.VEHICLE_IDS.find(id)
	for step in posmod(index - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		_tap(game.hud._vehicle)
	var tag := ""
	if RacingGame.METRO_JOBS.has(id) or RacingGame.METRO_CHALLENGES.has(id):
		tag = "METRO DUTY"
	_check(game.hud._vehicle_duty_label.text == AppLocale.t(tag) and game.hud._vehicle_duty_label.visible == (not tag.is_empty()),
		id + " shows the supported duty region by the Garage vehicle selector")
	return index


func _start_metro_drive(id: String) -> bool:
	var index := _select_vehicle(id)
	_tap(game.hud._free_drive_button)
	_tap(game.hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	await _frames(12)
	if not _check(game.running and game.free_drive and game.track is City and game.car.vehicle_index == index,
		id + " enters Metro City through Free Drive"):
		return false
	if not RacingGame.METRO_JOBS.has(id):
		return true
	var job: GDScript = CraneRescue if id == "mobile_crane" else RacingGame.METRO_JOBS[id]
	return _check(game.duty != null and game.duty.get_script() == job and game.duty.shift_seed >= 0
		and game.hud._duty_panel.is_visible_in_tree() and not game.track.nav_target_name.is_empty(),
		id + " receives a generated Metro City order with the duty HUD and GPS")


func _freight_shift() -> void:
	_select_vehicle("box_truck")
	game._shift_random.seed = 1
	_tap(game.hud._metro_duty_button)
	await _frames(12)
	if not _check(game.running and not game.free_drive and game.duty is BoxTruck and game.duty.shift_seed >= 0,
		"The freight shortcut starts a randomized shift"):
		return
	_check_freight_start()
	var first_pickup := game.duty.target_position
	_select_vehicle("box_truck")
	game._shift_random.seed = (6 << 32) | 2
	_tap(game.hud._metro_duty_button)
	await _frames(12)
	_check_freight_start()
	_check(game.duty.target_position != first_pickup, "The first Garage pickup changes with the dispatch seed")
	var car := game.car
	var city := game.track as City
	var districts := City.Facilities.DISTRICTS.keys()
	districts.append("")
	var pickups: Array[Vector3] = []
	var variants: Array[int] = []
	for job_number in districts.size():
		var order := game.duty as BoxTruck
		var pickup := order.target_position
		_check(order.district in districts and pickup not in pickups, "Dispatch visits each freight area once per bag")
		districts.erase(order.district)
		pickups.append(pickup)
		if not order.district.is_empty():
			var store := City.Facilities.by_id(order.district.to_snake_case() + "_warehouse")
			_check(pickup.distance_to(store.bay_pose.origin) < 0.2 and city.nav_target_name == store.name,
				order.district + " freight pickup and GPS use the same warehouse")
		if variants.size() == BoxTruck.VARIANTS.size():
			variants.clear()
		var variant := order.shift_seed % BoxTruck.VARIANTS.size()
		_check(variant not in variants, "Freight variants rotate independently within the longer district bag")
		variants.append(variant)
		if not _check(order._bays.size() >= 2 and order._bays.size() <= 4 and order._cargo.size() == order._bays.size() - 1,
			"The generated manifest has a pickup and one to three physical crates"):
			return
		for index in order._bays.size():
			await _park(order._bays[index], 5.0)
			_tap(game.hud._work_button)
			await _frames(131 if index == 0 else 85)
			if job_number == 2 and index == 0:
				order.register_impact(4.0)
			if not _check(order.stage == index + 1, "Freight work advances after the crate transfer at stop %d" % index):
				return
		if not _check(order.completed and game.running and not game.finished and not car.freeze
			and game._shift_jobs_completed == job_number + 1 and game._shift_wait > 0.0 and not game.hud._work_button.visible
			and city.nav_target_name.is_empty(),
			"Completion leaves the driving session active while dispatch prepares another order"):
			return
		var streak := job_number + 1 if job_number < 2 else job_number - 2
		_check(game._clean_streak == streak and game.hud._clean_streak.text == (AppLocale.t("CLEAN ×%d" % streak) if streak else ""),
			"Clean deliveries build a streak and a damaged one breaks it")
		var clock := game.lap_time
		var parked := car.global_position
		Input.action_press("reverse")
		await _frames(36)
		Input.action_release("reverse")
		Input.action_press("brake")
		await _frames(24)
		_check(parked.distance_to(car.global_position) > 0.25 and is_equal_approx(game.lap_time, clock),
			"The truck can drive during the interval without counting extra time against the completed job")
		var position := car.global_position
		if job_number == 0:
			_key(KEY_N)
			var remaining := game._shift_wait
			_key(KEY_P)
			await _frames(30)
			_check(is_equal_approx(game._shift_wait, remaining), "Pausing also pauses the dispatch interval")
			_key(KEY_P)
		var previous_district := order.district
		await _next_order(order)
		Input.action_release("brake")
		_check(game.duty != order and game.duty.shift_seed % BoxTruck.VARIANTS.size() != variant and game.duty.district != previous_district
			and game.duty.target_position != pickup and game.car == car and game.track == city
			and position.distance_to(car.global_position) < 0.25 and game.lap_time < 1.0,
			"Dispatch assigns a different pickup without respawning the truck or the city")
		_check(not city.route_assist_enabled, "New work preserves the driver's GPS preference")
	_check(districts.is_empty(), "A full shift visits the inner city and all eight outer districts")


func _check_freight_start() -> void:
	var order := game.duty as BoxTruck
	var bay := order._bays[0]
	var offset := bay.to_local(game.car.global_position)
	var point := Vector2(bay.global_position.x, bay.global_position.z)
	_check(absf(offset.x) < 0.2 and offset.z > 0.0 and offset.z < 15.0 and game.car.global_basis.z.dot(bay.global_basis.z) > 0.99
		and game.track.nav_target_pos.is_equal_approx(point) and order.target_position.is_equal_approx(bay.global_position),
		"The Garage places the truck on the approach to the assigned pickup shown on GPS")


func _rescue_shift(free_drive: bool) -> void:
	if free_drive:
		if not await _start_metro_drive("mobile_crane"):
			return
	else:
		_select_vehicle("mobile_crane")
		_tap(game.hud._crane_tow_button)
		await _frames(12)
	var car := game.car
	var city := game.track
	for number in range(1, 2 if free_drive else 3):
		var order := game.duty as CraneRescue
		if not _check(order != null and order.shift_seed >= 0, "The crane starts a rescue order"):
			return
		await _park(order._pickup)
		_key(KEY_F)
		await _frames(170)
		if not _check(order.stage == 1 and not order.locked, "The crane picks up the assigned coupe"):
			return
		await _park(order._bay)
		_tap(game.hud._work_button)
		await _frames(170)
		if not _check(order.completed and game.running and not game.finished and game._shift_jobs_completed == number,
			"The crane can continue driving after unloading"):
			return
		var previous := order._pickup.global_position
		var district := order.district
		await _next_order(order)
		_check(game.duty.district != district and game.duty.target_position != previous and game.track == city and game.car == car,
			"The crane moves on to another work area without a respawn")
		if free_drive:
			_check(game.duty is RacingGame.MetroMobileCraneDuty, "Free Drive follows a crane rescue with an equipment lift")
		else:
			_check(game.duty is CraneRescue, "The rescue shortcut keeps dispatching crane rescues")


func _patrol_shift() -> void:
	if not await _start_metro_drive("patrol_car"):
		return
	var car := game.car
	var city := game.track as City
	for number in range(1, 3):
		var order := game.duty as Patrol
		_check(game._clean_streak == 0 and game.hud._clean_streak.text.is_empty(), "A new shift or a red-light fault resets the streak")
		_tap(game.hud._work_button)
		if not _check(order.stage == Patrol.Phase.CALL_SITE and not order.locked, "Police Work does not deploy from another location"):
			return
		await _park(order._call_bay, 7.0)
		_tap(game.hud._work_button)
		if not _check(order.stage == Patrol.Phase.RESPONSE and order.locked and order._officers[0].node.visible,
			"Police Work deploys officers from the enlarged edge of the marked response bay"):
			return
		if number == 1:
			_take_repair_detour(city)
		var saw_flash := false
		for frame in 360:
			if order.stage != Patrol.Phase.RESPONSE:
				break
			saw_flash = saw_flash or order._flash.visible
			await process_frame
		if not _check(saw_flash and order.stage == Patrol.Phase.TRANSPORT and not order.locked and not order._witness.node.visible
			and order._station_bay.visible, "The patrol response plays, the witness boards, and parking at the station is marked"):
			return
		if number == 1:
			_check(city.repair_navigation_active, "Boarding does not cancel a repair detour")
			_key(KEY_J)
			var station := Patrol.STATION_NAME if order.district.is_empty() else order.district + " Police"
			_check(city.nav_target_name == station and city.nav_target_pos == Vector2(order.target_position.x, order.target_position.z),
				"Canceling the detour after boarding restores station guidance")
		game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(-56.5, 0.76, -33.0)))
		city.actors.elapsed = 12.0
		await _frames(25)
		_check(order.detail == AppLocale.t("Red · green in %d s") % 10 and order.quality == 0, "The red countdown uses the actual inbound signal")
		if number == 2:
			city.actors.elapsed = 20.0
			await _frames(132)
			_check(order.detail == AppLocale.t("Green · %d s left") % 8, "A stopped escort sees the light turn green")
		Input.action_press("accelerate")
		for frame in 240:
			await process_frame
			if car.position.z < -48.0:
				break
		Input.action_release("accelerate")
		_check(car.position.z < -48.0 and order.quality == (1.0 if number == 1 else 0.0),
			"Driving over the same line counts one red-light fault or none after waiting")
		await _park(order._station_bay, 7.0)
		_tap(game.hud._work_button)
		for frame in 300:
			if order.completed:
				break
			await process_frame
		if not _check(order.completed and game._shift_jobs_completed == number and game.running and not game.finished,
			"Handing off the witness completes exactly one Free Drive patrol order"):
			return
		_check(game._clean_streak == number - 1, "Only the signal-compliant escort earns a clean job")
		var previous_seed := order.shift_seed
		if number == 2:
			_take_repair_detour(city)
		await _next_order(order)
		if number == 2:
			_check(city.repair_navigation_active, "Dispatch does not cancel a repair detour between orders")
			_key(KEY_J)
			_check(city.nav_target_pos == Vector2(game.duty.target_position.x, game.duty.target_position.z),
				"Canceling the detour picks up the newly assigned stop")
		if not _check(game.duty != order and game.duty.shift_seed % Patrol.VARIANTS.size() != previous_seed % Patrol.VARIANTS.size() and game.car == car and game.track == city,
			"A new patrol call arrives in the same car and city"):
			return


func _take_repair_detour(city: City) -> void:
	var wall := city.get_node("RepairStations/" + City.CityLayout.REPAIR_STATIONS[0].id + "/BackWall") as StaticBody3D
	var car := game.car
	var impact_speed := 4.0 + car.mass * 0.0009 + 0.4 * ArcadeCar.CRUSH_SPEED_RANGE
	car.resolve_free_drive_impact(car.mass * impact_speed, wall, Vector3.FORWARD)
	_key(KEY_J)
	_check(city.repair_navigation_active, "J marks a repair station for the damaged patrol car")


func _park(bay: Node3D, distance_behind := 0.0) -> void:
	var pose := bay.global_transform.translated_local(Vector3(0.0, 0.76, distance_behind))
	game.car.reset_to(pose)
	await _frames(25)


func _ride_scooter_gps(bay: Node3D) -> bool:
	const ScooterInput = preload("res://tools/road_input.gd")
	var curve := Curve2D.new()
	for point: Vector2 in game.hud._map.nav_path:
		curve.add_point(point)
	var heading := -Vector2(bay.basis.z.x, bay.basis.z.z)
	var car := game.car
	var distance := game.distance_driven
	var length := curve.get_baked_length()
	var collided := false
	var stop := false
	var passed_moving := false
	for tick in maxi(3600, ceili(length * 15.0)):
		var pos := Vector2(car.position.x, car.position.z)
		var progress := curve.get_closest_offset(pos)
		var remaining := length - progress
		var aim := curve.sample_baked(minf(progress + 4.2, length), true) + heading * maxf(0, 4.2 - remaining)
		var forward := -Vector2(car.basis.z.x, car.basis.z.z)
		var steer := clampf(forward.angle_to(pos.direction_to(aim)) * 3.1, -1.0, 1.0)
		ScooterInput.release()
		if absf(steer) > 0.001:
			Input.action_press("steer_right" if steer > 0.0 else "steer_left", absf(steer))
		stop = stop or remaining < 0.8
		var speed := car.speed_kph / 3.6
		var target := 4.0 if remaining < 12 or absf(steer) > 0.3 else 9.0
		if stop:
			Input.action_press("brake")
		elif speed < target:
			Input.action_press("accelerate", minf(1, target - speed))
		elif speed > target + 0.3:
			Input.action_press("brake", 0.3)
		await process_frame
		collided = collided or car.obstacle_contact
		if not passed_moving and remaining < 1.1 and car.speed_kph > 2.0:
			passed_moving = true
			_key(KEY_F)
			_check(not car.freeze and not game.hud._work_button.visible, "F during the rolling approach cannot start the walk")
		if stop and car.speed_kph < 0.25:
			break
	ScooterInput.release()
	await _frames(3)
	print("GPS leg %.2f m ridden %.2f m, offset " % [length, game.distance_driven - distance], bay.to_local(car.global_position), " collision ", collided, " speed ", car.speed_kph)
	return passed_moving and not collided and game.distance_driven - distance > length - 5.0


func _next_order(order: DispatchDuty) -> void:
	for frame in 380:
		if game.duty != order:
			return
		await process_frame


func _frames(n: int) -> void:
	for frame in n:
		await process_frame


func _tap(button: Button, horizontal := 0.5) -> void:
	var rect := button.get_global_rect()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = rect.position + rect.size * Vector2(horizontal, 0.5)
		event.pressed = pressed
		root.push_input(event, true)


func _key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)
	return condition
