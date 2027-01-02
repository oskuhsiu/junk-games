extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Crane = preload("res://scripts/metro_crane_recovery.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")

var game: RacingGame
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-crane-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	game._cycle_vehicle(RacingGame.VEHICLE_IDS.find("family_sedan") - game.vehicle_index)
	_tap(game.hud._free_drive_button)
	_tap(game.hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	_check(game.track is City and (game.track as City).actors.traffic_center.is_equal_approx(game.car.global_position),
		"Traffic is centered on the spawn before the first driving frame")
	await _frames(20)
	if _check(game.running and game.track is City, "Free Drive destination button opens live Metro City"):
		await _verify_rail_handoff()
		await _verify_call_threshold_and_self_repair()
		await _verify_disabled_recovery()
		await _verify_short_recovery_with_bus()
		await _verify_cleanup()
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro crane recovery: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_rail_handoff() -> void:
	var city := game.track as City
	var actors := city.actors
	await _place(Layout.RAIL_ENTRY.get_center(), Vector3.RIGHT)
	var parked := game.car.global_position
	var approaching := false
	for frame in 180:
		approaching = actors.traffic_cars.any(func(driver: Dictionary) -> bool:
			return driver.pos.distance_to(parked) <= 160.0 and driver.speed > 0.0)
		if approaching:
			break
		await process_frame
	if not _check(approaching, "Moving traffic reaches the terminal within three seconds of parking"):
		return
	_press(KEY_F)
	if not _check(game.city_rail != null and actors.traffic_center.is_equal_approx(game.city_rail.camera.global_position),
			"Boarding the train transfers traffic to the train camera before rendering"):
		return
	var rail := game.city_rail
	var terminal := rail.camera.global_position
	for input in ["HUD", "keyboard"]:
		rail.set_drive_notch(8)
		for frame in 1200:
			await process_frame
			if actors.traffic_center.distance_to(terminal) >= 50.0:
				break
		var displacement := actors.traffic_center.distance_to(terminal)
		_check(displacement >= 50.0 and displacement < 60.0,
				"%s restart begins %.2f m from the terminal, below the teleport threshold" % [input, displacement])
		if input == "HUD":
			_press(KEY_P)
			_tap(rail.hud.find_child("Restart", true, false) as Button)
		else:
			_press(KEY_R)
		_check(not rail.paused and rail.drive_notch == 0 and rail.camera.global_position.is_equal_approx(terminal)
				and actors.traffic_center.is_equal_approx(rail.camera.global_position),
				"%s restart synchronizes traffic before rendering, residual distance %.2f m" % [input, actors.traffic_center.distance_to(rail.camera.global_position)])
	rail.set_drive_notch(8)
	for frame in 2400:
		await process_frame
		if actors.traffic_center.distance_to(parked) > 260.0:
			break
	_check(actors.traffic_center.distance_to(parked) > 260.0 and game.car.global_position.is_equal_approx(parked),
			"Traffic follows the moving train while the car stays at the terminal")
	rail.garage_requested.emit()
	_check(game.city_rail == null and actors.traffic_center.is_equal_approx(parked) and not actors.traffic_cars.is_empty()
			and actors.traffic_cars.all(func(driver: Dictionary) -> bool: return driver.pos.distance_to(parked) <= 220.0),
			"Returning to the car restores nearby traffic before the road view resumes")


func _verify_call_threshold_and_self_repair() -> void:
	var hud := game.hud
	var site: Dictionary = Layout.REPAIR_STATIONS[0]
	await _place(site.entrance + Layout.REPAIR_BAY.get_center(), Vector3.FORWARD)
	_damage(0.699)
	await process_frame
	_press(KEY_K)
	_check("69%" in hud._best.text and not hud._metro_crane_button.is_visible_in_tree() and game._metro_crane == null,
		"69.9% shows 69%, and K cannot request a crane")
	_damage(0.70)
	await process_frame
	_check("70%" in hud._best.text and hud._metro_crane_button.is_visible_in_tree() and "CALL CRANE" in hud._metro_crane_button.text,
		"At exactly 70%, the HUD exposes Call Crane")
	_check(hud._work_button.is_visible_in_tree() and "REPAIR" in hud._work_button.text and hud._metro_repair_button.is_visible_in_tree()
		and hud._driving_enabled, "A driveable 70%% car can still use repair, repair GPS and driving controls (%s, %s, %s, %s)"
		% [hud._work_button.is_visible_in_tree(), hud._work_button.text, hud._metro_repair_button.is_visible_in_tree(), hud._driving_enabled])
	_press(KEY_F)
	await _frames(190)
	_check(game.car.damage == 0.0 and game._metro_crane == null and hud._driving_enabled and not hud._metro_crane_button.is_visible_in_tree(),
		"Normal station repair works without calling a crane")


func _verify_disabled_recovery() -> void:
	var hud := game.hud
	var city := game.track as City
	var site: Dictionary = Layout.REPAIR_STATIONS[0]
	await _place(Vector2(62.0, 283.0), Vector3.FORWARD)
	Input.action_press("accelerate", 0.4)
	await _frames(80)
	Input.action_release("accelerate")
	await _frames(10)
	_damage(1.0)
	await _frames(30)
	var car := game.car
	var model := car.model
	var layer := car.collision_layer
	var mask := car.collision_mask
	var odometer := game.distance_driven
	var start := car.global_position
	var signal_post: StaticBody3D = city.actors.signal_root.get_child(0)
	signal_post.apply_crash_impact(20000.0, Vector3.RIGHT, signal_post.global_position + Vector3.UP)
	var elapsed := city.actors.elapsed
	_check(car.damage == 1.0 and odometer > 0.0 and hud._best.text == "ENGINE DISABLED" and not hud._driving_enabled
		and hud._metro_crane_button.is_visible_in_tree(), "A real 100% impact still exposes the crane touch target with driving disabled")
	_tap(hud._metro_crane_button)
	var rescue := game._metro_crane
	if not _check(rescue != null and rescue.car == car and rescue.station_name == site.name, "Touch requests the reachable Midtown station for the same player car"):
		return
	var arrival := rescue.global_position
	_check(hud._metro_crane_button.disabled and "CRANE ARRIVING" == hud._metro_crane_button.text, "HUD shows the crane dispatch immediately")
	_press(KEY_K)
	_tap(hud._metro_crane_button)
	_press(KEY_F)
	_check(game._metro_crane == rescue and city.get_node("RecoveryCrane") == rescue and game._repair_remaining == 0.0,
		"Repeated key, touch and work inputs leave one rescue and no repair timer")
	var saw_lift := false
	var saw_transit := false
	var saw_unload := false
	var paused := false
	var valid_roads := true
	var cargo_attached := true
	var feet_clear := false
	var camera_framed := false
	var previous_crane := arrival
	var road_travel := 0.0
	var lowering_y := 0.0
	var hook_gap := 0.0
	Input.action_press("accelerate")
	Input.action_press("steer_right")
	for frame in 3600:
		await process_frame
		if game._metro_crane == null:
			_check(city.actors.traffic_center.is_equal_approx(car.global_position) and not city.actors.traffic_cars.is_empty(),
					"The repair handoff has nearby traffic before the first frame back in the car")
			break
		match rescue.phase:
			Crane.Phase.LIFTING:
				saw_lift = saw_lift or (hud._metro_crane_button.text == "LIFTING VEHICLE" and car.global_position.y > start.y + 0.5
					and rescue.global_position.distance_to(arrival) > 20.0)
			Crane.Phase.TRANSPORTING:
				saw_transit = saw_transit or hud._metro_crane_button.text == "TOWING TO REPAIR"
				var road := Roads.distance_to_roads(Vector2(rescue.global_position.x, rescue.global_position.z))
				valid_roads = valid_roads and road.dist_asphalt <= 0.0
				hook_gap = maxf(hook_gap, rescue._crane.work_tip.global_position.distance_to(rescue._car_hook()))
				cargo_attached = (cargo_attached and car.freeze and car._throttle == 0.0 and car._steering == 0.0 and not hud._driving_enabled
					and rescue._crane.work_tip.global_position.distance_to(rescue._car_hook()) < 0.12)
				feet_clear = feet_clear or car.global_position.y > 1.4
				camera_framed = camera_framed or (game.camera.is_position_in_frustum(car.global_position) and game.camera.is_position_in_frustum(rescue.global_position))
				road_travel += rescue.global_position.distance_to(previous_crane)
				if not paused and road_travel > 20.0:
					_press(KEY_P)
					var crane_pose := rescue.global_transform
					var car_pose := car.global_transform
					var offset := rescue._offset
					await _frames(30)
					_check(not game.running and game._metro_crane == rescue and rescue._offset == offset and rescue.global_transform == crane_pose
						and car.global_transform == car_pose and not hud._metro_crane_button.is_visible_in_tree(), "Pause holds the same rescue, both poses and the road progress")
					_press(KEY_ENTER)
					await _frames(12)
					_check(game.running and rescue._offset > offset and game._metro_crane == rescue and car.freeze and not hud._driving_enabled,
						"Resume continues the same tow with driving still locked")
					paused = true
			Crane.Phase.UNLOADING:
				lowering_y = maxf(lowering_y, car.global_position.y)
				saw_unload = saw_unload or (hud._metro_crane_button.text == "UNLOADING VEHICLE" and lowering_y - car.global_position.y > 0.4)
		previous_crane = rescue.global_position
	Input.action_release("accelerate")
	Input.action_release("steer_right")
	await _frames(28)
	_check(saw_lift and saw_transit and saw_unload and camera_framed, "The same crane arrives, raises the car, tows and lowers it with on-screen stage labels")
	_check(valid_roads and road_travel > 100.0 and feet_clear and cargo_attached and paused,
		"The hoisted car travels %.1f m along roads with pedals and steering inert (%s, %s, %s, %.3f)" % [road_travel, valid_roads, feet_clear, cargo_attached, hook_gap])
	_check(game._metro_crane == null and not is_instance_valid(rescue) and city.encloses_repair_footprint(car.road_footprint())
		and car.grounded and car.collision_layer == layer and car.collision_mask == mask and hud._work_button.is_visible_in_tree(),
		"Delivery releases the original grounded car inside the bay and offers Repair")
	_check(game.car == car and car.model == model and car.damage == 1.0 and not hud._driving_enabled and signal_post.broken
		and city.actors.elapsed > elapsed and is_equal_approx(game.distance_driven, odometer), "Tow preserves damage, mileage and live city state")
	_press(KEY_F)
	await _frames(25)
	_check(game._repair_remaining > 0.0 and car.freeze and not hud._driving_enabled, "F starts the existing timed repair on the disabled car")
	_tap(hud._work_button)
	_check(game._repair_remaining == 0.0 and car.damage == 1.0 and not hud._driving_enabled and not car.freeze, "Touching Cancel leaves the engine disabled")
	_press(KEY_F)
	await _frames(190)
	_check(game.car == car and car.model == model and car.damage == 0.0 and game._wreck_elapsed < 0.0 and not car._engine_smoke.emitting
		and signal_post.broken and not hud._wreck_reset_button.is_visible_in_tree() and hud._driving_enabled and is_equal_approx(game.distance_driven, odometer),
		"Finishing repair restores the same car, clears the wreck UI and preserves the session")
	var repaired := car.global_position
	Input.action_press("accelerate", 0.4)
	await _frames(90)
	var unsteered := car.global_basis.z
	Input.action_press("steer_right", 0.12)
	await _frames(24)
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	Input.action_press("brake")
	await _frames(24)
	_check(car.global_position.distance_to(repaired) > 3.0 and game.distance_driven > odometer + 3.0
		and not car.global_basis.z.is_equal_approx(unsteered) and car.braking, "The repaired car accelerates, steers and brakes under player input")
	Input.action_release("brake")


func _verify_short_recovery_with_bus() -> void:
	var hud := game.hud
	var actors := (game.track as City).actors
	var previous := actors.traffic_root.get_children()
	_press(KEY_P)
	_tap(hud._pause_garage)
	_check(not previous.is_empty() and previous.filter(is_instance_valid).is_empty() and actors.proxy_count == 0
			and actors.traffic_root.get_child_count() == 0 and get_nodes_in_group(&"metro_city_traffic").is_empty(),
			"Returning to the Garage releases the active and sleeping fleet before switching vehicles")
	game._cycle_vehicle(RacingGame.VEHICLE_IDS.find("metro_bus") - game.vehicle_index)
	_tap(hud._drive_button)
	var site: Dictionary = Layout.REPAIR_STATIONS[1]
	var road: Vector2 = Roads.distance_to_roads(site.entrance).closest_point
	await _place(road, Vector3.RIGHT)
	_damage(0.70)
	_press(KEY_K)
	var rescue := game._metro_crane
	var car := game.car
	if not _check(rescue != null and rescue.station_name == site.name and game.vehicle_index == RacingGame.VEHICLE_IDS.find("metro_bus"),
		"A Metro Bus at exactly 70% can call from the road at West End Repair's entrance"):
		return
	for frame in 1300:
		await process_frame
		if game._metro_crane == null:
			break
	await _frames(25)
	var bay := Layout.REPAIR_BAY
	bay.position += site.entrance
	_check(game._metro_crane == null and bay.encloses(car.road_footprint()) and game.car == car and car.damage == 0.70 and hud._driving_enabled,
		"A short route delivers the whole Metro Bus into the West End bay with its engine still driveable")


func _verify_cleanup() -> void:
	var hud := game.hud
	var car := game.car
	var layer := car.collision_layer
	var mask := car.collision_mask
	await _place(Vector2(-844.0, -233.0), Vector3.RIGHT)
	_damage(0.70)
	_press(KEY_K)
	var rescue := game._metro_crane
	if not _check(rescue != null and rescue.station_name == Layout.REPAIR_STATIONS[1].name, "K calls West End Repair at 70% in the expansion"):
		return
	await _frames(10)
	var actors := (game.track as City).actors
	var previous := actors.traffic_root.get_children()
	_press(KEY_R)
	_check(actors.traffic_center.is_equal_approx(car.global_position) and not previous.is_empty()
			and previous.filter(is_instance_valid).is_empty() and actors.elapsed == 0.0,
			"Restart clears the old traffic pool and centers on the spawn before rendering")
	await _frames(20)
	_check(game.running and not is_instance_valid(rescue) and game._metro_crane == null and game.car.damage == 0.0 and hud._driving_enabled
		and not hud._metro_crane_button.is_visible_in_tree() and car.collision_layer == layer and car.collision_mask == mask,
		"Restart clears the crane, its HUD and control and collision locks")
	_damage(0.75)
	_press(KEY_K)
	rescue = game._metro_crane
	_press(KEY_P)
	_tap(hud._pause_maps)
	_tap(hud._destination_buttons[DrivingHud.Destination.PORT_ALDER])
	await _frames(20)
	_check(game.running and game.track is not City and game.car == car and not is_instance_valid(rescue) and game._metro_crane == null
		and hud._driving_enabled and not hud._metro_crane_button.is_visible_in_tree(), "A direct map change releases a pending rescue and starts ordinary driving")
	_press(KEY_P)
	_tap(hud._pause_maps)
	_tap(hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
	await _frames(20)
	_damage(0.75)
	_press(KEY_K)
	rescue = game._metro_crane
	_press(KEY_P)
	_tap(hud._pause_garage)
	await _frames(20)
	_check(hud._overlay_kind == "start" and not is_instance_valid(rescue) and game._metro_crane == null and hud._metro_crane_stage.is_empty(),
		"Leaving Metro City from pause removes a pending rescue")
	game._cycle_vehicle(1)
	_tap(hud._free_drive_button)
	_tap(hud._destination_buttons[DrivingHud.Destination.PORT_ALDER])
	await _frames(20)
	_check(game.running and game.car != car and game._metro_crane == null and hud._driving_enabled and not hud._metro_crane_button.is_visible_in_tree(),
		"A new vehicle and map start with ordinary controls and no recovery UI")


func _place(point: Vector2, heading: Vector3) -> void:
	game.car.reset_to(Transform3D(Basis.looking_at(heading), Vector3(point.x, Layout.SPAWN.y, point.y)))
	await _frames(22)


func _damage(amount: float) -> void:
	var car := game.car
	var target := game.track.get_node("RepairStations/Midtown/BackWall") as StaticBody3D
	var impact := 4.0 + car.mass * 0.0009 + (amount - car.damage + 0.001) * ArcadeCar.CRUSH_SPEED_RANGE
	game._on_free_drive_impact(target, car.mass * impact, Vector3.FORWARD)
	if amount < 1.0:
		car.damage = amount
		game.hud.set_free_drive_damage(amount)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _tap(button: Button) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + label)
	return condition
