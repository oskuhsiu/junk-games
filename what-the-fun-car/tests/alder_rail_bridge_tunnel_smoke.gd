extends SceneTree

const RoadDrive := preload("res://scripts/alder_rail_drive.gd")
const RoadLayout := preload("res://scripts/alder_rail_road.gd")
const Driver := preload("res://tools/road_input.gd")

var game: RacingGame
var road: RoadDrive
var route: Curve3D
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for vehicle_id in ["city_hatch", "mobile_crane"]:
		await _enter_from_garage(vehicle_id)
		if road == null:
			quit(1)
			return
		await _verify_map_and_surfaces()
		await _drive_route(vehicle_id + " toward Sunbrook", 1.0)
		var at := route.get_baked_length() - 3.0
		var end := route.sample_baked(at)
		var backward := route.sample_baked(at - 2.0) - end
		game.car.reset_to(Transform3D(Basis.looking_at(backward), end + Vector3.UP * 0.75))
		await _frames(35)
		await _drive_route(vehicle_id + " toward Orchard", -1.0)
		_key(KEY_R)
		await _frames(35)
		_check(game.running and game.track == road and game.car.global_position.distance_to(road.get_spawn_transform().origin) < 0.8, "Restart returns %s to the Orchard Lane spawn" % vehicle_id)
		await _drive_route(vehicle_id + " after restart", 1.0)
		game.queue_free()
		await process_frame
		DirAccess.remove_absolute(game_record_path())
	OS.delay_msec(120)
	await process_frame
	print("Alder Vale bridge and tunnel: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _enter_from_garage(vehicle_id: String) -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.record_path = game_record_path()
	var vehicle_index := RacingGame.VEHICLE_IDS.find(vehicle_id)
	game.vehicle_index = vehicle_index - 1
	root.add_child(game)
	await process_frame
	game.hud.vehicle_requested.emit()
	game.hud._free_drive_button.pressed.emit()
	await process_frame
	_tap(game.hud._pages["free_drive_select"].get_node("AlderValeRailway"))
	road = game.track as RoadDrive
	_check(road != null and game.running and game.free_drive and game.car.vehicle_index == vehicle_index, "Touching Alder Vale in Free Drive uses the selected " + vehicle_id)
	if road == null:
		return
	var points := road.landscape.road.path.get_baked_points()
	var spawn := road.get_spawn_transform().origin
	var east := (points[-1] - points[-2]).normalized()
	route = Curve3D.new()
	route.bake_interval = 2.0
	route.add_point(Vector3(spawn.x, RoadLayout.HEIGHT, spawn.z))
	for point in points:
		route.add_point(point)
	route.add_point(points[-1] + east * 30.0)
	await _frames(35)


func _verify_map_and_surfaces() -> void:
	await physics_frame
	var features := road.landscape.road
	var minimap := game.hud._map
	var mapped := minimap.streets.find(features.map_line)
	_check(mapped >= 0 and minimap.street_lines[mapped].size() == features.path.get_baked_points().size(), "Minimap draws the complete connection between Orchard Lane and Sunbrook Road")
	var approaches_join := true
	for entry: Array in [[features.map_line[0], 1], [features.map_line[-1], 2]]:
		var lane: Array = minimap.streets[entry[1]]
		approaches_join = approaches_join and Geometry2D.get_closest_point_to_segment(entry[0], lane[0], lane[1]).distance_to(entry[0]) < 0.01
	_check(approaches_join, "Both ends of the mapped connector meet existing crossing roads")
	var bridge := features.bridge
	var bore := features.tunnel
	var deck := _ray(bridge * Vector3(0, 4, 0), bridge * Vector3(0, -11, 0))
	var beneath := _ray(bridge * Vector3(0, -0.25, 0), bridge * Vector3(0, -11, 0))
	_check(not deck.is_empty() and absf(deck.position.y - RoadLayout.HEIGHT) < 0.02 and not beneath.is_empty() and beneath.position.y < RoadLayout.HEIGHT - 7.0, "Bridge driving surface spans a physically open gully more than seven metres deep")
	var roof := _ray(bore * Vector3(0, 1.0, 0), bore * Vector3(0, 21.0, 0))
	var hill := _ray(bore * Vector3(0, 32.0, 0), bore * Vector3(0, 10.0, 0))
	_check(not roof.is_empty() and roof.position.y > RoadLayout.HEIGHT + 8.5 and not hill.is_empty() and hill.position.y > roof.position.y + 9.0, "Tunnel has a collidable roof inside a separate hill surface")
	var open_portals := true
	for side: float in [-1.0, 1.0]:
		var beyond := RoadLayout.TUNNEL_HALF_LENGTH + 6.0
		open_portals = open_portals and _ray(bore * Vector3(0.0, 2.0, side * beyond), bore * Vector3(0.0, 2.0, 0.0)).is_empty()
	_check(open_portals, "The two tunnel portals open onto a clear through bore")


func _drive_route(label: String, direction: float) -> void:
	var features := road.landscape.road
	var length := route.get_baked_length()
	var switched := [false, false]
	var target_speed := 11.5
	var max_error := 0.0
	var max_step := 0.0
	var airborne := 0
	var position := game.car.global_position
	var travelled := 0.0
	for frame in range(6200):
		var previous := position
		position = game.car.global_position
		travelled += previous.distance_to(position)
		var offset := route.get_closest_offset(position)
		var center := route.sample_baked(offset)
		var speed := game.car.speed_kph / 3.6
		var aim := route.sample_baked(clampf(offset + direction * (4.5 + speed * 0.50), 0.0, length))
		var displacement := (aim - position).slide(Vector3.UP)
		var curvature := 2.0 * displacement.dot(game.car.global_basis.x) / maxf(displacement.length_squared(), 1.0)
		var steering := clampf(curvature * maxf(speed, 4.0) / 1.05, -1.0, 1.0)
		Input.action_press("accelerate_max", clampf((target_speed - speed) * 0.7, 0.0, 1.0))
		Input.action_press("brake", clampf((speed - target_speed) * 0.3, 0.0, 0.7))
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		max_error = maxf(max_error, (center - position).slide(Vector3.UP).length())
		max_step = maxf(max_step, absf(position.y - previous.y))
		if not game.car.grounded:
			airborne += 1
		for index in 2:
			var landmark: Transform3D = [features.bridge, features.tunnel][index]
			if not switched[index] and absf((landmark.affine_inverse() * position).z) < 2.0:
				await _verify_views(label, landmark, ["bridge", "tunnel"][index])
				switched[index] = true
		if (direction > 0.0 and offset > length - 7.0) or (direction < 0.0 and offset < 8.0):
			break
		if position.y < -1.0 or game.car.damage > 0.0:
			break
		await physics_frame
	Driver.release()
	var reached := route.get_closest_offset(position) > length - 7.0 if direction > 0.0 else route.get_closest_offset(position) < 8.0
	var minimap_position := Vector2(position.x, position.z)
	_check(reached and switched == [true, true] and travelled > length - 20.0 and game.car.damage == 0.0 and airborne <= 3 and max_error < 2.8 and max_step < 0.12,
		"%s drives %.1f m through both landmarks (lateral %.2f m, vertical step %.3f m, %d airborne frames, %.1f%% damage, position %s)" % [label, travelled, max_error, max_step, airborne, game.car.damage * 100.0, position])
	_check(game.hud._map.car_position.distance_to(minimap_position) < 1.0, "The minimap follows the driven route for " + label)


func _verify_views(label: String, landmark: Transform3D, structure: String) -> void:
	if game.camera_mode == 0:
		_tap(game.hud._view_button)
	await _frames(3)
	var chase := game.camera_mode == 1 and game.car.visible and _sees_road(landmark)
	_key(KEY_C)
	await _frames(3)
	var cockpit := game.camera_mode == 0 and not game.car.visible and _sees_road(landmark)
	_check(chase and cockpit, "%s can see the %s road in chase and first person (chase %s, cockpit %s)" % [label, structure, chase, cockpit])


func _sees_road(landmark: Transform3D) -> bool:
	var forward := -landmark.basis.z
	if forward.dot(-game.car.global_basis.z) < 0.0:
		forward = -forward
	var position := game.car.global_position
	var target := Vector3(position.x, RoadLayout.HEIGHT - 0.03, position.z) + forward * 12.0
	var camera := game.camera
	var hit := _ray(camera.global_position, target)
	return not camera.is_position_behind(target) and root.get_visible_rect().has_point(camera.unproject_position(target)) and not hit.is_empty() and hit.position.distance_to(target) < 0.7


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var sight := PhysicsRayQueryParameters3D.create(from, to, 1, [game.car.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(sight)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _tap(button: Button) -> void:
	var event := InputEventScreenTouch.new()
	event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func game_record_path() -> String:
	return OS.get_temp_dir().path_join("alder-rail-bridge-tunnel-%d.cfg" % OS.get_process_id())


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if condition:
		print("PASS ", detail)
	else:
		failures += 1
		push_error(detail)
