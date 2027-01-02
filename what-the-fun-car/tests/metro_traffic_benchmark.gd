extends "res://tests/dispatch_shift_smoke.gd"

const Roads = preload("res://scripts/metro_city_roads.gd")
const Actors = preload("res://scripts/metro_city_actors.gd")
const TOTALS := [77, 116, 154]

var _draw_start: int
var _draw_ms := []


func _run() -> void:
	var storage := DirAccess.create_temp("metro-traffic")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(4)
	game._shift_random.seed = 111
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0].begins_with("--benchmark="):
		await _benchmark(int(args[0].get_slice("=", 1)))
	else:
		await verify_expansion_traffic()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro traffic benchmark: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _distribution(values: Array) -> Dictionary:
	values.sort()
	return {"min": values.front(), "median": values[values.size() / 2],
		"p95": values[ceili(values.size() * 0.95) - 1], "max": values.back()}


func _start_draw() -> void:
	_draw_start = Time.get_ticks_usec()


func _finish_draw() -> void:
	_draw_ms.append((Time.get_ticks_usec() - _draw_start) / 1000.0)


func _benchmark(tier: int) -> void:
	if tier >= 0:
		game._driving_preferences.values[&"metro_traffic"] = tier
	game.hud.selected_free_drive_map = DrivingHud.Destination.METRO_CITY
	game.enter_free_drive()
	var actors: Variant = (game.track as City).actors
	var full := "--full" in OS.get_cmdline_user_args()
	var lod: bool = not full and actors.has_method("refresh_traffic")
	game.car.freeze = true
	game.car.set_physics_process(false)
	game.car.collision_layer = 0
	game.car.collision_mask = 0
	var start := Vector3(-54.5, 0.76, 60)
	game.car.global_transform = Transform3D(Basis.IDENTITY, start)
	if full:
		actors.reset_actors()
		for route: Dictionary in actors.traffic_loops:
			for slot in route.count:
				var driver: Dictionary = route.styles[slot].duplicate()
				var distance: float = (slot + route.phase) * route.spacing
				driver.merge({"loop_id": route.loop_id, "pts": route.pts, "segs": route.segs, "total": route.total,
					"start_dist": distance, "slot": route.base + slot})
				actors._activate(driver, distance, false)
		actors.traffic_center = start
		actors._traffic_timer = -INF
	elif lod:
		actors.refresh_traffic(start)
	await _frames(120)
	RenderingServer.frame_pre_draw.connect(_start_draw)
	RenderingServer.frame_post_draw.connect(_finish_draw)
	var near_crossings := {}
	var pair_checks := []
	var proxy_counts := []
	var speeds := []
	var previous := {}
	var crossings := {}
	var active := []
	var physics_ms := []
	var frame_ms := []
	var drawn := Engine.get_frames_drawn()
	var tick := Time.get_ticks_usec()
	for frame in 3601:
		if frame % 15 == 0:
			var sampled := {}
			for driver: Dictionary in actors.traffic_cars:
				var point := Vector2(driver.pos.x, driver.pos.z)
				var current := ""
				for junction in Roads.signal_intersections():
					if point.distance_squared_to(junction.pos) < 225.0:
						current = junction.id
						break
				speeds.append(driver.speed)
				if previous.has(driver.body) and not current.is_empty() and previous[driver.body] != current:
					crossings[current] = crossings.get(current, 0) + 1
					if game.car.global_position.distance_to(driver.pos) <= 160.0:
						near_crossings[current] = near_crossings.get(current, 0) + 1
				sampled[driver.body] = current
			previous = sampled
		if frame == 3600:
			break
		game.car.global_position = start + Vector3.FORWARD * ((frame + 1) * 0.2)
		if full:
			actors.traffic_center = game.car.global_position
		await physics_frame
		var before := Time.get_ticks_usec()
		await process_frame
		var now := Time.get_ticks_usec()
		physics_ms.append((now - before) / 1000.0)
		frame_ms.append((now - tick) / 1000.0)
		tick = now
		var count: int = actors.traffic_cars.size()
		active.append(count)
		pair_checks.append(actors.ai_pair_checks if tier >= 0 else count * (count - 1))
		proxy_counts.append(actors.proxy_count if tier >= 0 else 0)
	RenderingServer.frame_pre_draw.disconnect(_start_draw)
	RenderingServer.frame_post_draw.disconnect(_finish_draw)
	var expected: int = 42 if tier < 0 else TOTALS[tier]
	_check((active.max() < expected if lod else active.min() == expected and active.max() == expected)
			and (not full or (pair_checks.max() < expected * (expected - 1) and proxy_counts.max() == 0))
			and not near_crossings.is_empty()
			and is_equal_approx(actors.elapsed, 62.0) and game.running, "One minute of uninterrupted driving with signal crossings")
	if DisplayServer.get_name() != "headless":
		_check(Engine.get_frames_drawn() - drawn == 3600 and _draw_ms.size() == 3600, "All desktop draws recorded")
	print("METRO_TRIAL ", JSON.stringify({
		"tier": tier, "lod": lod, "valid": failures == 0, "window": [root.size.x, root.size.y],
		"near_entries": near_crossings, "driver_speed_m_s": _distribution(speeds),
		"draw_ms": _distribution(_draw_ms) if not _draw_ms.is_empty() else {},
		"pair_checks": _distribution(pair_checks), "proxies": _distribution(proxy_counts), "godot": Engine.get_version_info().string, "display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(),
		"rendered_frames": Engine.get_frames_drawn() - drawn, "physics_hz": Engine.physics_ticks_per_second,
		"traffic_seed": 51923, "pedestrian_seed": 77341, "shift_seed": 111, "graphics_quality": game._driving_preferences.values[&"graphics_quality"],
		"active_ai": _distribution(active), "physics_ms": _distribution(physics_ms), "frame_interval_ms": _distribution(frame_ms),
		"junction_entries_per_minute": crossings, "elapsed": actors.elapsed,
	}))


func verify_expansion_traffic() -> void:
	var preferences := game._driving_preferences.values
	var density := preferences[&"metro_traffic"]
	var rules := preferences[&"metro_rules"]
	preferences[&"metro_traffic"] = DrivingPreferences.TrafficDensity.LOW
	preferences[&"metro_rules"] = 0
	game._cycle_vehicle(-game.vehicle_index)
	await _verify_traffic()
	var actors := (game.track as City).actors
	_check(game.metro_rules_active, "Rules switch on at restart")
	preferences[&"metro_rules"] = 0
	preferences[&"metro_traffic"] = DrivingPreferences.TrafficDensity.HIGH
	game.set_process(true)
	game.set_physics_process(true)
	game.restart_run()
	await _frames(4)
	_check(not game.metro_rules_active and actors.equivalent_count == 154 and actors.active_ai_count > 0
			and actors.traffic_root.get_child_count() == actors.active_ai_count + actors.pool_size,
			"Restart with rules off releases crash bodies and starts one High fleet")
	await _drive_skyline(actors)
	await _start_metro_drive("mail_van")
	actors = (game.track as City).actors
	var nodes := actors.traffic_root.get_children()
	_check(game.duty is RacingGame.MetroMailDuty and actors.equivalent_count == 154
			and get_nodes_in_group(&"metro_city_traffic").size() == actors.active_ai_count and not nodes.is_empty(),
			"Switching from Free Drive to mail keeps exactly one High fleet")
	game.toggle_pause()
	_tap(game.hud._pause_garage)
	await _frames(3)
	_check(not game._started and game.duty == null and get_nodes_in_group(&"metro_city_traffic").is_empty()
			and actors.traffic_root.get_child_count() == 0 and nodes.all(func(body: Variant) -> bool: return not is_instance_valid(body)),
			"Returning to the Garage releases the duty, fleet and dormant bodies")
	await _metro_touchdown()
	preferences[&"metro_traffic"] = density
	preferences[&"metro_rules"] = rules


func _verify_traffic() -> void:
	_single_view_handoff()
	game.hud.selected_free_drive_map = DrivingHud.Destination.METRO_CITY
	game.enter_free_drive()
	var city := game.track as City
	var actors := city.actors
	var core := Vector3(0, 0.76, -130)
	game.car.reset_to(Transform3D(Basis.IDENTITY, core))
	actors.refresh_traffic(core)
	await _frames(12)
	game.toggle_pause()
	var clock := actors.elapsed
	var positions := actors.traffic_cars.map(func(car: Dictionary) -> Vector3: return car.pos)
	var visuals := actors._proxies.map(func(car: Dictionary) -> Vector3: return car.pose.origin)
	await _frames(35)
	_check(not positions.is_empty() and actors.elapsed == clock
			and actors.traffic_cars.map(func(car: Dictionary) -> Vector3: return car.pos) == positions
			and actors._proxies.map(func(car: Dictionary) -> Vector3: return car.pose.origin) == visuals,
			"Pause freezes traffic time, drivers and distant movement")
	game.toggle_pause()
	await _frames(12)
	_check(actors.elapsed > clock, "Resume advances the same clock")
	game.set_process(false)
	game.set_physics_process(false)
	game.car.freeze = true
	_verify_routes(actors)
	await _boundary_and_reuse(actors)
	_verify_frustum(actors)
	_long_approach(actors)
	_crossing_at_boundary(actors)
	_deferred_entry(city)
	_behind_camera(actors)
	_rider_and_flight(actors)
	_wreck_on_transfer(actors)
	_compact_loop(actors)
	_open_sightline(actors)
	_passing_pickup(actors, false)
	_passing_pickup(actors, true)
	_waiting_west_queue(actors, false)
	_waiting_west_queue(actors, true)
	_distant_pickup(actors)
	_departing_proxy(actors)
	_upstream_proxy(actors)
	_overlapping_pickup(actors, false)
	_overlapping_pickup(actors, true)
	_shared_lane(actors)
	_south_approach(actors)
	_occluded_approach(actors)
	if DisplayServer.get_name() != "headless":
		await _render_horizon(actors)
	for tier in 3:
		actors.configure_traffic(tier)
		_stationary(actors)
	game._driving_preferences.values[&"metro_rules"] = 1
	game.restart_run()
	_overlapping_pickup(actors, false, true)


func _verify_routes(actors: Actors) -> void:
	var phases := [0.37, 0.70, 0.31, 0.53, 0.69, 0.35, 0.48, 0.60, 0.61, 0.5, 0.5, 0.5, 0.5]
	var specs := Actors.Layout.traffic_loops()
	for tier in 3:
		actors.configure_traffic(tier)
		actors.reset_actors()
		_check(actors.traffic_loops.size() == 13 and actors.equivalent_count == TOTALS[tier]
				and actors.traffic_root.get_child_count() == 0, "Tier %d starts with virtual loops and no forced fleet" % tier)
		for i in specs.size():
			var route := actors.traffic_loops[i]
			var spec := specs[i]
			var length := 0.0
			for j in spec.points.size():
				length += spec.points[j].distance_to(spec.points[(j + 1) % spec.points.size()])
			_check(route.pts == spec.points and route.phase == phases[i] and route.count == spec.counts[tier]
					and is_equal_approx(route.spacing * spec.counts[tier], length), "%s follows the ordered lane with scheduled headway" % spec.id)
		actors.refresh_traffic(Vector3(0, 0.76, -150))
		actors.step_city(1.0 / 60.0, Vector3(0, 0.76, -150))
		var n := actors.active_ai_count
		_check(n > 1 and n < TOTALS[tier] and actors.traffic_steps == n and actors.ai_pair_checks <= n * (n - 1)
				and get_nodes_in_group(&"metro_city_traffic").size() == n, "Only nearby drivers update, compare and collide at tier %d" % tier)
		_district_access(actors, tier)
		if tier == DrivingPreferences.TrafficDensity.HIGH:
			_skyline_layers_and_tow(actors)
	actors.configure_traffic(0)


func _district_access(actors: Actors, tier: int) -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = game.car._road_hull.shape
	query.exclude = [game.car.get_rid()]
	var space := game.get_world_3d().direct_space_state
	var seen := {}
	for id: String in ["Midtown", "WestEnd", "east_shore_repair", "northgate_police", "southbank_transfer",
			"north_heights_transit", "foundry_row_transit", "quayside_er", "south_gardens_repair"]:
		var site := City.Facilities.by_id(id)
		var bay: Vector3 = site.bay_pose.origin + Vector3.UP * 0.76
		var curb := Vector3(site.entrance.x, bay.y, site.entrance.y)
		actors.refresh_traffic(bay)
		var moving := false
		for step in 540:
			actors.step_city(1.0 / 15.0, bay)
			for driver in actors.traffic_cars:
				var pos: Vector3 = driver.body.position
				if pos.distance_to(curb) < 45.0 and Roads.district_at(Vector2(pos.x, pos.z)) == site.district \
						and driver.speed > 1.0 and driver.body.visible and not driver.body.damage.collider.disabled:
					moving = true
					seen[site.district] = true
					break
			if moving:
				break
		_check(moving, "Tier %d has moving, solid traffic at %s" % [tier, id])
		for origin: Vector3 in [curb, bay]:
			query.transform = Transform3D(site.pose.basis, origin) * game.car._road_hull.transform
			query.motion = (bay if origin == curb else curb) - origin
			_check(space.intersect_shape(query, 1).is_empty() and space.cast_motion(query)[0] == 1.0,
					"Tier %d at %s clears the player hull from %s" % [tier, id, origin])
	_check(seen.size() == 9, "Inner city and eight outer districts have traffic at tier %d" % tier)
	print("Tier ", tier, " traffic and facility access ", seen.keys())


func _skyline_layers_and_tow(actors: Actors) -> void:
	var crest := Vector3(-35, 12.76, Roads.SKYLINE_Z + 4.5)
	for layer: float in [0.76, 12.76]:
		actors.reset_actors()
		var focus := Vector3(crest.x, layer, crest.z)
		actors.refresh_traffic(focus)
		var approaching := actors.traffic_cars.filter(func(driver: Dictionary) -> bool:
			return driver.loop_id == "north" and driver.pos.x < crest.x and driver.forward.x > 0.95)
		if not _check(not approaching.is_empty(), "A High driver approaches the Skyline crest"):
			return
		var driver: Dictionary = approaching.front()
		for tick in 900:
			actors.step_city(1.0 / 60.0, focus)
			if driver.pos.x > crest.x + 6.0 or driver.speed == 0.0:
				break
		if layer < 1.0:
			_check(driver.pos.x > crest.x + 6.0 and driver.pos.y > 11.9 and not driver.braking,
					"High traffic passes the player below the deck without braking")
			continue
		_check(driver.speed < 0.1 and driver.brake_lights.visible and driver.pos.x < crest.x - driver.half_len,
				"The same approach stops behind a player on the deck at %s, %.3f m/s" % [driver.pos, driver.speed])
		var casualty: Actors.TrafficCar = driver.body
		actors.hold_for_crash(casualty)
		actors.take_for_towing(casualty)
		actors.step_city(0.2, City.CityLayout.SPAWN)
		actors.step_city(0.2, focus)
		_check(is_instance_valid(casualty) and casualty.damage.collider.disabled and not actors.traffic_cars.has(driver)
				and _by_slot(actors.traffic_cars, driver.slot).is_empty(), "Leaving and returning during a tow preserves the disabled target")
		actors.release_crash([casualty])
		actors.refresh_traffic(City.CityLayout.SPAWN)
		actors.refresh_traffic(focus)
		_check(not is_instance_valid(casualty) and _by_slot(actors.traffic_cars, driver.slot).is_empty()
				and _by_slot(actors._proxies, driver.slot).is_empty(), "Returning after clearance cannot revive the towed car")


func _drive_skyline(actors: Actors) -> void:
	const Driver = preload("res://tools/road_input.gd")
	var car := game.car
	var start := Vector3(0.0, 12.76, Roads.SKYLINE_Z - 4.5)
	car.reset_to(Transform3D(Basis.looking_at(Vector3.LEFT), start))
	actors.refresh_traffic(start)
	await _frames(12)
	var opposing := actors.traffic_cars.filter(func(driver: Dictionary) -> bool:
		return driver.loop_id == "north" and driver.pos.x < car.position.x and driver.forward.x > 0.95)
	if not _check(not opposing.is_empty(), "High Skyline has oncoming cars"):
		return
	var oncoming: Dictionary = opposing.back()
	Input.action_press(Driver.cruise_action(car))
	for frame in 540:
		await process_frame
		if oncoming.pos.x > car.position.x + 6.0:
			break
	Driver.release()
	_check(car.position.x < start.x - 1.0 and oncoming.pos.x > car.position.x + 6.0 and oncoming.speed > 1.0
			and car.damage == 0.0 and car.grounded and not car.obstacle_contact, "Oncoming High traffic passes a moving car on Skyline")
	Input.action_press("brake")
	await _frames(50)
	Input.action_release("brake")
	var before := car.position
	var other: Actors.TrafficCar = oncoming.body
	var continuous := true
	Input.action_press("steer_left")
	for frame in 360:
		var previous := other.position
		Input.action_press("accelerate", clampf(3.5 - car.speed_kph / 3.6, 0, 1))
		await process_frame
		continuous = continuous and other.visible and not other.damage.collider.disabled and other.position.distance_to(previous) < 0.3
		if -car.basis.z.x > 0.98:
			break
	Driver.release()
	_check(continuous and -car.basis.z.x > 0.98 and car.position.z > before.z + 6.0 and car.grounded and car.damage == 0.0,
			"Turning back across the deck keeps the passing car moving and collidable at %s" % car.position)
	var site := City.Facilities.by_id("north_heights_transit")
	var curve := Curve2D.new()
	for local: Vector2 in [Vector2(21, 4.5), Vector2(12, 4.5), Vector2(7, 3.5), Vector2(3, 0.5), Vector2(0.7, -3.5), Vector2(0, -8.5)]:
		var point: Vector3 = site.pose.basis * Vector3(local.x, 0, local.y)
		curve.add_point(site.entrance + Vector2(point.x, point.z))
	var target: Vector3 = site.bay_pose.origin
	curve.add_point(Vector2(target.x, target.z))
	var entry := curve.get_point_position(0)
	car.reset_to(Transform3D(Basis.looking_at(-site.pose.basis.x), Vector3(entry.x, 0.76, entry.y)))
	actors.refresh_traffic(car.position)
	await _frames(15)
	var passed := false
	for reverse: bool in [false, true]:
		var gear := -1.0 if reverse else 1.0
		if reverse:
			game.switch_view()
		for frame in 1000:
			var point := Vector2(car.position.x, car.position.z)
			var offset := curve.get_closest_offset(point)
			var aim := curve.sample_baked(clampf(offset + gear * 4.2, 0, curve.get_baked_length()), true)
			var heading := -Vector2(car.basis.z.x, car.basis.z.z)
			var steer := clampf((heading * gear).angle_to(point.direction_to(aim)) * gear * 3.1, -1, 1)
			var remaining := offset - 2.0 if reverse else curve.get_baked_length() - offset
			var speed := car.speed_kph / 3.6
			var limit := 4.0 if remaining > 5.0 else 2.4
			Driver.release()
			Input.action_press("steer_right" if steer > 0.0 else "steer_left", absf(steer))
			if remaining <= 0.8:
				Input.action_press("brake")
			elif speed < limit:
				Input.action_press("reverse" if reverse else "accelerate", clampf((limit - speed) * 0.9, 0.01, 1.0))
			elif speed > limit + 0.3:
				Input.action_press("brake", 0.2)
			await process_frame
			for driver in actors.traffic_cars:
				if driver.loop_id == "north" and driver.pos.distance_to(target) < 36.0 and driver.speed > 2.0:
					passed = true
			if remaining <= 0.8 and car.speed_kph < 0.25:
				break
		Driver.release()
		var parked: Vector3 = site.pose.inverse() * car.global_position
		_check(car.damage == 0.0 and car.grounded and car.speed_kph < 0.5 and (
				(parked.z > site.apron.end.y and game.camera_mode == 0 and not car.visible) if reverse
				else (site.bay.has_point(Vector2(parked.x, parked.z)) and car.basis.z.dot(site.pose.basis.z) > 0.97)),
				"High Skyline station %s without impact at %s" % ["first-person reverse exit" if reverse else "turn-in", parked])
	game.switch_view()
	_check(passed, "Through traffic continues during the station maneuver")


func _metro_touchdown() -> void:
	game._cycle_vehicle(-game.vehicle_index)
	_tap(game.hud._fly_button)
	var page := game.hud._pages["flight_select"]
	_tap(page.get_node("FlightMapMetroCity"))
	_tap(page.get_node("VehicleFlight"))
	var flight := game.flight
	if not _check(flight != null and flight.world is City and flight.camera.is_current(), "Garage launches Metro vehicle flight"):
		return
	var actors := (flight.world as City).actors
	flight.plane.global_position = Vector3(60, 300, 205)
	await _frames(30)
	_check(flight.plane.position.z < 190.0 and actors.active_ai_count == 0 and get_nodes_in_group(&"metro_city_traffic").is_empty(),
			"High flyover retires street AI while the plane advances")
	flight.plane.global_position = Vector3(60, 3.7, 156)
	await _frames(3)
	_check(flight.can_land(), "A clear Metro approach offers landing")
	_tap(game.hud._flight_action)
	for frame in 260:
		if flight.uses_road_controls() or flight.crashed:
			break
		await physics_frame
	await _frames(8)
	_check(flight.phase == RacingGame.Flight.Phase.DRIVING and game.car.grounded and game.car.damage == 0.0
			and actors.active_ai_count > 0 and actors.traffic_center.distance_to(game.car.global_position) < 15.0
			and actors.traffic_cars.all(func(driver: Dictionary) -> bool: return driver.body.visible and not driver.body.damage.collider.disabled),
			"Touchdown restores nearby collidable traffic around the grounded vehicle")
	game.toggle_pause()
	_tap(game.hud._pages["flight_pause"].get_node("Garage"))
	await _frames(3)
	_check(game.flight == null and game.camera.is_current() and not is_instance_valid(actors)
			and get_nodes_in_group(&"metro_city_traffic").is_empty(), "Flight Garage restores one camera and releases the flight fleet")


func _by_slot(fleet: Array[Dictionary], slot: int) -> Dictionary:
	for entry in fleet:
		if entry.slot == slot:
			return entry
	return {}


func _north_slot(actors: Actors) -> int:
	for route in actors.traffic_loops:
		if route.loop_id == "north":
			return route.base + 1
	return -1


func _boundary_and_reuse(actors: Actors) -> void:
	actors.reset_actors()
	var point := Vector3(-181.589, 4.957, -1065.5)
	var slot := _north_slot(actors)
	game.camera.global_position = point + Vector3.BACK * 80.0
	game.camera.look_at(game.camera.global_position + Vector3.BACK)
	var focus := point + Vector3.UP * 230.0
	actors.refresh_traffic(focus)
	var states := [not _by_slot(actors.traffic_cars, slot).is_empty()]
	for height: float in [180.0, 150.0]:
		focus = point + Vector3.UP * height
		for frame in 11:
			actors.step_city(1.0 / 60.0, focus)
		_check(_by_slot(actors.traffic_cars, slot).is_empty(), "The scheduler waits a full 0.2 s before admission")
		actors.step_city(1.0 / 60.0, focus)
		states.append(not _by_slot(actors.traffic_cars, slot).is_empty())
	var driver := _by_slot(actors.traffic_cars, slot)
	if not _check(not driver.is_empty(), "The seeded uphill taxi arrives at 150 m"):
		return
	var body: Actors.TrafficCar = driver.body
	_check(driver.kind == 1 and absf(driver.pos.x - (point.x + 0.4 * 12.0)) < 0.3 and driver.forward.x > 0.99,
			"Arrival uses the city clock and the original north-loop direction and phase")
	for height: float in [180, 159, 161, 180]:
		actors.step_city(0.2, point + Vector3.UP * height)
		_check(_by_slot(actors.traffic_cars, slot).get("body") == body, "The buffer retains the same driver at %d m" % height)
	states.append(actors.traffic_cars.has(driver))
	body.apply_crash_impact(5500.0, Vector3.LEFT, body.position)
	driver.brake_lights.show()
	driver.wheels[0].rotation.y = 0.3
	_check(body.damage.damage_ratio > 0 and driver.hold > 0.0 and body.damage.smoke.emitting, "A real dent and smoke precede recycling")
	actors.step_city(0.2, point + Vector3.UP * 230.0)
	states.append(not _by_slot(actors.traffic_cars, slot).is_empty())
	_check(states == [false, false, true, true, false], "230, 180, 150, 180, 230 m states %s" % [states])
	await _frames(2)
	_check(not body.visible and body.damage.collider.disabled and body.collision_layer == 0 and body.collision_mask == 0
			and actors.pool_size == 1 and actors.traffic_steps == 0 and actors.ai_pair_checks == 0, "A sleeping driver has no physical or AI work")
	for cycle in 5:
		actors.refresh_traffic(point + Vector3.UP * 150.0)
		var live := _by_slot(actors.traffic_cars, slot)
		_check(live.get("body") == body and body.damage.damage_ratio == 0 and not body.damage.smoke.emitting
				and not body.damage.smoke.visible and not live.brake_lights.visible and live.hold == 0 and live.wheel_angle == 0
				and is_zero_approx(live.wheels[0].rotation.y) and not body.damage.collider.disabled and body.visible,
				"Re-entry %d reuses one clean, collidable body" % cycle)
		actors.refresh_traffic(point + Vector3.UP * 230.0)
	_check(actors.pool_size == 1 and actors.traffic_root.get_child_count() == 1, "Boundary cycling never grows a spare fleet")


func _verify_frustum(actors: Actors) -> void:
	game.camera.global_transform = Transform3D.IDENTITY
	game.camera.fov = 62.0
	var edge := game.camera.project_position(Vector2(-1, root.size.y * 0.5), 70.0)
	var planes: Array[Array] = [game.camera.get_frustum()]
	_check(not game.camera.is_position_in_frustum(edge) and actors._in_view(planes, Transform3D(Basis.IDENTITY, edge), 5)
			and not actors._in_view(planes, Transform3D(Basis.IDENTITY, edge + Vector3.LEFT * 10.0), 5),
			"A bus straddling a side plane is visible even with its center outside")
	_check(actors._in_view(planes, Transform3D(Basis.IDENTITY, Vector3.FORWARD * 80.0), 0)
			and not actors._in_view(planes, Transform3D(Basis.IDENTITY, Vector3.BACK * 80.0), 0),
			"The camera sees the forward box on the same frame")


func _long_approach(actors: Actors) -> void:
	actors.reset_actors()
	var slot := _north_slot(actors)
	var focus := Vector3(70, 10, -1075)
	game.camera.global_position = focus + Vector3.UP * 6.0
	game.camera.look_at(Vector3(-140, 10, -1065.5))
	actors.refresh_traffic(focus)
	var proxy := _by_slot(actors._proxies, slot)
	if not _check(not proxy.is_empty() and _by_slot(actors.traffic_cars, slot).is_empty(), "A visible 252 m approach starts visual-only"):
		return
	var paint: StandardMaterial3D = proxy.paint
	var kind: int = proxy.kind
	var last: Vector3 = actors.to_global(proxy.pose.origin)
	var batch := actors._proxy_batch(kind, proxy.horizon)
	var color_ok := DisplayServer.get_name() == "headless" or batch.paint.multimesh.get_instance_color(proxy.batch_index).to_rgba32() == paint.albedo_color.to_rgba32()
	_check(actors._proxy_root.find_children("*", "CollisionObject3D", true, false).is_empty()
			and batch.entries[proxy.batch_index] == proxy and color_ok,
			"The painted proxy has no driver or collision object")
	var smooth := true
	for frame in 900:
		actors.step_city(1.0 / 60.0, focus)
		var current := _by_slot(actors._proxies, slot)
		if current.is_empty():
			break
		var pos := actors.to_global(current.pose.origin)
		smooth = smooth and pos.x > last.x and pos.distance_to(last) < 0.3 and absf(pos.y - Roads.ground_height(Vector2(pos.x, pos.z))) < 0.08
		last = pos
	var driver := _by_slot(actors.traffic_cars, slot)
	if not _check(smooth and not driver.is_empty() and driver.pos.distance_to(last) < 0.3
			and driver.kind == kind and driver.body.damage.paint == paint and not driver.body.damage.collider.disabled
			and driver.pos.distance_to(focus) <= 160.0, "Uphill proxy becomes the same moving car in place at near range"):
		return
	var outgoing: Vector3 = driver.pos
	var away := outgoing + Vector3.LEFT * 225.0
	actors.refresh_traffic(away)
	var outbound := _by_slot(actors._proxies, slot)
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 1.4, 3)
	query.shape = shape
	query.transform.origin = outgoing + Vector3.UP
	var contacts := game.get_world_3d().direct_space_state.intersect_shape(query)
	if not _check(not outbound.is_empty() and outbound.pose.origin.distance_to(outgoing) < 0.01
			and outbound.kind == kind and outbound.paint == paint and not actors.traffic_cars.has(driver)
			and not contacts.any(func(hit: Dictionary) -> bool: return hit.collider is Actors.TrafficCar),
			"Visible departures keep the same model and pose with the old collider disabled"):
		return
	actors.step_city(0.2, away)
	var moved := _by_slot(actors._proxies, slot)
	_check(not moved.is_empty() and moved.pose.origin.x > outgoing.x + 1.0, "An outgoing visual keeps moving past 220 m")
	game.camera.look_at(game.camera.position + Vector3.RIGHT)
	actors.step_city(0.2, away)
	_check(_by_slot(actors._proxies, slot).is_empty(), "Turning away retires the distant visual")


func _crossing_at_boundary(actors: Actors) -> void:
	actors.reset_actors()
	var focus := Vector3(-220, 0.76, -665)
	game.camera.position = focus + Vector3.UP * 3.0
	game.camera.look_at(Vector3(16, 0.0, -655.5))
	actors.refresh_traffic(focus)
	var slot := _north_slot(actors) + 5
	var proxy := _by_slot(actors._proxies, slot)
	if not _check(not proxy.is_empty(), "Northgate approach begins as a visible car beyond the junction"):
		return
	var crossed := false
	for tick in 200:
		actors.step_city(1.0 / 15.0, focus)
		var current := _by_slot(actors._proxies, slot)
		if current.is_empty():
			break
		if absf(current.pose.origin.x + 60) < 2.0:
			crossed = true
	var driver := _by_slot(actors.traffic_cars, slot)
	_check(crossed and not driver.is_empty() and driver.pos.x < -74.0 and driver.pos.distance_to(focus) > 135.0,
			"An approach crossing 160 m at a junction continues through and hands over clear of the crossing")


func _deferred_entry(city: City) -> void:
	var actors := city.actors
	actors.reset_actors()
	var slot := _north_slot(actors)
	var focus := Vector3(-180, 0.76, -930)
	var bay := Rect2(-195, -1074, 60, 17)
	city.set_activity_destination(bay.get_center(), "Work", Color.WHITE, [], bay, 6.0)
	game.camera.global_position = focus
	game.camera.look_at(focus + Vector3.BACK)
	actors.refresh_traffic(focus)
	for tick in 6:
		actors.step_city(0.2, focus)
	_check(_by_slot(actors.traffic_cars, slot).is_empty(), "An occupied work bay defers the approaching slot")
	city.clear_activity_destination()
	game.camera.look_at(Vector3(-155, 6, -1065))
	actors.step_city(0.2, focus)
	_check(_by_slot(actors.traffic_cars, slot).is_empty(), "No vehicle pops in when the site clears in view")
	game.camera.look_at(focus + Vector3.BACK)
	actors.step_city(0.2, focus)
	var driver := _by_slot(actors.traffic_cars, slot)
	if not _check(not driver.is_empty() and driver.pos.distance_to(focus) >= 100.0 and driver.pos.distance_to(focus) <= 160.0,
			"The next clear, hidden opportunity admits the waiting driver in the preferred band"):
		return
	var pose: Transform3D = driver.body.transform
	var tail := pose.translated_local(Vector3.BACK * 12.0)
	var front := pose.translated_local(Vector3.FORWARD * 12.0)
	_check(not actors._spawn_clear(tail, 5, focus) and not actors._spawn_clear(front, 0, focus),
			"Both ends of a queue have room to brake")
	actors.hold_for_crash(driver.body)
	_check(not actors._spawn_clear(pose, 0, focus), "Crash closures keep new cars out")
	actors.take_for_towing(driver.body)
	actors.release_crash([driver.body])
	actors.refresh_traffic(focus)
	_check(_by_slot(actors.traffic_cars, slot).is_empty() and _by_slot(actors._proxies, slot).is_empty()
			and actors._spawn_clear(pose, 0, focus) and not actors._spawn_clear(pose, 0, pose.origin + Vector3.UP),
			"A cleared tow stays gone even on an immediate return, and the player still reserves space")
	var intersection := Roads.signal_intersections()[0]
	for point: Vector2 in [intersection.pos, intersection.approaches[0].cross_pos]:
		_check(not actors._spawn_clear(Transform3D(Basis.IDENTITY, Vector3(point.x, 0, point.y)), 0, focus),
				"Junctions and crosswalks cannot admit a new vehicle")


func _behind_camera(actors: Actors) -> void:
	actors.reset_actors()
	var focus := Vector3(-80, 0.76, -130)
	game.camera.global_position = focus
	game.camera.look_at(focus + Vector3.BACK)
	actors.refresh_traffic(focus)
	var taxi: Dictionary
	for driver in actors.traffic_cars:
		if driver.loop_id == "financial" and driver.kind == 1:
			taxi = driver
	if not _check(not taxi.is_empty() and not game.camera.is_position_in_frustum(taxi.pos), "A real financial taxi starts behind the camera"):
		return
	var start: Vector3 = taxi.pos
	for frame in 636:
		actors.step_city(1.0 / 60.0, focus)
		if taxi.speed == 0:
			break
	_check(taxi.pos.z < start.z - 10.0 and taxi.pos.z > -235 and taxi.speed < 0.15 and taxi.brake_lights.visible
			and actors.signal_state(1, 0) == Actors.SignalColor.RED, "The unseen taxi drives and stops before the red signal")
	var pedestrian: Dictionary
	for ped in actors.pedestrians:
		if ped.kind == "crosswalk" and ped.signal_id == "fin_w_n" and ped.walk_axis == 1:
			pedestrian = ped
			break
	if not _check(not pedestrian.is_empty(), "Financial crossing has a pedestrian"):
		return
	actors.elapsed = 12.0
	var crossing: Vector3 = taxi.pos + taxi.forward * 7.0
	pedestrian.node.position = crossing
	actors._update_traffic(0.1, focus)
	_check(taxi.speed == 0 and taxi.braking, "A pedestrian holds the unseen taxi through green")
	pedestrian.node.position += Vector3.RIGHT * 20.0
	actors._update_traffic(0.1, focus)
	_check(taxi.speed > 0 and not taxi.braking, "The unseen taxi proceeds when the pedestrian clears")


func _rider_and_flight(actors: Actors) -> void:
	actors.reset_actors()
	var scooter := Node3D.new()
	game.add_child(scooter)
	scooter.position = Vector3(-75, 12.76, -1074)
	actors.set_traffic_focus(scooter)
	var driver := _by_slot(actors.traffic_cars, _north_slot(actors))
	if not _check(not driver.is_empty(), "The parked scooter has a nearby moving car"):
		scooter.free()
		return
	var original: Actors.TrafficCar = driver.body
	for i in 20:
		game.camera.global_position = scooter.position + Vector3.RIGHT * i * 22.0
		game.camera.look_at(game.camera.global_position + (Vector3.RIGHT if i % 2 == 0 else Vector3.LEFT))
		actors.step_city(0.2, game.camera.global_position)
	_check(actors.traffic_center == scooter.position and actors.traffic_cars.has(driver) and driver.body == original
			and not original.damage.collider.disabled, "A walking camera never pulls traffic off the parked scooter")
	actors.set_traffic_focus(null)
	_check(actors.traffic_center == game.camera.global_position and not actors.traffic_cars.has(driver), "Releasing focus reconciles the current vehicle immediately")
	var landing := Vector3(-70, 12.76, -1074)
	actors.refresh_traffic(landing)
	var near := _by_slot(actors.traffic_cars, _north_slot(actors))
	if not _check(not near.is_empty(), "Traffic is present on returning to the vehicle"):
		scooter.free()
		return
	game.car.reset_to(Transform3D(Basis(Vector3.UP, -PI / 2.0), landing))
	for mode in [0, 1]:
		game.camera_mode = mode
		game._update_camera(1.0)
		for tick in 8:
			actors.step_city(0.2, landing + Vector3.LEFT * tick)
		_check(actors.traffic_cars.has(near) and near.body.visible and not near.body.damage.collider.disabled,
				"Reversing in camera mode %d keeps the same live car" % mode)
	actors.step_city(0.2, landing + Vector3.UP * 300.0)
	_check(actors.active_ai_count == 0 and actors.traffic_root.get_children().all(func(body: Node) -> bool:
		return body.damage.collider.disabled and not body.visible), "High flight leaves no hidden traffic colliders")
	actors.step_city(0.2, landing)
	_check(actors.active_ai_count > 0 and actors.traffic_cars.all(func(car: Dictionary) -> bool:
		return car.body.visible and not car.body.damage.collider.disabled and car.pos.distance_to(landing) <= 161.0),
		"Landing restores only visible nearby physical cars")
	scooter.free()


func _wreck_on_transfer(actors: Actors) -> void:
	actors.reset_actors()
	var focus := Vector3(-70.0, 12.76, -1074.5)
	actors.refresh_traffic(focus)
	var driver := _by_slot(actors.traffic_cars, _north_slot(actors))
	if not _check(not driver.is_empty(), "A north-loop taxi is available for an immediate wreck transfer"):
		return
	var body: Actors.TrafficCar = driver.body
	var site := body.position
	body.apply_crash_impact(body.damage.wreck_strength, Vector3.RIGHT, site)
	actors.refresh_traffic(focus + Vector3.UP * 280.0)
	actors.refresh_traffic(focus)
	_check(body.damage.wrecked and body.visible and body.position == site and not body.is_in_group(&"metro_city_traffic")
			and not actors.traffic_cars.any(func(car: Dictionary) -> bool: return car.body == body),
			"A transfer during the impact frame cannot return a wreck to the pool")


func _compact_loop(actors: Actors) -> void:
	actors.reset_actors()
	var center := Vector3(-180, 0.76, -40)
	game.camera.position = center
	game.camera.look_at(center + Vector3.UP, Vector3.RIGHT)
	actors.refresh_traffic(center)
	var civic := actors.traffic_cars.filter(func(driver: Dictionary) -> bool: return driver.loop_id == "civic")
	if not _check(not civic.is_empty(), "Civic Circle starts with a nearby driver"):
		return
	var car: Dictionary = civic.front()
	var target: Actors.TrafficCar = car.body
	actors.hold_for_crash(target)
	actors.take_for_towing(target)
	actors.release_crash([target])
	var replacement: Dictionary
	for tick in 600:
		actors.step_city(0.2, center)
		replacement = _by_slot(actors.traffic_cars, car.slot)
		if not replacement.is_empty():
			break
	_check(not replacement.is_empty() and not is_instance_valid(target) and replacement.speed > 0.0
			and replacement.pos.distance_to(center) < 100.0 and actors.elapsed >= 18.0,
			"The compact loop replenishes after a tow without moving the player or reusing the wreck")


func _single_view_handoff() -> void:
	game.hud.set_remote_display(true)
	game.hud.set_vr_subject(RacingGame.VrBleProtocol.CAR_SUBJECT)
	game._vr_vehicle = RacingGame.VEHICLE_IDS.find("family_sedan")
	game._start_vr()
	var viewport := game.get_node("RemoteView/FollowView") as SubViewport
	var follow := viewport.get_camera_3d()
	var actors := (game.track as City).actors
	var focus := Vector3(-925, 0.76, -239.5)
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3.RIGHT), focus))
	game._update_vr_pose()
	game.camera.position = focus
	game.camera.look_at(focus + Vector3.LEFT)
	actors.reset_actors()
	actors.refresh_traffic(focus)
	var proxy := _by_slot(actors._proxies, 76)
	if _check(root.disable_3d and follow.name == "FollowCamera" and not proxy.is_empty()
			and follow.is_position_in_frustum(proxy.pose.origin) and not game.camera.is_position_in_frustum(proxy.pose.origin),
			"Single View shows a westbound approach outside the root camera"):
		var start: Vector3 = proxy.pose.origin
		actors.step_city(0.2, focus)
		var moved := _by_slot(actors._proxies, 76)
		_check(not moved.is_empty() and moved.pose.origin.x < start.x and follow.is_position_in_frustum(moved.pose.origin),
				"The displayed approach keeps moving on the first 0.2 s tick")
		actors.step_city(0.2, focus)
		var driver := _by_slot(actors.traffic_cars, 76)
		_check(not driver.is_empty() and _by_slot(actors._proxies, 76).is_empty() and driver.pos.distance_to(start) < 6.0
				and driver.body.visible and not driver.body.damage.collider.disabled and follow.is_position_in_frustum(driver.pos),
				"Single View hands the westbound car to physics without a missing frame")
	game._leave_vr()
	game.hud.set_remote_display(false)


func _open_sightline(actors: Actors) -> void:
	actors.reset_actors()
	var focus := Vector3(-373, 0.76, 645.5)
	game.camera.position = focus + Vector3.UP * 4
	game.camera.look_at(game.camera.position + Vector3.LEFT)
	actors.refresh_traffic(focus)
	actors.step_city(0.2, focus)
	game.camera.look_at(Vector3(-40, 0.8, 645.5))
	var sight := PhysicsRayQueryParameters3D.create(game.camera.position, Vector3(-40, 0.8, 645.5))
	_check(game.camera.far >= 1450.0 and game.camera.is_position_in_frustum(sight.to)
			and game.get_world_3d().direct_space_state.intersect_ray(sight).is_empty()
			and _by_slot(actors._proxies, 64).is_empty(), "The south approach has an unobstructed 333 m sightline")
	var appeared := false
	for tick in 65:
		actors.step_city(0.2, focus)
		var proxy := _by_slot(actors._proxies, 64)
		if not proxy.is_empty():
			var point: Vector3 = proxy.pose.origin + Vector3.UP
			sight.to = point
			appeared = game.camera.is_position_in_frustum(point) and game.get_world_3d().direct_space_state.intersect_ray(sight).is_empty()
			break
	_check(not appeared, "South slot 64 never pops into an open lane between 300 and 360 m")
	game.camera.look_at(game.camera.position + Vector3.LEFT)
	for tick in 80:
		actors.step_city(0.2, focus)
		if not _by_slot(actors.traffic_cars, 64).is_empty():
			break
	_check(not _by_slot(actors.traffic_cars, 64).is_empty(), "The deferred south car enters once the observer looks away")


func _west_pickup() -> CraneRescue:
	var order := CraneRescue.new()
	game.track.add_child(order)
	order.shift_seed = 2
	order.setup("mobile_crane", game.track)
	return order


func _passing_pickup(actors: Actors, upstream: bool) -> void:
	actors.reset_actors()
	var focus := Vector3(-808, 0.76, -232)
	game.camera.position = focus + Vector3.UP * 4
	game.camera.look_at(Vector3(-765.6, 0.8, -239.5))
	actors.refresh_traffic(focus)
	var driver := _by_slot(actors.traffic_cars, 76)
	if not _check(not driver.is_empty() and driver.speed > 7 and game.camera.is_position_in_frustum(driver.pos),
			"A moving car is visible in the west work zone at assignment"):
		return
	if upstream:
		driver.dist += driver.pos.x + 754.0
		actors._place_traffic_car(driver, 0.0)
	var body: Actors.TrafficCar = driver.body
	var start := body.position
	var order := _west_pickup()
	actors.reserve_tow_pickup(order, focus)
	var continuous := true
	for frame in 120:
		var last := body.position
		actors.step_city(1.0 / 60.0, focus)
		continuous = continuous and body.visible and not body.damage.collider.disabled and actors.traffic_cars.has(driver) \
				and body.position.distance_to(last) < 0.3
	if upstream:
		_check(continuous and driver.speed == 0.0 and body.position.x > order._coupe.global_position.x + 4.0,
				"A car just inside the reservation stops if the coupe is still ahead")
	else:
		_check(continuous and body.position.x < start.x - 15.0, "A passing car leaves the newly reserved site under its own power")
	order.free()
	(game.track as City).clear_activity_destination()


func _waiting_west_queue(actors: Actors, from_behind: bool) -> void:
	actors.reset_actors()
	var focus := Vector3(-970, 0.76, -239.5)
	game.camera.position = focus + Vector3.UP * 4
	game.camera.look_at(Vector3(-645, 0.0, -239.5))
	var order := _west_pickup()
	actors.reserve_tow_pickup(order, focus)
	actors.refresh_traffic(focus)
	var gap := INF
	for tick in 176:
		actors.step_city(0.2, focus)
		var lead := _by_slot(actors._proxies, 75)
		var tail := _by_slot(actors._proxies, 74)
		if not lead.is_empty() and not tail.is_empty():
			gap = minf(gap, lead.pose.origin.distance_to(tail.pose.origin))
	_check(gap >= 8.0 and gap < 32.0, "After 35.2 s two westbound visuals wait with safe separation, minimum %.3f m" % gap)
	if from_behind:
		focus.x = -580
		game.camera.position = focus + Vector3.UP * 4
		game.camera.look_at(Vector3(-750, 0.0, -239.5))
		actors.refresh_traffic(focus)
		var rear := _by_slot(actors.traffic_cars, 74)
		var front := _by_slot(actors._proxies, 75)
		if _check(not rear.is_empty() and not front.is_empty(), "Approaching from behind promotes only the rear driver first"):
			for frame in 240:
				actors.step_city(1.0 / 60.0, focus)
			var headway: float = rear.pos.x - front.pose.origin.x
			_check(headway > 6.0 and headway < 20.0 and rear.braking, "The active follower brakes safely behind the visual")
	focus.x = -620.0 if from_behind else -781.5
	game.camera.position = focus + Vector3.UP * 4
	game.camera.look_at(Vector3(-645, 0.0, -239.5))
	actors.refresh_traffic(focus)
	var separated := true
	for tick in 50:
		var lead := _by_slot(actors.traffic_cars, 75)
		var tail := _by_slot(actors.traffic_cars, 74)
		if lead.is_empty() or tail.is_empty() or lead.body.damage.collider.disabled or tail.body.damage.collider.disabled:
			separated = false
			break
		var box: AABB = lead.body.transform * actors._models[lead.kind].bounds
		separated = separated and not box.intersects(tail.body.transform * actors._models[tail.kind].bounds)
		actors.step_city(1.0 / 60.0, focus)
	_check(separated and _by_slot(actors._proxies, 74).is_empty() and _by_slot(actors._proxies, 75).is_empty(),
			"Both waiting cars promote in place without stacked visuals or overlapping bodies")
	if from_behind and separated:
		order.stage = 1
		order._roadside.free()
		order._coupe.hide()
		(game.track as City).clear_activity_destination()
		for tick in 360:
			actors.step_city(1.0 / 60.0, focus)
		var rear := _by_slot(actors.traffic_cars, 74)
		_check(not rear.is_empty() and rear.pos.x < order.target_position.x, "The mixed queue moves through after pickup")
	order.free()
	(game.track as City).clear_activity_destination()


func _distant_pickup(actors: Actors) -> void:
	actors.reset_actors()
	var focus := Vector3(-970, 0.76, -239.5)
	game.camera.position = focus + Vector3.UP * 4
	game.camera.look_at(Vector3(-645, 0.0, -239.5))
	var order := _west_pickup()
	actors.reserve_tow_pickup(order, focus)
	actors.refresh_traffic(focus)
	var waiting_slot := -1
	var stopped_ticks := 0
	var clear := true
	var resumed := false
	for tick in 200:
		if tick == 140:
			order.stage = 1
			order._roadside.free()
			order._coupe.hide()
			(game.track as City).clear_activity_destination()
		actors.step_city(0.2, focus)
		for proxy in actors._proxies:
			if proxy.loop_id != "west":
				continue
			var offset: Vector3 = proxy.pose.origin - order.target_position
			if tick < 140:
				clear = clear and offset.length() > 10.0
				if offset.x > 10 and offset.x < 19 and absf(offset.z) < 1:
					if waiting_slot == -1:
						waiting_slot = proxy.slot
					if waiting_slot == proxy.slot:
						stopped_ticks += 1
			elif proxy.slot == waiting_slot and offset.x < -5 and offset.x > -25 and absf(offset.z) < 1:
				resumed = true
	_check(clear and stopped_ticks >= 15 and resumed, "The same distant visual waits at least three seconds before passing the cleared pickup")
	order.free()


func _chase_traffic(actors: Actors, focus: Vector3, heading: Vector3) -> void:
	actors.reset_actors()
	game.car.reset_to(Transform3D(Basis.looking_at(heading), focus))
	game.camera_mode = 1
	game._camera_initialized = false
	game._update_camera(1.0)
	actors.refresh_traffic(focus)


func _shared_lane(actors: Actors) -> void:
	actors.configure_traffic(DrivingPreferences.TrafficDensity.HIGH)
	var focus := Vector3(-65.5, 0.76, -398)
	_chase_traffic(actors, focus, Vector3.BACK)
	var minimum := INF
	var shared := false
	var overlap := false
	for tick in 7200:
		actors.step_city(1.0 / 60.0, focus)
		var bus := _by_slot(actors._proxies, 0)
		var taxi := _by_slot(actors._proxies, 50)
		if bus.is_empty() or taxi.is_empty():
			continue
		var a: Transform3D = bus.pose
		var b: Transform3D = taxi.pose
		if a.basis.z.dot(b.basis.z) < 0.9 or absf((a.origin - b.origin).dot(a.basis.x)) > 2.0:
			continue
		if bus.loop_id == "financial" and taxi.loop_id == "liberty" and bus.kind == 5 and taxi.kind == 1:
			shared = true
		var bounds: AABB = a * actors._models[bus.kind].bounds
		overlap = overlap or bounds.intersects(b * actors._models[taxi.kind].bounds)
		minimum = minf(minimum, a.origin.distance_to(b.origin))
	print("Financial bus and Liberty taxi minimum separation %.3f m" % minimum)
	_check(shared and minimum < 100.0 and minimum >= 7.0 and not overlap,
			"Financial bus and Liberty taxi keep headway on their shared lane, minimum %.3f m" % minimum)
	_chase_traffic(actors, focus, Vector3.BACK)
	for tick in 1875:
		actors.step_city(1.0 / 60.0, focus)
	focus.z = -298
	actors.refresh_traffic(focus)
	var lead := _by_slot(actors.traffic_cars, 0)
	var tail := _by_slot(actors._proxies, 50)
	if _check(not lead.is_empty() and not tail.is_empty(), "The Financial bus hands off before the following Liberty taxi"):
		lead.speed = 0.0
		lead.hold = 4.0
		var stopped := true
		for tick in 180:
			actors.step_city(1.0 / 60.0, focus)
			var follower := _by_slot(actors._proxies, 50)
			if follower.is_empty() or follower.pose.origin.z < lead.pos.z + 7.0:
				stopped = false
				break
		_check(stopped, "The Liberty visual waits behind a held active bus on the shared lane")
	actors.configure_traffic(DrivingPreferences.TrafficDensity.LOW)


func _occluded_approach(actors: Actors) -> void:
	var focus := Vector3(-65.5, 0.76, -398)
	_chase_traffic(actors, focus, Vector3.FORWARD)
	var bus := _by_slot(actors._proxies, 0)
	if not _check(not bus.is_empty(), "The seeded Financial bus starts beyond the near circle"):
		return
	var pose: Transform3D = actors.global_transform * bus.pose
	var bounds: AABB = actors._models[bus.kind].bounds
	actors.step_city(0.2, focus)
	pose.origin.z += 4.8
	game.camera.look_at(pose.origin)
	var blocked := true
	for index in 9:
		var point := pose * (bounds.get_center() if index == 8 else bounds.get_endpoint(index))
		var sight := PhysicsRayQueryParameters3D.create(game.camera.position, point, Actors.Layout.WRECK_OBSTACLE_MASK)
		var hit := game.get_world_3d().direct_space_state.intersect_ray(sight)
		blocked = blocked and game.camera.is_position_in_frustum(point) and not hit.is_empty() and hit.collider.is_in_group(&"metro_city_buildings")
	_check(blocked and _by_slot(actors._proxies, 0).is_empty(), "City buildings obscure the entire in-frustum bus position")
	actors.step_city(0.2, focus)
	var placed := _by_slot(actors._proxies, 0)
	_check(not placed.is_empty() and placed.pose.origin.distance_to(pose.origin) < 2.0
			and placed.pose.origin.distance_to(focus) > 160.0, "A fully occluded approach admits the bus while it is still visual-only")


func _render_horizon(actors: Actors) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	eye.far = 1450.0
	view.add_child(eye)
	var sample := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(300, 300)
	sample.mesh = face
	sample.material_override = actors._horizon_material(actors._car_materials[0])
	view.add_child(sample)
	var coverage := []
	for distance: float in [505, 460, 420]:
		sample.position.z = -distance
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var opacity := 0.0
		for y in range(24, 40):
			for x in range(24, 40):
				opacity += image.get_pixel(x, y).a
		coverage.append(opacity / 256.0)
	view.free()
	print("Rendered horizon coverage at 505, 460 and 420 m ", coverage)
	_check(coverage[0] < 0.01 and coverage[1] > 0.1 and coverage[1] < 0.9 and coverage[2] > 0.99,
			"The desktop renderer fades in the distant traffic paint before reaching the visible straight")


func _south_approach(actors: Actors) -> void:
	var focus := Vector3(-373, 0.76, 655)
	_chase_traffic(actors, focus, Vector3.RIGHT)
	var last := {}
	var arrivals := [0, 0]
	var pop_in := false
	for tick in 1800:
		actors.step_city(1.0 / 15.0, focus)
		var now := {}
		for entry in actors.traffic_cars + actors._proxies:
			if entry.loop_id != "south":
				continue
			var origin: Vector3 = (entry.body as Node3D).global_position if entry.has("body") else actors.to_global(entry.pose.origin)
			var point := origin + Vector3.UP
			var ahead := point.x - focus.x
			if ahead < 10.0 or absf(point.z - 645.5) > 2.0 or not game.camera.is_position_in_frustum(point):
				continue
			now[entry.slot] = ahead
			if last.has(entry.slot):
				if last[entry.slot] > 100.0 and ahead <= 100.0 and entry.has("body") and not entry.body.damage.collider.disabled:
					arrivals[tick / 900] += 1
			elif tick > 0 and ahead <= 360.0:
				var sight := PhysicsRayQueryParameters3D.create(game.camera.position, point)
				var excluded: Array[RID] = [game.car.get_rid()]
				if entry.has("body"):
					excluded.append(entry.body.get_rid())
				sight.exclude = excluded
				pop_in = pop_in or game.get_world_3d().direct_space_state.intersect_ray(sight).is_empty()
		last = now
	print("East-facing south approach arrivals per minute ", arrivals, ", open-lane pop-in ", pop_in)
	_check(arrivals.min() > 0 and not pop_in,
			"East-facing chase sees the south approach cross 100 m in both minutes without open-lane pop-in, arrivals %s" % [arrivals])


func _departing_proxy(actors: Actors) -> void:
	var focus := Vector3(-970, 0.76, -239.5)
	_chase_traffic(actors, focus, Vector3.RIGHT)
	var proxy := _by_slot(actors._proxies, 76)
	if not _check(not proxy.is_empty(), "The westbound car is visual-only when the pickup appears"):
		return
	var start: Vector3 = proxy.pose.origin
	var order := _west_pickup()
	actors.reserve_tow_pickup(order, focus)
	for tick in 12:
		actors.step_city(1.0 / 60.0, focus)
	var moved := _by_slot(actors._proxies, 76)
	var advanced: bool = not moved.is_empty() and moved.pose.origin.x < start.x - 1.0
	focus.x = -791.04
	game.car.reset_to(Transform3D(Basis.looking_at(Vector3.RIGHT), focus))
	game._camera_initialized = false
	game._update_camera(1.0)
	actors.refresh_traffic(focus)
	var driver := _by_slot(actors.traffic_cars, 76)
	_check(advanced and not driver.is_empty() and _by_slot(actors._proxies, 76).is_empty() and driver.body.visible
			and not driver.body.damage.collider.disabled and driver.pos.distance_to(start) < 3.0,
			"A westbound visual already past the coupe rolls out and promotes on approach inside the reservation")
	order.free()
	(game.track as City).clear_activity_destination()


func _upstream_proxy(actors: Actors) -> void:
	var focus := Vector3(-970, 0.76, -239.5)
	_chase_traffic(actors, focus, Vector3.RIGHT)
	for tick in 999:
		actors.step_city(1.0 / 60.0, focus)
	var proxy := _by_slot(actors._proxies, 75)
	if not _check(not proxy.is_empty(), "West slot 75 is still a visual at 16.65 seconds"):
		return
	var waiting: Vector3 = proxy.pose.origin
	var order := _west_pickup()
	actors.reserve_tow_pickup(order, focus)
	actors.step_city(0.2, focus)
	focus.x = -790.78
	actors.refresh_traffic(focus)
	actors.step_city(1.0 / 60.0, focus)
	var driver := _by_slot(actors.traffic_cars, 75)
	var collider := order._roadside.get_child(0) as CollisionShape3D
	var size := (collider.shape as BoxShape3D).size
	var coupe := collider.global_transform * AABB(-size * 0.5, size)
	var stopped: bool = (not driver.is_empty() and driver.pos.is_equal_approx(waiting) and driver.speed == 0.0
			and driver.braking and driver.body.visible and not driver.body.damage.collider.disabled and not collider.disabled
			and not coupe.intersects(driver.body.transform * actors._models[driver.kind].bounds))
	order.stage = 1
	order._roadside.free()
	order._coupe.hide()
	(game.track as City).clear_activity_destination()
	for tick in 120:
		actors.step_city(1.0 / 60.0, focus)
	_check(stopped and absf(waiting.x - order._coupe.position.x - 5.23) < 0.05 and driver.pos.x < coupe.position.x,
			"West slot 75 promotes in place, stops clear of the coupe and resumes after pickup at %s" % waiting)
	order.free()


func _overlapping_pickup(actors: Actors, lifting: bool, incident := false) -> void:
	var focus := Vector3(-808, 0.76, -232)
	_chase_traffic(actors, focus, Vector3.RIGHT)
	var driver := _by_slot(actors.traffic_cars, 76)
	if not _check(not driver.is_empty(), "A moving westbound driver enters before late assignment"):
		return
	driver.dist += driver.pos.x + 754.0
	actors._place_traffic_car(driver, 0.0)
	for tick in 27:
		actors.step_city(1.0 / 60.0, focus)
	var body: Actors.TrafficCar = driver.body
	var start := body.position
	var order := _west_pickup()
	_check(absf(start.x + 758.072) < 0.01 and absf(order._coupe.global_position.x + 759.2) < 0.01,
			"The 27-tick assignment reproduces the overlapping positions at %.3f and %.3f" % [start.x, order._coupe.global_position.x])
	var collider := order._roadside.get_child(0) as CollisionShape3D
	var car_shape := body.damage.collider
	var coupe_size := (collider.shape as BoxShape3D).size
	var vehicle_size := (car_shape.shape as BoxShape3D).size
	var coupe_box := AABB(-0.5 * coupe_size, coupe_size)
	var vehicle_box := AABB(-0.5 * vehicle_size, vehicle_size)
	var initial := (collider.global_transform * coupe_box).intersection(car_shape.global_transform * vehicle_box)
	_check(initial.size.distance_to(Vector3(2.632, 0.85, 1.30)) < 0.01, "The unreserved coupe would intersect the approaching car by %s m" % initial.size)
	actors.reserve_tow_pickup(order, focus)
	if incident:
		game.car.road_contact.emit(body, driver.forward * 12.0, driver.forward * 5.0, -driver.forward, start)
		actors.step_city(0.2, focus)
		var held := (game.metro_rules_active and body in game._road_crash.involved and body in actors._incidents
				and not order._coupe.visible and collider.disabled)
		actors.take_for_towing(body)
		actors.step_city(0.2, focus)
		held = held and not order._coupe.visible and collider.disabled
		actors.release_crash([body])
		actors.step_city(0.2, focus)
		_check(held and order._coupe.visible and not collider.disabled, "A held crash car defers the coupe until tow clearance")
		order.free()
		(game.track as City).clear_activity_destination()
		return
	if lifting:
		order.park_lock = true
		order._roadside.free()
		actors.step_city(1.0 / 60.0, focus)
		_check(not order._coupe.visible, "Starting the lift does not reveal the coupe through passing traffic")
		order._coupe.position.y += 3.0
		actors.step_city(1.0 / 60.0, focus)
		_check(order._coupe.visible, "The lifted coupe appears once it clears traffic without restoring its roadside collider")
		order.free()
		(game.track as City).clear_activity_destination()
		return
	var last := start
	var continuous := true
	var clear := true
	for tick in 121:
		var obstacle: AABB = collider.global_transform * coupe_box
		var vehicle: AABB = car_shape.global_transform * vehicle_box
		var solid := not collider.disabled and order._roadside.collision_layer != 0
		clear = clear and (not obstacle.intersects(vehicle) or (not solid and not order._coupe.is_visible_in_tree()))
		continuous = continuous and body.visible and not car_shape.disabled and actors.traffic_cars.has(driver) and last.distance_to(body.position) < 0.3
		last = body.position
		actors.step_city(1.0 / 60.0, focus)
	_check(clear and continuous and body.position.x < start.x - 15.0 and order._coupe.is_visible_in_tree()
			and not collider.disabled and order._roadside.collision_layer != 0,
			"Late assignment preserves the moving car and enables a visible, solid coupe only when the two colliders are clear")
	order.free()
	(game.track as City).clear_activity_destination()


func _stationary(actors: Actors) -> void:
	var observers := {
		"financial": Vector3(-82, 0.76, -225), "north": Vector3(-30, 12.76, -1078),
		"east": Vector3(1050, 0.76, -445), "south": Vector3(-130, 0.76, 1052), "west": Vector3(-1058, 0.76, 75),
	}
	for id: String in observers:
		actors.reset_actors()
		var focus: Vector3 = observers[id]
		game.camera.position = focus + 3.0 * Vector3.UP
		game.camera.look_at(game.camera.position + (Vector3.LEFT if id == "north" else Vector3.BACK))
		actors.refresh_traffic(focus)
		var arrivals := [0, 0]
		var inside := {}
		var updates_match := true
		var stopped := false
		for tick in 1800:
			actors.step_city(1.0 / 15.0, focus)
			var n := actors.active_ai_count
			updates_match = updates_match and actors.traffic_steps == n and actors.ai_pair_checks <= n * (n - 1)
			var now := {}
			for driver in actors.traffic_cars:
				if driver.loop_id != id:
					continue
				if driver.pos.distance_to(focus) <= 52.0:
					now[driver.slot] = true
					if tick > 0 and not inside.has(driver.slot) and driver.speed > 0.0:
						arrivals[tick / 900] += 1
					if driver.speed == 0.0 and driver.braking:
						stopped = true
			inside = now
		print("Stationary ", id, " arrivals per minute ", arrivals, " pool ", actors.traffic_root.get_child_count(), " tier ", actors.traffic_density)
		_check(is_equal_approx(actors.elapsed, 120.0) and arrivals.min() > 0 and (id != "financial" or stopped),
				"Fresh traffic reaches %s during both minutes" % id)
		_check(updates_match and actors.traffic_root.get_child_count() == actors.active_ai_count + actors.pool_size
				and actors.traffic_root.get_child_count() < actors.equivalent_count, "No dormant AI, pair checks or orphan bodies at %s" % id)
