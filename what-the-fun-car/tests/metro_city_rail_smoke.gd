extends SceneTree

const City := preload("res://scripts/metro_city.gd")
const CityRail := preload("res://scripts/metro_city_rail.gd")
const Layout := preload("res://scripts/metro_city_layout.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const Service := preload("res://scripts/alder_rail_service.gd")
const STEP := 1.0 / 60.0

var game: RacingGame
var city: City
var rail: CityRail
var checks := 0
var failures := 0
var pictures := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pictures="):
			pictures = argument.trim_prefix("--pictures=")
	_run.call_deferred()


func _run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = "res://build/metro-city-rail-%d.cfg" % OS.get_process_id()
	root.add_child(game)
	await _frames(4)
	if await _enter():
		await _operation()
	game.audio.score.update_score(&"silent", 0.0, 0.0)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Metro City Elevated: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _enter() -> bool:
	_tap(game.hud._free_drive_button)
	_tap(game.hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	await _frames(25)
	city = game.track as City
	if not _check(city != null and game.running and game.car.grounded, "Free Drive launches the road city"):
		return false
	rail = city.elevated_rail
	var stock := rail.stock
	var starting_mileage := rail.network.location_at().y
	_key(KEY_F)
	_check(game.city_rail == null and not game.hud._work_button.visible, "The driver entrance is gated by Central Terminal")
	for _index in range(8):
		if city.nav_target_name == "Central Terminal":
			break
		_key(KEY_L)
	_check(city.nav_target_name == "Central Terminal" and not city.active_route.is_empty(), "Central Terminal is available on the road GPS")
	var entry := Layout.RAIL_ENTRY.get_center()
	game.car.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-35.0, 0.76, entry.y))
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.reset_physics_interpolation()
	await _frames(18)
	Input.action_press("accelerate")
	for _frame in range(160):
		await physics_frame
		if game.car.position.x > -18.0:
			break
	Input.action_release("accelerate")
	var reached := city.near_rail_entry(game.car.position) and game.car.speed_kph > 1.0
	_check(reached and game.hud._work_button.text.contains(AppLocale.t("DRIVE METRO")), "Driving into the signed bay reveals the rail action")
	_key(KEY_F)
	_check(game.city_rail == null and game.hud._message.text == AppLocale.t("PARK TO BOARD"), "The entrance asks a moving car to park")
	Input.action_press("brake")
	await _frames(60)
	Input.action_release("brake")
	await _frames(3)
	var terminal_sign := city.get_node("CentralTerminal/MetroDriverEntry") as Label3D
	_check(terminal_sign.text == AppLocale.t("METRO DRIVER ENTRY") and city.near_rail_entry(game.car.position) and game.car.grounded, "The Central Terminal entrance is named and reachable by car")
	_check(stock == rail.stock and rail.network.location_at().y > starting_mileage, "The visible train drives automatically while on the road")
	await _capture("01-central-terminal-driver-entry")
	var parked := game.car.global_transform
	_key(KEY_F)
	await _frames(4)
	if not _check(game.city_rail == rail and stock == rail.stock and rail.is_player_driving(), "F takes over the same train in the same Metro City"):
		return false
	_check(game.car.freeze and game.car.global_transform.is_equal_approx(parked) and not game.hud.visible and rail.hud.visible and root.get_camera_3d() == rail.camera, "The road car stays parked while rail controls and the rail camera take over")
	_check(rail.network.location_at().y == rail.network.station_for_id(CityRail.ENTRY_STATION).stop_m and rail.speed_mps == 0.0, "The session starts stopped at Central Terminal")
	await _capture("02-central-terminal-train")
	return true


func _operation() -> void:
	var hud := rail.hud
	var details := hud._detail_map
	var stock := rail.stock
	var start := rail.network.location_at()
	var road_view := game.camera_mode
	var road_distance := game.distance_driven
	var parked := game.car.global_transform
	_check(not hud._points.visible and hud._train_buttons.is_empty() and stock.train_id == Stock.TrainId.METRO_EMU3000, "The city HUD uses the dedicated consist and omits turnout and train selectors")
	_tap(hud._map)
	_check(hud.map_open and details.projected_lines.size() == 1 and details.station_positions.size() == 5 and details._portals.is_empty(), "Touch opens the map for one connected service with five stops")
	var expected_districts := ["West End", "Transit Quarter", "Transit Quarter", "Transit Quarter", "East Shore"]
	for index in rail.network.stations.size():
		var station := rail.network.stations[index]
		var world := rail.network.edge_frame(station.edge, station.stop_m).origin
		var point := Vector2(world.x, world.z)
		var platform_root := city.get_node("MetroViaduct/" + station.id.to_pascal_case() + "Platforms")
		var platform := platform_root.get_node("PlatformSouth") as StaticBody3D
		var shape: BoxShape3D = platform.get_child(0).shape
		var sign := platform_root.get_node("StationName") as Label3D
		var label := hud._map_legend.get_child(index * 3 + 1) as Label
		_check(city.district_at(point) == expected_districts[index] and label.text == station.label and sign.text == AppLocale.t(station.label.to_upper()) and details.station_positions[index].is_equal_approx(details.map_point(point)), "Station, platform signs and upgraded city map agree at " + station.label)
		var half_length := shape.size.x * 0.5
		var inside_platform := world.x - rail.network.rear_extent > platform.position.x - half_length and world.x + rail.network.front_extent < platform.position.x + half_length
		_check(inside_platform and is_equal_approx(world.y + Layout.PLATFORM_HEIGHT, platform.position.y + shape.size.y * 0.5), "The rail stop and full consist fit the platform at " + station.label)
	await _capture("03-five-station-map")
	_tap(hud._map_close)
	_key(KEY_W)
	await _frames(75)
	var moving := rail.network.location_at()
	var speed := rail.speed_mps
	_check(rail.drive_notch == 1 and speed > 1.0 and moving.y > start.y and hud._target.text.contains("5"), "A keyboard notch powers the consist through normal physics")
	_key(KEY_P)
	var elapsed := rail.service.elapsed
	await _frames(20)
	rail.step_automatic(10.0)
	_check(rail.paused and rail.network.location_at() == moving and rail.speed_mps == speed and rail.service.elapsed == elapsed, "Pause freezes the train and dwell clock, with no automatic movement")
	_tap(hud.find_child("Restart", true, false) as Control)
	_check(not rail.paused and rail.network.location_at() == start and rail.drive_notch == 0 and rail.service.elapsed == 0.0 and rail.service.onboard.is_empty() and rail.stock == stock, "Touch restart returns the same train and service to the original Central Terminal state")
	rail.set_physics_process(false)
	if not _serve(CityRail.ENTRY_STATION):
		return
	for id: String in ["museum_avenue", "east_shore", "museum_avenue", "central_terminal", "uptown_park", "west_end", "uptown_park", "central_terminal"]:
		_check(hud._map.next_station_id == id and hud._destination.text == AppLocale.t(rail.network.station_for_id(id).label), "Next-station panel and map agree on " + id)
		var terminal := id in ["east_shore", "west_end"]
		if not _check(_drive_to(id, terminal), "Real train controls stop at " + id):
			return
		if not _serve(id):
			return
		if id == "museum_avenue" and not rail.reverse:
			await _capture("04-museum-avenue-platform")
		if terminal:
			var was_reverse := rail.service_reversed
			var cab := rail.camera.global_basis.z
			_tap(hud._reverse_button)
			if not _check(rail.service_reversed != was_reverse and rail.reverse == rail.service_reversed and rail.camera.global_basis.z.dot(cab) < -0.8, "The stopped terminal cab switches ends and camera direction"):
				return
	_check(rail.service.fare_total > 0 and rail.network.location_at().distance_to(start) < 0.5, "The same four-car train completes both directions, returns to Central Terminal, and carries passengers")
	stock.ring_horn()
	_check(stock._horn.playing, "The horn is sounding before the handoff")
	_key(KEY_P)
	_tap(hud.find_child("ReturnToRoad", true, false) as Control)
	_check(game.city_rail == null and game.track == city and game.running and not rail.is_player_driving() and root.get_camera_3d() == game.camera, "The rail pause menu returns directly to the same city road mode")
	_check(game.car.global_transform.is_equal_approx(parked) and not game.car.freeze and game.camera_mode == road_view and game.distance_driven == road_distance and city.nav_target_name == "Central Terminal" and game.hud._driving_enabled, "Returning preserves the parked car, road camera preference, travelled distance and city GPS")
	_check(rail.network.location_at().distance_to(start) < 0.5 and rail.stock == stock, "Automation receives the train at the same place after release")
	rail.set_physics_process(true)
	await _frames(4)
	_tap(game.hud._work_button)
	if not _check(game.city_rail == rail and rail.stock == stock and rail.network.location_at() == start, "Touch can board the named entrance again without creating another train"):
		return
	_check(not stock._horn.playing, "The previous ride's horn stays silent on re-entry")
	hud = rail.hud
	var throttle := hud._throttle
	_touch(throttle, true, Vector2(0.5, 0.04))
	_touch(throttle, false, Vector2(0.5, 0.04))
	await _frames(225)
	_check(rail.drive_notch == 8 and rail.speed_mps > 6.0, "Touch selects the high driving notch")
	var before_brake := rail.speed_mps
	_touch(hud._brake, true)
	await _frames(60)
	_touch(hud._brake, false)
	_check(rail.speed_mps < before_brake - 2.0 and not Input.is_action_pressed("brake"), "Holding and releasing the touch brake changes speed and clears its input")
	_tap(hud._pause)
	var train_location := rail.network.location_at().y
	_tap(hud.find_child("ReturnToRoad", true, false) as Control)
	await _frames(30)
	_check(rail.network.location_at().y > train_location + 0.5 and stock == rail.stock and city.find_children("ElevatedMetroTrain", "", true, false).size() == 1, "The one automatic train continues from the mid-line handoff")
	Input.action_press("accelerate")
	await _frames(32)
	Input.action_release("accelerate")
	_check(game.car.position.distance_to(parked.origin) > 0.5 and game.car.speed_kph > 2.0, "Real road input drives the restored car again")


func _drive_to(id: String, terminal: bool) -> bool:
	var location := rail.network.station_for_id(id).stop_m
	for _notch in range(8):
		_key(KEY_W)
	var braking := false
	for _tick in range(5800):
		var remaining := absf(location - rail.network.location_at().y)
		var braking_distance := rail.speed_mps * rail.speed_mps / (2.0 * float(rail._train_spec.brake))
		if not terminal and not braking and remaining <= braking_distance + 0.16:
			braking = true
			Input.action_press("brake")
		rail.controls.sample(0.0)
		rail._physics_process(STEP)
		if rail.speed_mps == 0.0 and absf(location - rail.network.location_at().y) < 0.5:
			Input.action_release("brake")
			_key(KEY_X)
			return terminal or braking
	Input.action_release("brake")
	return false


func _serve(id: String) -> bool:
	_tap(rail.hud._door)
	if not _check(rail.service.current_station_id == id and rail.service.boarding_aligned and rail.hud._doors_open, "Doors open with the sill aligned at " + id):
		return false
	var location := rail.network.location_at()
	_key(KEY_W)
	for _tick in range(230):
		rail._physics_process(STEP)
	_check(rail.service.phase == Service.Phase.OPEN_IDLE and rail.network.location_at() == location and rail.drive_notch == 0, "Door interlock holds the train through station dwell")
	_key(KEY_O)
	return _check(rail.service.phase == Service.Phase.CLOSED and not rail.hud._doors_open, "Closing doors readies the consist to continue")


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _tap(control: Control) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	_push_touch(point, true)
	_push_touch(point, false)


func _touch(control: Control, pressed: bool, at := Vector2(0.5, 0.5)) -> void:
	_push_touch(control.get_global_transform_with_canvas() * (control.size * at), pressed)


func _push_touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.pressed = pressed
	event.position = point
	root.push_input(event, true)


func _frames(count: int) -> void:
	for _frame in count:
		await physics_frame


func _capture(name: String) -> void:
	if pictures.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(pictures)
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(pictures.path_join(name + ".png")) == OK, "Saved " + name)


func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)
	return condition
