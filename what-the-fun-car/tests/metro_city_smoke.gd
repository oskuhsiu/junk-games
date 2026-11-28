extends SceneTree

const MetroCity = preload("res://scripts/metro_city.gd")
const CityLayout = preload("res://scripts/metro_city_layout.gd")
const CityActors = preload("res://scripts/metro_city_actors.gd")

var game: RacingGame
var record_path := "res://build/metro-city-smoke-%d.cfg" % OS.get_process_id()
var pictures_dir := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures_dir = arg.trim_prefix("--pictures=")
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	if not pictures_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(pictures_dir)
	var saved := ConfigFile.new()
	saved.save(record_path)
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = record_path
	root.add_child(game)
	await _frames(4)
	for scenario: Callable in [
		_verify_picker_and_entry,
		_verify_signals_and_traffic,
		_verify_parked_cars_and_collision,
		_verify_narrow_alleys,
		_verify_pedestrians_and_dodge,
		_verify_districts_plaza_and_train,
		_verify_props_and_restart,
		_verify_aircraft_taxi,
	]:
		if await scenario.call() != true:
			_check(false, "Scenario did not complete: " + scenario.get_method())
			break
	Input.action_release("accelerate")
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	game.queue_free()
	await process_frame
	OS.delay_msec(120)
	await process_frame
	print("Metro City: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _verify_picker_and_entry() -> bool:
	game.hud._free_drive_button.pressed.emit()
	await process_frame
	var picker := game.hud._pages.get("free_drive_select") as Control
	if not _check(picker != null and picker.is_visible_in_tree(), "Free Drive picker opens"):
		return false
	var choices: Array[Button] = []
	for node_name: String in ["PortAlder", "CopperBasin", "PinePass", "SunlitRoom", "MetroCity", "Garage"]:
		var btn := picker.get_node_or_null(NodePath(node_name)) as Button
		if not _check(btn != null and btn.is_visible_in_tree() and not btn.disabled, "Picker exposes %s" % node_name):
			return false
		_check(Rect2(Vector2.ZERO, picker.size).encloses(btn.get_rect()), "%s fits inside picker" % node_name)
		for prev in choices:
			_check(not prev.get_rect().intersects(btn.get_rect()), "%s and %s do not overlap" % [prev.name, btn.name])
		choices.append(btn)
	await _capture("00-free-drive-picker")
	(picker.get_node("MetroCity") as Button).pressed.emit()
	await _frames(35)
	_check(game.free_drive and game.running and game.track is MetroCity, "Metro City starts Free Drive")
	_check(game.track.name == "MetroCity" and game.track.find_child("MetroCityTerrain", false, false) is MeshInstance3D, "Metro City loads terrain mesh")
	_check(game.car.position.distance_to(CityLayout.SPAWN) < 1.5 and game.car.grounded, "Metro City starts at grounded avenue spawn")
	_check(game.hud._lap.text == "MIDTOWN STRIP", "Starts in Midtown Strip district", {"district": game.hud._lap.text})
	_check(game.hud._map.open_area and game.hud._map.street_lines.size() >= 20, "Minimap draws full avenue and alley network", {"lines": game.hud._map.street_lines.size()})
	var building_count := game.track.get_node("CityBuildings").get_child_count()
	_check(building_count >= 90, "City is densely packed with collidable buildings", {"buildings": building_count})
	await _capture("01-midtown-avenue-spawn")
	var start_pos := game.car.position
	await _accelerate(115)
	_check(start_pos.z - game.car.position.z > 14.0 and game.car.grounded, "Drives smoothly north along Midtown boulevard", {"pos": str(game.car.position)})
	return true


func _verify_signals_and_traffic() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.signal_root.get_child_count() == 64, "All 16 intersections have 4 traffic signal posts", {"posts": actors.signal_root.get_child_count()})
	_check(actors.traffic_cars.size() >= 24, "Active AI traffic fleet populates avenues", {"traffic": actors.traffic_cars.size()})
	var seen_states := {}
	var initial_positions: Array[Vector3] = []
	for c in actors.traffic_cars:
		initial_positions.append(c.pos)
	await _place_at(Vector3(62.4, 0.76, 86.0), 0.0)
	await _capture("02-intersection-traffic-lights")
	for step in range(13):
		seen_states[actors.signal_state(2, 2, "z")] = true
		actors.step_city(1.0, game.car.global_position)
	_check(seen_states.has(CityActors.SignalColor.GREEN) and seen_states.has(CityActors.SignalColor.AMBER) and seen_states.has(CityActors.SignalColor.RED), "Traffic lights cycle cleanly through Green, Amber, and Red", {"states": seen_states.keys()})
	var moved_count := 0
	for i in range(actors.traffic_cars.size()):
		if actors.traffic_cars[i].pos.distance_to(initial_positions[i]) > 3.0:
			moved_count += 1
	_check(moved_count >= 16, "AI traffic vehicles actively drive along city avenues", {"moved": moved_count})
	var stopped_for_red := false
	actors.elapsed = 12.0
	for _frame in range(180):
		actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
		for c in actors.traffic_cars:
			if c.speed < 0.35 and c.braking:
				stopped_for_red = true
				break
		if stopped_for_red:
			break
	_check(stopped_for_red, "AI traffic brakes and stops cleanly for red lights")
	return true


func _verify_parked_cars_and_collision() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.parked_bodies.size() >= 45, "Roadside parked cars line city curbs", {"parked": actors.parked_bodies.size()})
	var clear_of_alleys := true
	for body in actors.parked_bodies:
		var p := Vector2(body.position.x, body.position.z)
		for mid in CityLayout.BLOCK_MIDS:
			if absf(p.x - mid) < 4.5 or absf(p.y - mid) < 4.5:
				clear_of_alleys = false
				break
	_check(clear_of_alleys, "No parked car obstructs an alley entrance")
	var sample_parked := actors.parked_bodies[0]
	for body in actors.parked_bodies:
		if absf(body.position.x - 69.3) < 1.5 and body.position.z > 80.0 and body.position.z < 160.0:
			sample_parked = body
			break
	var approach := sample_parked.position + Vector3(0.0, 0.76, 16.0)
	await _place_at(approach, 0.0)
	await _capture("03-roadside-parking-and-traffic")
	var before_damage := game.car.damage
	await _accelerate(160)
	_check(game.car.damage > before_damage, "Parked roadside cars have solid collision that damages player on impact", {"damage": game.car.damage})
	game.car.repair_damage()
	game.hud.set_free_drive_damage(0.0)
	return true


func _verify_narrow_alleys() -> bool:
	await _place_at(Vector3(-121.25, 0.76, 166.0), 0.0)
	_check(game.hud._lap.text == "OLD TOWN ALLEYS", "Old Town alley shows Old Town Alleys district", {"district": game.hud._lap.text})
	await _capture("04-old-town-alley")
	var start_z := game.car.position.z
	await _accelerate(220)
	_check(start_z - game.car.position.z > 30.0 and absf(game.car.position.x + 121.25) < 3.6 and game.car.grounded, "Drives cleanly through narrow Old Town cobblestone alley", {"pos": str(game.car.position)})
	await _place_at(Vector3(0.0, 0.76, 18.0), 0.0)
	await _capture("05-financial-alley-skybridge")
	var sky_start_z := game.car.position.z
	await _accelerate(210)
	_check(sky_start_z - game.car.position.z > 28.0 and game.car.grounded, "Drives cleanly under Financial Core skybridge alley", {"pos": str(game.car.position)})
	return true


func _verify_pedestrians_and_dodge() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.pedestrians.size() >= 48, "Sidewalks and crosswalks are populated with pedestrians", {"pedestrians": actors.pedestrians.size()})
	var target_ped: Dictionary = actors.pedestrians[0]
	for ped in actors.pedestrians:
		if ped.kind == "crosswalk" and ped.ix == 2 and ped.iz == 2:
			target_ped = ped
			break
	actors.elapsed = 1.0 if target_ped.walk_axis == "z" else 12.0
	var start_p: Vector3 = target_ped.node.position
	for _i in range(90):
		actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
	var walked_dist: float = target_ped.node.position.distance_to(start_p)
	_check(walked_dist > 1.5, "Crosswalk pedestrian advances across zebra crossing on green", {"walked_m": walked_dist})
	var ped_pos: Vector3 = target_ped.node.position
	await _place_at(Vector3(ped_pos.x, 0.76, ped_pos.z + 9.0), 0.0)
	await _capture("06-crosswalk-pedestrians")
	for _i in range(30):
		actors.step_city(1.0 / 60.0, ped_pos + Vector3(0.0, 0.0, 1.5))
	_check((target_ped.dodge as Vector2).length() > 0.4, "Pedestrian sidesteps away when player car gets close", {"dodge": (target_ped.dodge as Vector2).length()})
	return true


func _verify_districts_plaza_and_train() -> bool:
	var city := game.track as MetroCity
	var checks_list := [
		[Vector3(-24.0, 0.76, 33.0), -0.35, "FINANCIAL CORE"],
		[Vector3(-96.0, 0.76, -68.0), 0.0, "UPTOWN PARK"],
		[Vector3(0.0, 0.76, -180.0), 0.0, "TRANSIT QUARTER"],
	]
	for item in checks_list:
		await _place_at(item[0], item[1])
		_check(game.hud._lap.text == item[2], "District updates to %s" % item[2], {"got": game.hud._lap.text})
	await _place_at(Vector3(-24.0, 0.76, 34.0), -0.22)
	await _frames(6)
	_check(city.near_plaza_lookout(game.car.global_position), "Detects proximity to Metro Plaza lookout")
	_check(game.hud._work_button.visible and game.hud._work_button.text.contains("PANORAMA"), "Shows PANORAMA action at Metro Plaza", {"button": game.hud._work_button.text})
	await _capture("07-metro-plaza-lookout")
	game.hud.work_requested.emit()
	await _frames(4)
	_check(game.hud._overlay_kind == "photo" and not game.running, "PANORAMA action opens Photo Mode")
	game.hud.close_orbit()
	await process_frame
	game.start_run()
	await _frames(4)
	var train_x0 := city.actors.train_root.position.x
	for _i in range(120):
		city.actors.step_city(1.0 / 60.0, Vector3(999.0, 0.0, 999.0))
	_check(absf(city.actors.train_root.position.x - train_x0) > 10.0, "Elevated metro train glides across northern viaduct")
	city.actors._train_x = 8.0
	city.actors.train_root.position.x = 8.0
	await _place_at(Vector3(24.0, 0.76, -174.0), 0.35)
	await _capture("08-transit-viaduct-train")
	await _capture_overview()
	return true


func _verify_props_and_restart() -> bool:
	var city := game.track as MetroCity
	var cone := city.road_props[0]
	var prop_start := city._prop_starts[0].origin
	await _place_at(Vector3(prop_start.x, 0.76, prop_start.z + 18.0), 0.0)
	await _accelerate(160)
	_check(cone.broken and cone.global_position.distance_to(prop_start) > 0.4, "Roadwork cone breaks and scatters on impact")
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.restart_requested.emit()
	await _frames(40)
	_check(game.running and game.car.position.distance_to(CityLayout.SPAWN) < 1.5, "Restart returns car to Midtown spawn")
	_check(not cone.broken and cone.global_position.distance_to(prop_start) < 0.4, "Restart restores broken roadwork cone")
	_check(game.car.damage == 0.0 and city.actors.elapsed < 1.5, "Restart clears damage and resets signal timer")
	return true


func _verify_aircraft_taxi() -> bool:
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.selection_requested.emit()
	await process_frame
	await _capture("10-metro-garage-ticket")
	var target := RacingGame.VEHICLE_IDS.find("airfield_plane")
	while game.vehicle_index != target:
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud._drive_button.pressed.emit()
	await _frames(35)
	var before := game.car.global_position
	_check(game.car.is_aircraft and game.car.grounded and before.distance_to(CityLayout.AIRFIELD_SPAWN) < 1.5, "Aircraft spawns grounded on wide western boulevard", {"pos": str(before)})
	await _accelerate(150)
	_check(before.z - game.car.global_position.z > 14.0 and game.car.grounded, "Aircraft taxis cleanly along boulevard", {"dist": before.z - game.car.global_position.z})
	return true


func _capture_overview() -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var saved_cam := game.camera.global_transform
	var saved_fov := game.camera.fov
	game.set_process(false)
	game.camera.fov = 56.0
	game.camera.global_position = Vector3(145.0, 128.0, 175.0)
	game.camera.look_at(Vector3(-12.0, 18.0, -18.0), Vector3.UP)
	await _capture("09-metro-skyline-overview")
	game.camera.global_transform = saved_cam
	game.camera.fov = saved_fov
	game.set_process(true)


func _place_at(pos: Vector3, yaw: float) -> void:
	if not game.running and game._started:
		game.start_run()
	await physics_frame
	game.car.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	game.car.sleeping = false
	game.car.reset_physics_interpolation()
	game._camera_initialized = false
	await _frames(18)


func _accelerate(count: int) -> void:
	if not game.running and game._started:
		game.start_run()
	Input.action_press("accelerate")
	for _i in count:
		if not game.running and game._started:
			game.start_run()
		await physics_frame
	Input.action_release("accelerate")


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _capture(key: String) -> void:
	if pictures_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(pictures_dir.path_join(key + ".png")) == OK, "Saved capture " + key)


func _check(condition: bool, label: String, details: Dictionary = {}) -> bool:
	checks += 1
	if condition:
		print("PASS ", label, " ", details)
	else:
		failures += 1
		push_error("FAIL %s %s" % [label, details])
	return condition
