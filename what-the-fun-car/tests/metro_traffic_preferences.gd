extends "res://tests/metro_traffic_rules_smoke.gd"

const TOTALS := [77, 116, 154]


func _run() -> void:
	var storage := DirAccess.create_temp("metro-traffic")
	root.size = Vector2i(1280, 800)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = storage.get_current_dir().path_join("record.cfg")
	root.add_child(game)
	await _frames(4)
	game._shift_random.seed = 111
	await _verify_traffic()
	game.queue_free()
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro traffic preferences: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _verify_traffic() -> void:
	var hud := game.hud
	var prefs := game._driving_preferences
	_check(not FileAccess.file_exists(game.record_path), "Fresh garage has no driving record")
	_tap(hud._garage_preferences)
	_verify_row(0)
	AppLocale.set_mode(AppLocale.LanguageMode.ZH_TW)
	hud.refresh_language()
	_verify_row(0)
	_check(hud._traffic_choices[0].text == "低" and hud._traffic_choices[1].text == "中" and hud._traffic_choices[2].text == "高",
			"All three choices are localized")
	_tap(hud._traffic_choices[2])
	_tap(hud._pages.preferences.get_node("Cancel"))
	_check(prefs.traffic_density() == 0 and prefs.traffic_density(true) == 1, "Cancel preserves both automatic settings")
	var legacy := ConfigFile.new()
	legacy.set_value("driving", "steering_sensitivity", 120)
	legacy.set_value("driving", "language", AppLocale.LanguageMode.EN)
	_check(legacy.save(game.record_path) == OK, "Write pre-traffic driving record")
	await _reload_game()
	hud = game.hud
	prefs = game._driving_preferences
	_tap(hud._garage_preferences)
	_verify_row(0)
	_tap(hud._preference_groups[&"Controls"].get_node("steering_sensitivity_increase"))
	_tap(hud._preference_apply)
	var saved := _saved_preferences()
	_check(saved.values[&"steering_sensitivity"] == 130 and saved.traffic_density() == 0 and saved.traffic_density(true) == 1,
			"Editing a legacy setting leaves traffic automatic after reload")
	hud.open_preferences(prefs, true)
	_verify_row(1)
	_tap(hud._pages.preferences.get_node("Cancel"))
	await _start_metro_drive("mail_van")
	var city := game.track as City
	var actors := city.actors
	_check(actors.equivalent_count == 77, "Legacy duty starts at Low")
	for tier in TOTALS.size():
		var fleet := actors.traffic_root.get_children()
		var session := actors.traffic_root
		var quota := actors.equivalent_count
		game.toggle_pause()
		var clock := actors.elapsed
		hud.preferences_requested.emit()
		if tier == 1:
			_tap(hud._preference_groups[&"Controls"].get_node("metro_rules_increase"))
			_tap(hud._preference_tabs[&"Graphics"])
			_tap(hud._preference_groups[&"Graphics"].get_node("graphics_quality_decrease"))
			_tap(hud._preference_tabs[&"Controls"])
		_tap(hud._traffic_choices[tier])
		_verify_row(tier)
		_tap(hud._preference_apply)
		await _frames(3)
		saved = _saved_preferences()
		_check(saved.traffic_density() == tier and saved.traffic_density(true) == tier,
				"Explicit choice %d persists for all modes, including Low" % tier)
		_check(actors.elapsed == clock and actors.traffic_root.get_children() == fleet, "Apply leaves paused fleet frozen")
		game.toggle_pause()
		if tier == 1:
			_check(saved.values[&"graphics_quality"] == 0 and saved.values[&"metro_rules"] == 1 and not game.metro_rules_active,
					"Graphics change and pending rules leave the current session intact")
			for card in 3:
				var target := city.nav_target_pos
				game.car.reset_to(Transform3D(Basis.IDENTITY, Vector3(target.x, 0.76, target.y)))
				await _frames(10)
				_key(KEY_F)
				await _frames(43)
			_check(await Shift.next_order(game), "Mail delivery continues into a second order")
			for event: Node3D in city.events.get_children():
				city.update_city(event.global_position, 0.1)
				_check(event.visible, event.name + " starts with current traffic")
		await _frames(3)
		_check(actors.elapsed > clock and actors.traffic_root == session and actors.equivalent_count == quota
				and fleet.all(func(body: Node) -> bool: return is_instance_valid(body) and body.get_parent() == session),
				"Resume, events and orders retain the traffic pool and active density")
		game.restart_run()
		await _frames(3)
		_verify_fleet(actors, tier)
		if tier == 0:
			_verify_slope_closure(actors)
			await _drive_loops(actors)
		if tier == 2:
			await _skyline_layers(actors)
		await _verify_duty_entries(tier)
		city = game.track as City
		actors = city.actors
	await _reload_game()
	_check(game._driving_preferences.traffic_density() == 2, "New game reloads High")
	game.hud.selected_free_drive_map = DrivingHud.Destination.PINE_PASS
	game.enter_free_drive()
	await _frames(3)
	_check(game.running and game.track.name == "PinePass" and get_nodes_in_group(&"metro_city_traffic").is_empty(),
			"Other maps keep their own traffic")
	await _start_metro_drive("family_sedan")
	actors = (game.track as City).actors
	_check(actors.equivalent_count == 154 and game.metro_rules_active, "New free drive honors High and rules")
	game.toggle_pause()
	hud = game.hud
	hud.preferences_requested.emit()
	_tap(hud._pages.preferences.get_node("Defaults"))
	_verify_row(0)
	_tap(hud._preference_apply)
	saved = _saved_preferences()
	_check(saved.traffic_density() == 0 and saved.traffic_density(true) == 1 and actors.equivalent_count == 154,
			"Defaults restore automatic selection on disk without rebuilding High")
	hud.preferences_requested.emit()
	_tap(hud._preference_groups[&"Controls"].get_node("metro_rules_increase"))
	_tap(hud._preference_apply)
	game.restart_run()
	await _frames(12)
	_check(actors.equivalent_count == 77 and _saved_preferences().traffic_density(true) == 1, "Rules-only save preserves automatic defaults")
	game.metro_wallet.earn(game.metro_wallet.last_income_id + 1, "duty", 8)
	var towed: Array[int] = []
	var track_tow := func(child: Node) -> void:
		if child is Actors.TrafficCar and child.damage.recovery == Actors.VehicleDamage.Recovery.TOWED:
			towed.append(child.get_instance_id())
	actors.traffic_root.child_exiting_tree.connect(track_tow)
	await _skyline_crash()
	actors.traffic_root.child_exiting_tree.disconnect(track_tow)
	_check(towed.size() == 1 and not is_instance_id_valid(towed.front()), "The finished response frees the actual tow target")
	var north := actors.traffic_cars.filter(func(driver: Dictionary) -> bool: return driver.loop_id == "north")
	_check(actors.equivalent_count == 77 and _loop(actors, "north").count == 9 and not north.is_empty()
			and north.all(_is_live_driver) and _fleet_accounted_for(actors),
			"Skyline clearance restores the Low quota, keeps the follower and removes the tow target")
	game.restart_run()
	await _frames(3)
	_check(actors.equivalent_count == 77 and _fleet_accounted_for(actors),
			"Restart leaves no abandoned accident bodies at spawn")
	var returning := _nearby(actors, "north", Vector3(-50, 12.76, Roads.SKYLINE_Z - 4.5))
	_check(not returning.is_empty() and _fleet_accounted_for(actors), "Returning to Skyline finds clean Low traffic")


func _verify_duty_entries(tier: int) -> void:
	var vehicles := RacingGame.METRO_JOBS.keys()
	vehicles.erase("mail_van")
	vehicles.append_array(["city_bus", "metro_bus", "metro_taxi", "mail_van"])
	for id: String in vehicles:
		game.toggle_pause()
		_tap(game.hud._pause_garage)
		game._cycle_vehicle(RacingGame.VEHICLE_IDS.find(id) - game.vehicle_index)
		if id == "mobile_crane":
			game._shift_random.seed = 2
		elif id == "flatbed_tow":
			game._shift_random.seed = 3
		_tap(game.hud._drive_button)
		await _frames(2)
		var city := game.track as City
		var working := game.duty != null if RacingGame.METRO_JOBS.has(id) else city.active_service_mode in ["bus", "taxi"]
		_check(working and game.running and RacingGame.VEHICLE_IDS[game.car.vehicle_index] == id
				and city.actors.equivalent_count == TOTALS[tier], "%s enters with traffic tier %d" % [id, tier])
		if id == "mobile_crane":
			await _delayed_pickup(city.actors, tier)
		elif id == "flatbed_tow" and tier != 1:
			var tow := game.duty as RacingGame.MetroTowDuty
			await _park(tow._bays[0], -3.5)
			_key(KEY_F)
			await _frames(115)
			await _park(tow._bays[1])
			_key(KEY_F)
			await _frames(115)
			game._shift_random.seed = 2
			if _check(await Shift.next_order(game), "Flatbed receives its next pickup without restarting"):
				await _delayed_pickup(city.actors, tier)


func _delayed_pickup(actors: Actors, tier: int) -> void:
	var job := game.duty
	var crane := job is CraneRescue
	var bay: Node3D = job._pickup if crane else job._bays[0]
	var coupe: Node3D = job._coupe if crane else job._items[0]
	var obstacle: StaticBody3D = job._roadside if crane else job._roadside_collision
	var collider := obstacle.get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.exclude = [obstacle.get_rid()]
	var space := game.get_world_3d().direct_space_state
	var parked := coupe.global_position
	var label := "%s tier %d" % [job.get_script().TITLE, tier]
	if not _check(parked.x < -700, "%s has the west pickup at %s" % [label, parked]):
		return
	var lookout := Transform3D(bay.global_basis, Vector3(-810.0, 0.76, -231.0))
	game.car.reset_to(lookout)
	actors.refresh_traffic(lookout.origin)
	var queued: Dictionary
	var clear := true
	for frame in 1440:
		await process_frame
		for hit in space.intersect_shape(query):
			if hit.collider is Actors.TrafficCar:
				clear = false
		for driver in actors.traffic_cars:
			if driver.loop_id != "west":
				continue
			var offset: Vector3 = driver.pos - parked
			if absf(offset.z) < 2.0 and offset.x > 0 and offset.x < 25 and driver.braking and driver.speed == 0.0:
				queued = driver
	_check(clear, label + " keeps the disabled coupe free of collisions for 24 seconds")
	_check(not queued.is_empty(), label + " queues approaching west traffic before pickup")
	await _park(bay, 0.0 if crane else -3.5)
	_key(KEY_F)
	await _frames(155 if crane else 95)
	_check(job.stage == 0 and job.locked and not queued.is_empty() and queued.speed == 0.0, label + " keeps traffic stopped while loading")
	await _frames(20)
	_check(job.stage == 1 and (coupe.get_parent() == game.car if crane else job._load == 1), label + " can load after the delay")
	if not queued.is_empty():
		game.car.reset_to(lookout)
		await _frames(240)
		_check(actors.traffic_cars.has(queued) and queued.pos.x < parked.x - 3.0,
				label + " releases traffic past the cleared pickup")


func _reload_game() -> void:
	var path := game.record_path
	game.queue_free()
	await _frames(2)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = path
	root.add_child(game)
	await _frames(4)
	game._shift_random.seed = 111


func _saved_preferences() -> DrivingPreferences:
	var file := ConfigFile.new()
	_check(file.load(game.record_path) == OK, "Read applied settings")
	var prefs := DrivingPreferences.new()
	prefs.load_from(file)
	return prefs


func _verify_row(selected: int) -> void:
	var hud := game.hud
	var controls := hud._preference_groups[&"Controls"]
	var rules := (controls.get_node("metro_rules_increase") as Button).get_rect()
	_check(controls.is_visible_in_tree() and controls.find_children("metro_traffic_*", "Button", false, false).size() == 3,
			"Controls has just three traffic choices")
	var right := 0.0
	for i in 3:
		var button := hud._traffic_choices[i]
		var rect := button.get_rect()
		_check(button.is_visible_in_tree() and button.text == AppLocale.t(["Low", "Medium", "High"][i])
				and button.button_pressed == (i == selected) and rect.position.y > rules.end.y
				and button.get_minimum_size().x <= rect.size.x
				and rect.position.y == hud._traffic_choices[0].position.y and rect.position.x > right
				and rect.end.x <= rules.end.x and rect.end.y < hud._next_drive.position.y,
				"Traffic choice %s fits below Metro rules at %s after x=%.1f, selected tier %d" % [button.text, rect, right, selected])
		right = rect.end.x


const COUNTS := {
	"financial": [2, 3, 4], "financial_return": [3, 5, 6], "civic": [4, 6, 8],
	"harbor": [7, 10, 14], "uptown": [4, 6, 8], "arts_express": [5, 8, 10],
	"liberty": [5, 7, 10], "outer_ring": [9, 14, 18], "old_town": [3, 4, 6],
	"north": [9, 14, 18], "east": [8, 12, 16], "south": [9, 14, 18], "west": [9, 13, 18],
}
const OUTER := {
	"north": ["Northgate", "North Heights", 1953, ["north_park_outer", "heights_west", "heights_east",
			"north_arts_outer", "north_arts_inner", "north_terminal_inner", "north_park_inner"]],
	"east": ["East Shore", "Quayside", 1551, ["east_north_outer", "quay_north", "quay_south",
			"east_shore_outer", "east_shore_inner", "east_mid_inner", "east_north_inner"]],
	"south": ["Southbank", "South Gardens", 1850, ["south_west_outer", "gardens_west", "gardens_east",
			"south_marina_outer", "south_marina_inner", "south_financial_inner", "south_market_inner", "south_west_inner"]],
	"west": ["West End", "Foundry Row", 1921, ["west_park_outer", "foundry_north", "foundry_center",
			"foundry_south", "west_south_outer", "west_south_inner", "west_market_inner", "west_civic_inner", "west_park_inner"]],
}


func _loop(actors: Actors, id: String) -> Dictionary:
	for route in actors.traffic_loops:
		if route.loop_id == id:
			return route
	return {}


func _is_live_driver(driver: Dictionary) -> bool:
	var body: Actors.TrafficCar = driver.body
	return body.visible and not body.damage.wrecked and not body.damage.collider.disabled and body.is_in_group(&"metro_city_traffic")


func _fleet_accounted_for(actors: Actors) -> bool:
	return actors.traffic_root.get_child_count() == actors.active_ai_count + actors.pool_size \
			and actors.traffic_cars.size() == actors.active_ai_count and actors.traffic_cars.all(_is_live_driver) \
			and get_nodes_in_group(&"metro_city_traffic").size() == actors.active_ai_count


func _nearby(actors: Actors, id: String, focus: Vector3, needed := 1) -> Array[Dictionary]:
	actors.refresh_traffic(focus)
	for tick in 450:
		var nearby := actors.traffic_cars.filter(func(driver: Dictionary) -> bool:
			return driver.loop_id == id and driver.pos.distance_to(focus) <= 160.0 and _is_live_driver(driver))
		if nearby.size() >= needed:
			return nearby
		for frame in 3:
			actors.step_city(1.0 / 15.0, focus)
	_check(false, "%s needs %d nearby traffic cars at %s within 90 seconds" % [id, needed, focus])
	return []


func _verify_fleet(actors: Actors, tier: int) -> void:
	var counts := {}
	var inner := 0
	var buses := []
	var valid := true
	for route in actors.traffic_loops:
		counts[route.loop_id] = route.count
		valid = valid and route.styles.size() == route.count and is_equal_approx(route.spacing * route.count, route.total)
		if not OUTER.has(route.loop_id):
			inner += route.count
		for style: Dictionary in route.styles:
			if style.kind == 5:
				buses.append(route.loop_id)
				valid = valid and style.cruise_speed == 9.2
			else:
				valid = valid and style.cruise_speed >= 11 and style.cruise_speed <= 13.8
	for id: String in COUNTS:
		_check(counts.get(id) == COUNTS[id][tier], "%s at tier %d" % [id, tier])
	_check(valid and buses == ["financial", "harbor", "arts_express", "outer_ring"], "All tiers retain the same bus routes, spacing and cruise ranges")
	_check(inner == [42, 63, 84][tier] and actors.equivalent_count == TOTALS[tier] and counts.size() == 13
			and _fleet_accounted_for(actors) and actors.parked_bodies.size() > 0
			and game.duty != null and not game.car.is_in_group(&"metro_city_traffic"), "Only moving traffic occupies the 13 loop quotas")
	var junction: Dictionary = Roads.signal_intersections()[0]
	var lane: Dictionary = junction.approaches[0]
	var pos: Vector2 = lane.stop_pos + lane.dir * 2.5
	var direction: Vector2 = -lane.dir
	actors.elapsed = 1.0 if lane.axis == junction.signal_group else 12.0
	for expected: float in [12.0, 0.0]:
		_check(actors._signal_speed_limit(Vector3(pos.x, 0, pos.y), Vector3(direction.x, 0, direction.y), 2.4, 12.0) == expected,
				"Traffic obeys the same green and red cycle at tier %d" % tier)
		actors.elapsed += 11.0
	actors.reset_actors()
	var focus := Vector3(-50.0, 12.76, Roads.SKYLINE_Z - 4.5)
	var nearby := _nearby(actors, "north", focus)
	if nearby.is_empty():
		return
	var start: float = nearby.front().dist
	for tow in 2:
		var driver: Dictionary = nearby.front()
		var ahead: Vector3 = driver.pos + driver.forward * (driver.half_len + 2.0) + Vector3.UP * 0.76
		actors.step_city(1.0 / 60.0, ahead)
		_check(driver.braking and driver.brake_lights.visible, "Same following rule at tier %d" % tier)
		var casualty: Actors.TrafficCar = driver.body
		actors.hold_for_crash(casualty)
		actors.step_city(1.0 / 60.0, ahead)
		_check(not actors.traffic_cars.has(driver) and _loop(actors, "north").count == COUNTS.north[tier]
				and actors.equivalent_count == TOTALS[tier], "A held car is outside its route quota at tier %d" % tier)
		actors.take_for_towing(casualty)
		actors.release_crash([casualty])
		nearby = _nearby(actors, "north", focus)
		if nearby.is_empty():
			return
		var next: Dictionary = nearby.front()
		var entry: Vector3 = next.pos
		_check(nearby.all(func(other: Dictionary) -> bool: return other.pos.distance_to(ahead) > 20.0),
				"Tow %d leaves the cleared lane open at tier %d" % [tow + 1, tier])
		actors.step_city(1.0 / 15.0, focus)
		_check(not is_instance_valid(casualty) and next.pos != entry and _fleet_accounted_for(actors)
				and actors.equivalent_count == TOTALS[tier] and _loop(actors, "north").count == COUNTS.north[tier],
				"Tow %d keeps tier %d traffic moving without a hidden spare body" % [tow + 1, tier])
	actors.reset_actors()
	nearby = _nearby(actors, "north", focus)
	_check(not nearby.is_empty() and nearby.front().dist == start and _fleet_accounted_for(actors)
			and actors.equivalent_count == TOTALS[tier], "Reset restores route phase and fleet size after repeated tows at tier %d" % tier)
	print("Fleet tier %d: %s" % [tier, counts])


func _verify_slope_closure(actors: Actors) -> void:
	var center := Vector3(-130, 9.6, Roads.SKYLINE_Z + 4.5)
	var north := _nearby(actors, "north", center + Vector3.UP * 0.76, 3)
	if north.is_empty():
		return
	north.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_to(center) < b.pos.distance_to(center))
	var origin: float = north[0].dist - north[0].pos.x
	var follower: Dictionary = north[2]
	for i in 3:
		north[i].dist = origin + [-138.0, -122.0, -160.0][i]
		actors._place_traffic_car(north[i], 0.0)
	var held: Array[PhysicsBody3D] = [north[0].body, north[1].body]
	for body in held:
		actors.hold_for_crash(body)
	follower.hold = 0.0
	follower.speed = 8.0
	for frame in 90:
		actors.step_city(1.0 / 60.0, center + Vector3.UP * 80.0)
	_check(follower.braking and follower.speed == 0.0 and follower.pos.x < -150.0,
			"Two on-deck holds spanning the grade change stop the north follower, got %s at %.2f m/s" % [follower.pos, follower.speed])
	actors.release_crash(held)
	for mixed: bool in [false, true]:
		for i in 3:
			north[i].dist = origin + [-210.0, -162.0, -190.0][i]
			actors._place_traffic_car(north[i], 0.0)
		held[0].position.y = 0.0
		if not mixed:
			held[1].position.y = 0.0
		for body in held:
			actors.hold_for_crash(body)
		follower.speed = 0.0
		actors.step_city(0.0, center + Vector3.UP * 80)
		_check(not follower.braking, "Underpass closures do not block the ramp or bridge two layers")
		follower.pos.y = 0.0
		follower.body.position = follower.pos
		actors.step_city(0.0, center + Vector3.UP * 80)
		_check(follower.braking == (not mixed), "Only a merged ground closure blocks the lower lane")
		actors.release_crash(held)
	actors.reset_actors()


func _drive_loops(actors: Actors) -> void:
	game.set_process(false)
	game.set_physics_process(false)
	game.car.freeze = true
	game.car.set_physics_process(false)
	for id: String in OUTER:
		var route: Array = OUTER[id]
		var nodes: Array = route[3]
		var anchor: Vector2 = Roads.node_by_id(nodes[1]).pos
		var nearby := _nearby(actors, id, Vector3(anchor.x, 50.0, anchor.y))
		if nearby.is_empty():
			continue
		var driver: Dictionary = nearby.front()
		var path: PackedVector2Array = driver.pts
		var clearance := INF
		var next := 0
		for i in path.size():
			var a := path[i]
			var b := path[(i + 1) % path.size()]
			var samples := ceili(a.distance_to(b))
			for step in samples:
				var point := a.lerp(b, float(step) / samples)
				clearance = minf(clearance, -Roads.distance_to_roads(point).dist_asphalt)
				if next < nodes.size() and point.distance_to(Roads.node_by_id(nodes[next]).pos) < 18.0:
					next += 1
		_check(next == nodes.size(), id + " visits every junction in order")
		_check(clearance >= 2.4 and absf(driver.total - route[2]) < 1.0, id + " follows the entire asphalt route at <= 1 m intervals")
		var origin: Vector3 = driver.pos
		var start: float = driver.dist
		var wrapped := false
		var continuous := true
		var seen := {}
		for step in 4000:
			var before: Vector3 = driver.pos
			var distance: float = driver.dist
			actors.step_city(1.0 / 15.0, before - driver.forward * 10.0 + Vector3.UP * 5.0)
			var pos: Vector3 = driver.body.global_position
			continuous = continuous and pos.distance_to(before) <= 1.0 and pos.is_equal_approx(driver.pos)
			wrapped = wrapped or driver.dist < distance
			if pos.distance_to(before) > 0.1 and actors.traffic_cars.has(driver):
				seen[Roads.district_at(Vector2(pos.x, pos.z))] = true
			if step % 4 == 0 and DisplayServer.get_name() != "headless":
				game.camera.global_position = pos - driver.forward * 10.0 + Vector3.UP * 5.0
				game.camera.look_at(pos + Vector3.UP)
				await process_frame
				continuous = continuous and game.camera.is_position_in_frustum(pos)
			if wrapped and driver.dist >= start:
				break
		_check(seen.has(route[0]) and seen.has(route[1]), id + " has moving Low traffic in both districts")
		_check(continuous and wrapped and driver.dist >= start and origin.distance_to(driver.pos) < 1.0,
				id + " drives a closed lap including the seam and turns")
		print("Outer %s: %.2f m, %.2f m minimum asphalt clearance, %s" % [id, driver.total, clearance, seen.keys()])
	game.set_process(true)
	game.set_physics_process(true)
	game.restart_run()


func _lower_ramp(actors: Actors, probe: Dictionary, leader: Dictionary) -> void:
	for direction: float in [1.0, -1.0]:
		var below := Vector3(-177.589, 0.675, -1065.5) if direction > 0 else Vector3(-201, 0.675, -1074.5)
		var height := Roads.ground_height(Vector2(below.x, below.z))
		var above := below + Vector3.UP * height
		var start := below.x - direction * 4.0
		var distance := start + 290.0 if direction > 0 else 539.0 + 240.0 - start
		for player: Vector3 in [below, above]:
			probe.dist = distance
			probe.hold = 0.0
			probe.speed = 8.207
			actors._place_traffic_car(probe, 0.0)
			actors.step_city(0.2, player)
			var hull := PhysicsShapeQueryParameters3D.new()
			hull.shape = game.car._road_hull.shape
			hull.transform = Transform3D(Basis.looking_at(probe.forward), player) * game.car._road_hull.transform
			game.set_process(false)
			await physics_frame
			await process_frame
			game.set_process(true)
			var overlaps := game.get_world_3d().direct_space_state.intersect_shape(hull).any(func(hit: Dictionary) -> bool:
				return hit.collider == probe.body)
			_check(overlaps == (player == above), "Ramp collision requires a shared surface at %s" % player)
			if player == below:
				_check(probe.speed > 8.207 and not probe.braking and not probe.brake_lights.visible and probe.hold == 0.0,
						"Ramp traffic passes above %s without braking, speed %.3f hold %.1f" % [below, probe.speed, probe.hold])
			else:
				_check(probe.speed < 8.207 and probe.braking and probe.brake_lights.visible and probe.hold > 0.0,
						"Ramp traffic brakes behind a player on the same slope at %s" % above)
		probe.dist = distance
		probe.hold = 0.0
		probe.speed = 0.0
		actors._place_traffic_car(probe, 0.0)
		probe.pos.y = 0.0
		probe.body.position = probe.pos
		actors.step_city(0.0, above)
		_check(not probe.braking and probe.hold == 0.0, "Lower traffic ignores the player on the ramp above")
		actors.step_city(0.0, below)
		_check(probe.braking and probe.hold > 0.0, "Lower traffic yields to a player below the ramp")
		probe.hold = 0.0
		leader.pos = above - Vector3.UP * 0.675
		leader.body.position = leader.pos
		leader.forward = probe.forward
		leader.speed = 0.0
		leader.hold = 5.0
		actors.step_city(0.0, above + Vector3.UP * 30.0)
		_check(not probe.braking, "Traffic below the lower ramp ignores the car overhead")
		actors.hold_for_crash(leader.body)
		actors.step_city(0.0, above)
		_check(not probe.braking, "A crash on the lower ramp leaves traffic underneath clear")
		actors.release_crash([leader.body])


func _skyline_layers(actors: Actors) -> void:
	actors.reset_actors()
	var north := _nearby(actors, "north", Vector3(-120, 12.76, Roads.SKYLINE_Z - 4.5), 2)
	if north.is_empty():
		return
	north.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.x > b.pos.x)
	var probe: Dictionary = north[0]
	var body: Actors.TrafficCar = probe.body
	var east := Roads.SKYLINE_Z + 4.5
	var west := Roads.SKYLINE_Z - 4.5
	var original := probe.duplicate()
	probe.pts = PackedVector2Array([Vector2(-290, east), Vector2(240, east), Vector2(240, west), Vector2(-290, west)])
	probe.segs = PackedFloat32Array([530, 539, 1069, 1078])
	probe.total = 1078.0
	probe.braking = true
	for direction: float in [1.0, -1.0]:
		var climb := false
		var descent := false
		var peak := 0.0
		var error := 0.0
		var aligned := true
		for step in 521:
			probe.dist = step if direction > 0 else 539 + step
			actors._place_traffic_car(probe, 1.0 / 60.0)
			var heading := -body.global_basis.z
			climb = climb or heading.y > 0.08
			descent = descent or heading.y < -0.08
			peak = maxf(peak, body.position.y)
			for wheel: MeshInstance3D in probe.wheels:
				var hub := wheel.global_position
				var surface := Roads.ground_height(Vector2(hub.x, hub.z))
				error = maxf(error, absf(hub.y - wheel.mesh.top_radius - surface))
			var collider := body.damage.collider
			aligned = aligned and heading.x * direction > 0.99 and probe.pos == body.global_position \
					and body.damage.chassis.global_transform.is_equal_approx(body.global_transform) \
					and probe.brake_lights.is_visible_in_tree() and probe.brake_lights.global_transform.is_equal_approx(body.global_transform) \
					and collider.global_basis.is_equal_approx(body.global_basis) and not collider.disabled \
					and absf(collider.global_position.y - body.position.y - body.damage.hull.y * 0.5 - 0.14) < 0.01
		_check(climb and descent and is_equal_approx(peak, 12.0) and error < 0.01 and aligned,
				"Both axles, chassis, brake lights and collider follow Skyline direction %.0f (wheel error %.4f m)" % [direction, error])
	var leader: Dictionary = north[1]
	await _lower_ramp(actors, probe, leader)
	probe.dist = 255.0
	probe.speed = 6.0
	actors._place_traffic_car(probe, 0.0)
	var crest: Vector3 = probe.pos
	var front := crest + Vector3.RIGHT * 6.0
	leader.pos = front
	leader.body.position = front
	leader.forward = Vector3.RIGHT
	leader.speed = 0.0
	leader.hold = 10.0
	for frame in 45:
		actors.step_city(1.0 / 60.0, crest + Vector3.UP * 30.0)
	_check(probe.speed == 0.0 and probe.braking and probe.brake_lights.visible and probe.pos.x < front.x - 4,
			"Following traffic stops behind the elevated car")
	leader.pos.y = 0.0
	leader.body.position = leader.pos
	var below: Vector3 = leader.pos + Vector3(9, 0.76, 0)
	game.car.reset_to(Transform3D(Basis(Vector3.UP, -PI * 0.5), below))
	await _frames(12)
	game.car.linear_velocity = Vector3.RIGHT * 2.0
	var clear := true
	for frame in 205:
		await process_frame
		clear = clear and not probe.braking and not game._road_crash.active and game.car.damage == 0
	_check(clear and game.car.position.x > below.x and game.car.position.y < 1.5 and game.car.grounded
			and probe.pos.x > game.car.position.x + 4 and probe.pos.y == 12.0, "Traffic passes over both vehicles below")
	var point := PhysicsRayQueryParameters3D.create(probe.pos + Vector3.UP * 3, probe.pos + Vector3.UP * 0.1)
	var space := body.get_world_3d().direct_space_state
	_check(space.intersect_ray(point).get("collider") == body, "Real moving hull is solid on the crest")
	point.from.y -= 12.0
	point.to.y -= 12.0
	_check(space.intersect_ray(point).is_empty(), "The same moving hull leaves the underpass clear")
	var ahead: Vector3 = probe.pos + Vector3.RIGHT * 4.0
	actors.step_city(1.0 / 60.0, ahead + Vector3.UP * 0.76)
	_check(probe.braking and probe.hold > 0, "Traffic yields to a player on the elevated lane")
	var response := RacingGame.MetroAccidentResponse.new()
	game.track.add_child(response)
	var crash := RacingGame.MetroRoadCrash.new()
	crash.involved.append(body)
	game.car.reset_to(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-35, 12.76, Roads.SKYLINE_Z - 7.5)))
	response.setup_crash(game.car, game.track, crash, 0.0, true)
	for seconds: float in [3.4, 2.0]:
		response.advance(seconds)
		var officer := response.get_node("TicketOfficer") as Node3D
		_check(officer.visible and _on_crest(officer, 0.12), "Officer stays on the deck beside the retaining wall")
	response.free()
	probe.assign(original)
	actors.reset_actors()
	north = _nearby(actors, "north", Vector3(-150, 30, -650), 2)
	if north.is_empty():
		return
	probe = north[0]
	leader = north[1]
	var start: Vector3 = probe.pos
	leader.pos = start + probe.forward * 10.0 + Vector3.UP * 12.0
	leader.body.position = leader.pos
	leader.speed = 0.0
	leader.hold = 10.0
	var uninterrupted := true
	for frame in 110:
		if frame == 25:
			actors.hold_for_crash(leader.body)
		actors.step_city(1.0 / 60.0, leader.pos + Vector3.UP * 0.76)
		uninterrupted = uninterrupted and not probe.braking and probe.pos.y == 0.0
	_check(uninterrupted and start.distance_to(probe.pos) > 16.0 and actors.traffic_cars.has(probe)
			and not actors.traffic_cars.has(leader) and actors.equivalent_count == 154,
			"Lower traffic passes under the incident while the held car stays outside the active fleet")
	actors.release_crash([leader.body])
	_check(actors.traffic_cars.count(leader) == 1 and _fleet_accounted_for(actors),
			"An intact car resumes its route without an extra driver")
	actors.reset_actors()
