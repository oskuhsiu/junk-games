extends SceneTree

const BoxTruck = preload("res://scripts/metro_box_truck_duty.gd")
const City = preload("res://scripts/metro_city.gd")
const Haul = preload("res://scripts/haul_duty.gd")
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
	var started := 0
	for id: String in RacingGame.VEHICLE_IDS:
		if not RacingGame.CALLS.has(id):
			continue
		if await _start_shift(id):
			started += 1
	_check(started == 20, "All twenty working vehicles can take a generated shift through the Garage")
	var metro_started := 0
	for id: String in RacingGame.METRO_JOBS:
		if await _start_metro_drive(id):
			metro_started += 1
	_check(metro_started == 12, "All twelve Metro duty vehicles get their first order in Free Drive")
	await _freight_shift()
	await _patrol_shift()
	await _bus_shift()
	await _start_metro_drive("metro_taxi")
	_check(game.running and game.duty == null and game.track.active_service_mode == "taxi", "Metro Taxi remains available for regular Free Drive fares")
	_check(game._record.get_sections().is_empty(), "Generated orders do not enter authored duty records")
	game.queue_free()
	await process_frame
	print("Dispatch shift: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _start_shift(id: String) -> bool:
	var index := _select_vehicle(id)
	for step in 3:
		if game.event_index == RacingGame.DUTY_SHIFT:
			break
		_tap(game.hud._event, 0.10)
	if not _check(game.event_index == RacingGame.DUTY_SHIFT and game.hud._event.text == "Dispatch Shift"
		and game.hud._drive_button.text.begins_with("START SHIFT"), id + " has a Dispatch Shift Garage entry"):
		return false
	_tap(game.hud._drive_button)
	await _frames(12)
	return _check(game.running and game.duty != null and game.duty.shift_seed >= 0
		and game.duty.target_position != Vector3.ZERO and game.car.vehicle_index == index
		and (game.track is City) == RacingGame.METRO_JOBS.has(id),
		id + " starts a generated job on its own venue with the selected vehicle")


func _select_vehicle(id: String) -> int:
	if game.running:
		_key(KEY_P)
	if game._started:
		_tap(game.hud._pause_garage)
	if game.free_drive:
		_tap(game.hud._events_button)
	var index := RacingGame.VEHICLE_IDS.find(id)
	for step in posmod(index - game.vehicle_index, RacingGame.VEHICLE_IDS.size()):
		_tap(game.hud._vehicle)
	var tag := ""
	if RacingGame.METRO_JOBS.has(id):
		tag = "METRO DUTY"
	elif RacingGame.CALLS.has(id):
		tag = "COAST DUTY"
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
	return _check(game.duty != null and game.duty.get_script() == RacingGame.METRO_JOBS[id] and game.duty.shift_seed >= 0
		and game.hud._duty_panel.is_visible_in_tree() and not game.track.nav_target_name.is_empty(),
		id + " receives a generated Metro City order with the duty HUD and GPS")


func _freight_shift() -> void:
	if not await _start_metro_drive("box_truck"):
		return
	var car := game.car
	var city := game.track as City
	for job_number in 3:
		var order := game.duty as BoxTruck
		var pickup := order.target_position
		if not _check(order._bays.size() >= 2 and order._bays.size() <= 4 and order._cargo.size() == order._bays.size() - 1,
			"The generated manifest has a pickup and one to three physical crates"):
			return
		for index in order._bays.size():
			await _park(order._bays[index], 5.0)
			_tap(game.hud._work_button)
			await _frames(131 if index == 0 else 85)
			if not _check(order.stage == index + 1, "Freight work advances after the crate transfer at stop %d" % index):
				return
		if not _check(order.completed and game.running and not game.finished and not car.freeze
			and game._shift_jobs_completed == job_number + 1 and game._shift_wait > 0.0 and not game.hud._work_button.visible
			and city.nav_target_name.is_empty(),
			"Completion leaves the driving session active while dispatch prepares another order"):
			return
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
		var previous_seed := order.shift_seed
		await _next_order(order)
		Input.action_release("brake")
		_check(game.duty != order and game.duty.shift_seed % 4 != previous_seed % 4
			and game.duty.target_position != pickup and game.car == car and game.track == city
			and position.distance_to(car.global_position) < 0.25 and game.lap_time < 1.0,
			"Dispatch assigns a different pickup without respawning the truck or the city")
		_check(not city.route_assist_enabled, "New work preserves the driver's GPS preference")


func _bus_shift() -> void:
	if not await _start_shift("city_bus"):
		return
	var car := game.car
	var track := game.track
	var order := game.duty as Haul
	for bay in order._bays:
		await _park(bay)
		_key(KEY_F)
		await _frames(95)
		if not _check(order._door_open and order._phase.is_empty(), "Passengers finish boarding at the generated coastal stop"):
			return
		_key(KEY_F)
		await _frames(60)
	if not _check(order.completed and game.running and game._shift_jobs_completed == 1 and not game.hud._map.has_stamp,
		"The coastal bus exchanges passengers and hands off to dispatch without a result overlay"):
		return
	var previous_seed := order.shift_seed
	await _next_order(order)
	_check(game.duty != order and game.duty.shift_seed % 4 != previous_seed % 4
		and game.car == car and game.track == track and game.hud._map.has_stamp,
		"The next coastal bus route uses the same bus and restores the live map marker")


func _patrol_shift() -> void:
	if not await _start_metro_drive("patrol_car"):
		return
	var car := game.car
	var city := game.track
	for number in range(1, 3):
		var order := game.duty as Patrol
		_tap(game.hud._work_button)
		if not _check(order.stage == Patrol.Phase.CALL_SITE and not order.locked, "Police Work does not deploy from another location"):
			return
		await _park(order._call_bay, 7.0)
		_tap(game.hud._work_button)
		if not _check(order.stage == Patrol.Phase.RESPONSE and order.locked and order._officers[0].node.visible,
			"Police Work deploys officers from the enlarged edge of the marked response bay"):
			return
		var saw_flash := false
		for frame in 360:
			if order.stage != Patrol.Phase.RESPONSE:
				break
			saw_flash = saw_flash or order._flash.visible
			await process_frame
		if not _check(saw_flash and order.stage == Patrol.Phase.TRANSPORT and not order.locked and not order._witness.node.visible
			and order._station_bay.visible, "The patrol response plays, the witness boards, and parking at the station is marked"):
			return
		await _park(order._station_bay, 7.0)
		_tap(game.hud._work_button)
		for frame in 300:
			if order.completed:
				break
			await process_frame
		if not _check(order.completed and game._shift_jobs_completed == number and game.running and not game.finished,
			"Handing off the witness completes exactly one Free Drive patrol order"):
			return
		var previous_seed := order.shift_seed
		await _next_order(order)
		if not _check(game.duty != order and game.duty.shift_seed % 4 != previous_seed % 4 and game.car == car and game.track == city,
			"A new patrol call arrives in the same car and city"):
			return


func _park(bay: Node3D, distance_behind := 0.0) -> void:
	var pose := bay.global_transform.translated_local(Vector3(0.0, 0.76, distance_behind))
	game.car.reset_to(pose)
	await _frames(25)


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
