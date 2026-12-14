extends SceneTree

const City = preload("res://scripts/metro_city.gd")
const Layout = preload("res://scripts/metro_city_layout.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")

var game: RacingGame
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage := DirAccess.create_temp("metro-repair-smoke")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await process_frame
	var preferences := DrivingPreferences.new()
	preferences.values[&"language"] = AppLocale.LanguageMode.EN
	game.hud.preferences_applied.emit(preferences)
	for vehicle: String in ["city_bus", "mobile_crane", "flatbed_tow"]:
		game._cycle_vehicle(RacingGame.VEHICLE_IDS.find(vehicle) - game.vehicle_index)
		if game.track is City:
			_tap(game.hud._drive_button)
		else:
			_tap(game.hud._free_drive_button)
			_tap(game.hud._destination_buttons[DrivingHud.Destination.METRO_CITY])
		await _frames(20)
		var city := game.track as City
		if not _check(game.running and city != null and RacingGame.VEHICLE_IDS[game.vehicle_index] == vehicle, vehicle + " starts Metro City"):
			break
		if vehicle == "city_bus":
			_verify_station_layout(city)
			await _verify_navigation(city)
		for site: Dictionary in Layout.REPAIR_STATIONS:
			await _verify_driving_and_repair(city, site, vehicle)
		if vehicle == "flatbed_tow":
			await _verify_restart(city)
		_press(KEY_P)
		game.hud.selection_requested.emit()
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro repair: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_station_layout(city: City) -> void:
	var districts := PackedStringArray()
	var expanded := false
	for site: Dictionary in Layout.REPAIR_STATIONS:
		var station := city.get_node("RepairStations/" + site.id) as Node3D
		var sign := station.get_node("RepairStationName") as Label3D
		var roof := station.get_node("Canopy") as StaticBody3D
		var west := station.get_node("WestWall") as StaticBody3D
		var east := station.get_node("EastWall") as StaticBody3D
		var roof_shape := (roof.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var wall_shape := (west.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var point: Vector2 = site.entrance
		var bay := Layout.REPAIR_BAY
		var road := Roads.distance_to_roads(point)
		_check(sign.is_visible_in_tree() and sign.text == site.name.to_upper() and sign.global_basis.z.z < -0.99, site.name + " has a road-facing station sign")
		_check(is_equal_approx(roof.global_position.y - roof_shape.size.y * 0.5, Layout.REPAIR_CLEARANCE), site.name + " has seven metres of open canopy height")
		_check(is_equal_approx(west.global_position.x + wall_shape.size.x * 0.5, point.x + bay.position.x)
			and is_equal_approx(east.global_position.x - wall_shape.size.x * 0.5, point.x + bay.end.x), site.name + " posts align with the painted bay")
		_check(is_zero_approx(road.dist_asphalt) and road.edge.bus_allowed, site.name + " opens onto a bus-accessible road")
		districts.append(city.district_at(point))
		expanded = expanded or point.abs().x > Roads.INNER_CITY_HALF_EXTENT or point.abs().y > Roads.INNER_CITY_HALF_EXTENT
	_check(districts[0] != districts[1] and expanded, "Both districts are served, including the expansion")


func _verify_navigation(city: City) -> void:
	var hud := game.hud
	await _position_on_road(Layout.REPAIR_STATIONS[0].entrance)
	_damage_at_station(city, Layout.REPAIR_STATIONS[0], 0.299)
	_press(KEY_J)
	await process_frame
	_check(not hud._metro_repair_button.is_visible_in_tree() and "29%" in hud._best.text and not city.repair_navigation_active, "29.9% damage displays below the navigation threshold and J does nothing")
	game.car.damage = 0.30
	hud.set_free_drive_damage(game.car.damage)
	await process_frame
	var original_target := city.nav_target_pos
	var original_name := city.nav_target_name
	_check(hud._metro_repair_button.is_visible_in_tree() and "30%" in hud._best.text and not city.repair_navigation_active, "Exactly 30% makes repair navigation available without starting it")
	_press(KEY_N)
	_check(not city.route_assist_enabled and hud._map.nav_path.is_empty(), "Standard GPS can be off before the player requests repair guidance")
	_tap(hud._metro_repair_button)
	await process_frame
	_check(_navigation_matches(city, Layout.REPAIR_STATIONS[0]), "Touching Repair GPS sends bus-compatible guidance to Midtown's actual entrance")
	_press(KEY_J)
	await process_frame
	_check(not city.repair_navigation_active and city.nav_target_name == original_name and city.nav_target_pos == original_target
		and not city.route_assist_enabled and hud._map.nav_path.is_empty(), "J cancels the repair override and restores the prior bus stop with GPS still off")
	_press(KEY_N)
	_check(city.route_assist_enabled, "The normal GPS control is available again")


func _verify_driving_and_repair(city: City, site: Dictionary, vehicle: String) -> void:
	var label: String = vehicle + " at " + site.name
	var inspect_lifecycle: bool = vehicle == "city_bus" and site.id == "Midtown"
	var use_gps: bool = vehicle == "city_bus" or (vehicle == "mobile_crane" and site.id == "WestEnd")
	await _position_on_road(site.entrance)
	_damage_at_station(city, site, 0.30 if use_gps else 0.20)
	await process_frame
	var original_target := city.nav_target_pos
	var original_duty := game.duty
	if use_gps:
		_press(KEY_J)
		await process_frame
		_check(_navigation_matches(city, site), label + " GPS uses the nearby station entrance")
	else:
		_check(not game.hud._metro_repair_button.is_visible_in_tree(), label + " can self-repair below 30%")
	var car := game.car
	var damage := car.damage
	var bay := Layout.REPAIR_BAY
	bay.position += site.entrance
	var curve := _approach_curve(site.entrance)
	var start := _point()
	var approach_odometer := game.distance_driven
	if inspect_lifecycle:
		var partial := await _drive(curve, curve.get_closest_offset(site.entrance + Vector2(0.0, 11.0)), false)
		_press(KEY_F)
		_check(partial and car.road_footprint().intersects(bay) and not bay.encloses(car.road_footprint()) and game._repair_remaining == 0.0
			and not game.hud._work_button.is_visible_in_tree(), label + " work key rejects a stopped vehicle partly inside")
	var parked := await _drive(curve, curve.get_baked_length(), false, bay if inspect_lifecycle else Rect2())
	if not _check(parked and bay.encloses(car.road_footprint()) and car.grounded and car.speed_kph < 1.0
		and car.damage == damage and _point().distance_to(start) > 30.0, label + " steers from the roadway to a full stop inside without collision (%s)" % _point()):
		return
	_check(game.hud._work_button.is_visible_in_tree(), label + " presents the work button in the bay")
	_press(KEY_F)
	await _frames(12)
	_check(game._repair_remaining > 0.0 and car.freeze and not game.hud._driving_enabled, label + " F starts a timed repair and disables driving")
	if inspect_lifecycle:
		var signal_post: StaticBody3D = city.actors.signal_root.get_child(0)
		signal_post.apply_crash_impact(20000.0, Vector3.RIGHT, signal_post.global_position + Vector3.UP)
		_press(KEY_P)
		var paused := game._repair_remaining
		await _frames(24)
		_check(not game.running and car.freeze and game._repair_remaining == paused and car.damage == damage, "Pause freezes the repair countdown and damage")
		_press(KEY_ENTER)
		await _frames(12)
		_check(game.running and game._repair_remaining < paused, "Resume continues the same repair")
		_tap(game.hud._work_button)
		_check(game._repair_remaining == 0.0 and car.damage == damage and not car.freeze and game.hud._driving_enabled, "Touching Cancel preserves damage and returns controls")
		_press(KEY_F)
		await _frames(12)
		_check(game._repair_remaining > 0.0 and signal_post.broken, "F starts repairs again while the city's damaged signal stays broken")
	var odometer := game.distance_driven
	var model := car.model
	var pose := car.global_transform
	var elapsed := city.actors.elapsed
	await _frames(185)
	_check(game.car == car and car.model == model and game.track == city and car.damage == 0.0
		and not car._engine_smoke.emitting and car._damage_body.scale.is_equal_approx(car._undamaged_scale), label + " keeps the same vehicle and clears the damage effects")
	_check(is_equal_approx(game.distance_driven, odometer) and car.global_transform.is_equal_approx(pose)
		and city.actors.elapsed > elapsed and not car.freeze and game.hud._driving_enabled, label + " repair preserves odometer, pose and the live city")
	if inspect_lifecycle:
		_check(city.actors.signal_root.get_child(0).broken, "The damaged signal remains broken after repair")
	if vehicle == "city_bus":
		_check(not city.repair_navigation_active and city.nav_target_pos == city.bus_service.next_stop_anchor().pos
			and city.nav_bus_only and game.hud._metro_mode_button.is_visible_in_tree(), label + " completion restores the bus route")
	elif use_gps:
		_check(not city.repair_navigation_active and city.nav_target_pos == original_target
			and game.duty == original_duty and game.hud._work_button.text.begins_with(game.duty.action_label),
			label + " completion restores the work order and its action")
	_press(KEY_F)
	_check(game._repair_remaining == 0.0, label + " F does not repair an undamaged vehicle")
	var left := await _drive(curve, 2.0, true)
	_check(left and car.road_footprint().end.y < site.entrance.y and game.distance_driven > odometer + 30.0
		and car.damage == 0.0, label + " reverses onto the roadway without collision (%s)" % _point())
	if left:
		print("%s drove %.1f m into the bay and %.1f m back to the road" % [label, odometer - approach_odometer, game.distance_driven - odometer])


func _verify_restart(city: City) -> void:
	var site: Dictionary = Layout.REPAIR_STATIONS[0]
	var center: Vector2 = site.entrance + Layout.REPAIR_BAY.get_center()
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3.BACK), Vector3(center.x, 0.76, center.y)))
	await _frames(20)
	_damage_at_station(city, site, 0.4)
	_press(KEY_J)
	_press(KEY_F)
	_check(city.repair_navigation_active and game._repair_remaining > 0.0, "Restart scenario has an active repair and an active GPS override")
	_press(KEY_R)
	await _frames(15)
	_check(game.running and game._repair_remaining == 0.0 and not city.repair_navigation_active
		and game.car.damage == 0.0 and not game.hud._metro_repair_button.is_visible_in_tree()
		and game.duty != null and city.nav_target_pos == Vector2(game.duty.target_position.x, game.duty.target_position.z),
		"Restart clears repair progress and starts a new work order")


func _navigation_matches(city: City, site: Dictionary) -> bool:
	var hud := game.hud
	var path: PackedVector2Array = hud._map.nav_path
	if not (city.repair_navigation_active and city.nav_target_pos == site.entrance and city.nav_target_name == site.name
		and hud._metro_nav_panel.visible and hud._metro_target_label.text.begins_with(site.name)
		and path.size() > 1 and path[-1] == site.entrance and city.guidance._path == path
		and city.guidance._chevrons.visible and city.guidance._destination.position == Vector3(site.entrance.x, 0.0, site.entrance.y)
		and hud._map.poi_markers.size() == 1 and hud._map.poi_markers[0].pos == site.entrance
		and city.nav_bus_only == (city.active_service_mode == "bus") and not hud._metro_mode_button.visible):
		return false
	for edge_id: String in city.active_route.edge_ids:
		if city.nav_bus_only and not Roads.edge_by_id(edge_id).bus_allowed:
			return false
	return true


func _position_on_road(entrance: Vector2) -> void:
	var point := _approach_curve(entrance).get_point_position(0)
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(point.x, 0.76, point.y)))
	await _frames(22)


func _damage_at_station(city: City, site: Dictionary, damage: float) -> void:
	var wall := city.get_node("RepairStations/" + site.id + "/BackWall") as StaticBody3D
	var car := game.car
	var impact_speed := 4.0 + car.mass * 0.0009 + damage * ArcadeCar.CRUSH_SPEED_RANGE
	car.resolve_free_drive_impact(car.mass * impact_speed, wall, Vector3.FORWARD)
	car.damage = damage
	game.hud.set_free_drive_damage(damage)


func _approach_curve(entrance: Vector2) -> Curve2D:
	var curve := Curve2D.new()
	for offset: Vector2 in [Vector2(-29.0, -4.5), Vector2(-12.0, -4.5), Vector2(-7.0, -3.5), Vector2(-3.0, -0.5),
		Vector2(-0.7, 3.5), Vector2(0.0, 8.5), Vector2(0.0, Layout.REPAIR_BAY.get_center().y)]:
		curve.add_point(entrance + offset)
	return curve


func _drive(curve: Curve2D, stop_offset: float, reverse: bool, moving_bay := Rect2()) -> bool:
	var sign := -1.0 if reverse else 1.0
	var braking := false
	var collision := false
	var moving_checked := moving_bay.size == Vector2.ZERO
	var car := game.car
	for frame in 1300:
		var point := _point()
		var offset := curve.get_closest_offset(point)
		var remaining := (stop_offset - offset) * sign
		var aim := curve.sample_baked(clampf(offset + sign * 4.2, 0.0, curve.get_baked_length()), true)
		var forward := Vector2(-car.global_basis.z.x, -car.global_basis.z.z)
		var steering := clampf((forward * sign).angle_to(point.direction_to(aim)) * sign * 3.1, -1.0, 1.0)
		_clear_drive_inputs()
		if absf(steering) > 0.001:
			Input.action_press("steer_right" if steering > 0.0 else "steer_left", absf(steering))
		braking = braking or remaining <= 0.8
		var speed := car.speed_kph / 3.6
		var requested_speed := 4.0 if remaining > 5.0 else 2.4
		if braking:
			Input.action_press("brake")
		elif speed < requested_speed:
			Input.action_press("reverse" if reverse else "accelerate", clampf((requested_speed - speed) * 0.9, 0.01, 1.0))
		elif speed > requested_speed + 0.3:
			Input.action_press("brake", 0.2)
		await process_frame
		collision = collision or car.obstacle_contact
		if not moving_checked and moving_bay.encloses(car.road_footprint()) and car.speed_kph > 1.0:
			_press(KEY_F)
			_check(game._repair_remaining == 0.0 and not game.hud._work_button.is_visible_in_tree(), "F rejects a moving Bus fully inside the painted bay")
			moving_checked = true
		if braking and car.grounded and car.speed_kph < 0.25:
			_clear_drive_inputs()
			await process_frame
			return not collision and moving_checked
	_clear_drive_inputs()
	return false


func _point() -> Vector2:
	return Vector2(game.car.global_position.x, game.car.global_position.z)


func _clear_drive_inputs() -> void:
	for action in ["accelerate", "reverse", "brake", "steer_left", "steer_right"]:
		Input.action_release(action)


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
