extends SceneTree

const Network := preload("res://scripts/alder_rail_network.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const STATION_IDS := ["alder", "orchard", "sunbrook", "meadow", "east", "quay", "pinecross", "lagoon", "kiln", "riverbend", "reed", "quarry"] + Network.UNDERGROUND_STOPS
const CROSSING_IDS := ["alder_ave", "orchard_lane", "sunbrook_rd", "meadow_way", "eastcliff_hwy", "quay_rd", "pine_trail", "valley_rd"]

var game: Node
var failures := 0
var observations: Array[Dictionary] = []
var metrics := {}
var scenario := "Rail alignment"
var record_path := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	_verify_alignment()
	_verify_stations_and_crossings()
	_verify_turnouts()
	_verify_long_running_routes()
	_verify_look()
	await _verify_game()
	OS.delay_msec(120)
	await process_frame
	var report := FileAccess.open("res://build/railway-smoke.json", FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"failures": failures, "metrics": metrics, "observations": observations}, "\t"))
	report.close()
	print("Railway metrics: ", JSON.stringify(metrics))
	print("%s Alder Vale Railway: %d observations, %d failures" % ["PASS" if failures == 0 else "FAIL", observations.size(), failures])
	quit(0 if failures == 0 else 1)


func _verify_alignment() -> void:
	var network := Network.new()
	_check(network.curves.size() == 18 and network.selected.size() == 12, "Eighteen alignments connect twelve independent turnouts")
	var total := 0.0
	var maximum_heading := 0.0
	for edge in network.curves.size():
		var curve := network.curves[edge]
		var length := network.lengths[edge]
		total += length
		var start := network.edge_frame(edge, 0.0)
		var end := network.edge_frame(edge, length)
		_check(start.origin.distance_to(network.junction_position(network.EDGE_START[edge])) < 0.001 and end.origin.distance_to(network.junction_position(network.EDGE_END[edge])) < 0.001, "Rail endpoints meet their switch coordinates", {"edge": edge})
		var height_error := 0.0
		for point in curve.get_baked_points():
			height_error = maxf(height_error, absf(point.y - 0.32))
		if edge == network.METRO_EDGE:
			_check(absf(height_error - 7.32) < 0.002, "Connected metro descends to Y -7 m", {"height_error_m": height_error})
		elif edge == network.OVERPASS_EDGE:
			_check(absf(height_error - network.OVERPASS_RAISE) < 0.002, "The upper rail rises to clear both open metro cuts", {"height_error_m": height_error})
		else:
			_check(height_error < 0.0001, "Surface track stays level at 0.32 m", {"edge": edge, "height_error_m": height_error})
		var last := start
		for metre in range(1, floori(length) + 1):
			var current := network.edge_frame(edge, float(metre))
			maximum_heading = maxf(maximum_heading, rad_to_deg(last.basis.z.angle_to(current.basis.z)))
			last = current
	_check(total >= 13000.0 and total <= 15000.0, "The unique connected track spans approximately 14 km", {"total_m": total})
	_check(maximum_heading < 5.0, "Curves turn by less than five degrees per metre", {"maximum_deg": maximum_heading})
	var diamonds := network.find_diamond_crossings()
	_check(diamonds.size() == 8, "Eight distinct at-grade rail diamonds exclude underground crossings")
	var minimum_angle := 90.0
	for crossing in diamonds:
		var first := network.edge_frame(crossing.edge_a, crossing.dist_a)
		var second := network.edge_frame(crossing.edge_b, crossing.dist_b)
		var angle := rad_to_deg(acos(clampf(absf(first.basis.z.dot(second.basis.z)), 0.0, 1.0)))
		minimum_angle = minf(minimum_angle, angle)
		_check(absf(first.origin.y - second.origin.y) < 0.25, "Diamond rails occupy the same vertical layer", {"edge_a": crossing.edge_a, "edge_b": crossing.edge_b})
		_check(first.origin.distance_to(crossing.position) < 0.08 and second.origin.distance_to(crossing.position) < 0.08 and angle > 20.0, "Rail alignments intersect cleanly at grade", {"edge_a": crossing.edge_a, "edge_b": crossing.edge_b, "angle_deg": angle})
		for reverse in [false, true]:
			for side: String in ["a", "b"]:
				var edge: int = crossing["edge_" + side]
				var metres: float = crossing["dist_" + side]
				var sign_of_travel := -1.0 if reverse else 1.0
				_place_network(network, edge, metres - 8.0 * sign_of_travel)
				var stayed_on_edge := true
				for step in 16:
					network.move_train(sign_of_travel)
					stayed_on_edge = stayed_on_edge and network.edge_at() == edge
				_check(stayed_on_edge, "Travel across a diamond holds the current edge", {"edge": edge, "reverse": reverse})
	metrics.merge({"total_unique_track_m": total, "diamond_crossings": diamonds.size(), "junctions": network.JUNCTIONS.size(), "edges": network.curves.size(), "min_diamond_angle_deg": minimum_angle, "max_curve_heading_deg_per_m": maximum_heading})


func _verify_stations_and_crossings() -> void:
	scenario = "Station and road placement"
	var network := Network.new()
	var diamonds := network.find_diamond_crossings()
	_check(network.stations.map(func(station: Network.Station) -> String: return station.id) == STATION_IDS, "The eighteen service stops are present in order")
	_check(network.crossings.map(func(crossing: Network.LevelCrossingDef) -> String: return crossing.id) == CROSSING_IDS, "The eight level crossings are present in order")
	_check(network.location_at() == Vector2(0, network.stations[0].stop_m), "The stopped train spawns at Alder Vale")
	_check(network.next_station(false).station_id == "orchard" and network.next_station(true).station_id == "lagoon", "Default previews lead to Orchard and Heron Bay")
	_check(network.throw_points(false) == 0 and network.next_station(false).station_id == "kiln", "West Point reroutes the next stop to Kiln Works")
	_check(network.throw_points(true) == 7 and network.next_station(true).station_id == "riverbend", "Harbour West reroutes reverse service to Riverbend")
	var station_positions: Array[Vector3] = []
	for station in network.stations:
		var at := network.edge_frame(station.edge, station.stop_m).origin
		station_positions.append(at)
		for destination in station.initial_destinations + station.refill_destinations:
			_check(destination in STATION_IDS, "Passenger destination has a station", {"from": station.id, "to": destination})
		var nearest_point := INF
		var nearest_diamond := INF
		var nearest_road := INF
		for point in network.JUNCTIONS:
			nearest_point = minf(nearest_point, at.distance_to(point))
		for diamond in diamonds:
			if absf(at.y - diamond.position.y) < 2.0:
				nearest_diamond = minf(nearest_diamond, at.distance_to(diamond.position))
		for crossing in network.crossings:
			var road_position := network.edge_frame(crossing.edge, crossing.distance_m).origin
			if absf(at.y - road_position.y) < 2.0:
				nearest_road = minf(nearest_road, at.distance_to(road_position))
		_check(nearest_point >= 55.0 and nearest_diamond >= 45.0 and nearest_road >= 55.0, "Station is clear of junctions and both crossing types", {"station": station.id, "junction_m": nearest_point, "diamond_m": nearest_diamond, "road_m": nearest_road})
	var minimum_road_clearance := INF
	for crossing in network.crossings:
		var frame := network.edge_frame(crossing.edge, crossing.distance_m)
		var at := frame.origin
		var nearest_point := INF
		var nearest_diamond := INF
		var nearest_station := INF
		for point in network.JUNCTIONS:
			nearest_point = minf(nearest_point, at.distance_to(point))
		for diamond in diamonds:
			nearest_diamond = minf(nearest_diamond, at.distance_to(diamond.position))
		for station in station_positions:
			if absf(at.y - station.y) < 2.0:
				nearest_station = minf(nearest_station, at.distance_to(station))
		_check(nearest_point >= 65.0 and nearest_diamond >= 50.0 and nearest_station >= 75.0, "Road deck is clear of stations and rail junctions", {"crossing": crossing.id, "junction_m": nearest_point, "diamond_m": nearest_diamond, "station_m": nearest_station})
		var nearest_track := INF
		var extent := crossing.road_length * 0.5 + 5.2
		for step in 41:
			var along := lerpf(-extent, extent, step / 40.0)
			for across: float in [-4.65, 0.0, 4.65]:
				var point := frame * Vector3(along, 0.0, across)
				for edge in network.curves.size():
					if edge != crossing.edge:
						var nearest := network.curves[edge].get_closest_point(point)
						if absf(nearest.y - point.y) < 2.0:
							nearest_track = minf(nearest_track, nearest.distance_to(point))
		minimum_road_clearance = minf(minimum_road_clearance, nearest_track)
		_check(nearest_track >= 10.0, "The entire traffic corridor stays clear of neighboring tracks", {"crossing": crossing.id, "clearance_m": nearest_track})
		for reverse in [false, true]:
			_place_network(network, crossing.edge, crossing.distance_m + (120.0 if reverse else -90.0))
			var distance := 120.0 if reverse else 90.0
			_check(is_equal_approx(network.crossing_ahead_distance(crossing.edge, crossing.distance_m, reverse, distance + 0.01), distance) and is_inf(network.crossing_ahead_distance(crossing.edge, crossing.distance_m, reverse, distance - 0.01)), "Approach distance respects direction and range", {"crossing": crossing.id, "reverse": reverse})
	metrics.merge({"stations": network.stations.size(), "level_crossings": network.crossings.size(), "min_road_clearance_m": minimum_road_clearance})

	network.reset()
	var orchard_lane := network.crossings[1]
	network.move_train(107.0)
	var committed := network._route.duplicate()
	network.selected[0] = true
	_check(network.next_station(false).station_id == "orchard" and is_equal_approx(network.crossing_ahead_distance(orchard_lane.edge, orchard_lane.distance_m, false, 500.0), orchard_lane.distance_m + 3.0), "Station and crossing previews follow the committed route")
	for iteration in 20:
		network.next_station(false)
		network.next_station(true)
	_check(committed == network._route and network.selected[0], "Previewing destinations never changes route or point state")


func _verify_turnouts() -> void:
	scenario = "Facing, trailing, occupied and retraced turnouts"
	var network := Network.new()
	network.set_consist_extents(42.5, 6.0)
	for point in network.JUNCTIONS.size():
		var split := network.JUNCTION_IS_SPLIT[point]
		var trunk := network.JUNCTION_TRUNK[point]
		var branches := network.branch_edges(point)
		var facing_direction := 1.0 if split else -1.0
		var junction_m := network.lengths[trunk] if split else 0.0
		var trunk_tangent := network.edge_frame(trunk, junction_m).basis.z
		for alternate in [false, true]:
			var branch := branches.y if alternate else branches.x
			var branch_junction_m := 0.0 if split else network.lengths[branch]
			var data := {"point": point, "branch": branch, "reverse": not split}
			_check(trunk_tangent.angle_to(network.edge_frame(branch, branch_junction_m).basis.z) < 0.0001, "Trunk and branch have matching endpoint tangents", data)
			network.selected.fill(false)
			_place_network(network, trunk, junction_m - facing_direction * 60.0)
			var target := network.upcoming(not split)
			_check(target.id == point and target.branch == branches.x and is_equal_approx(float(target.distance), 60.0), "Facing approach finds the correct default branch", data)
			if alternate:
				_check(network.throw_points(not split) == point and network.upcoming(not split).branch == branch, "Facing turnout selects its alternate branch", data)
			var start := network.pose_at()
			var last := start
			var maximum_step := 0.0
			var maximum_heading := 0.0
			for metre in 61:
				network.move_train(facing_direction)
				var current := network.pose_at()
				maximum_step = maxf(maximum_step, current.origin.distance_to(last.origin))
				maximum_heading = maxf(maximum_heading, last.basis.z.angle_to(current.basis.z))
				last = current
			_check(network.edge_at() == branch and maximum_step < 1.02 and maximum_heading < deg_to_rad(5.0), "Consist takes the selected way with continuous heading", data)
			var occupied_offset := -network.rear_extent if split else network.front_extent
			var protected_pose := network.pose_at(occupied_offset)
			_check(network._point_occupied(point) and network.throw_points(not split) != point and network.selected[point] == alternate, "An occupied turnout is locked while the next one remains available", data)
			_check(network.pose_at(occupied_offset).is_equal_approx(protected_pose), "A throw leaves the occupying end of the train on its rails", data)
			network.move_train(-61.0 * facing_direction)
			_check(network.pose_at().is_equal_approx(start), "Reversal retraces the physical turnout", data)
			network.move_train(114.0 * facing_direction)
			_check(network.edge_at(occupied_offset) == branch and not network._point_occupied(point), "The lengthened consist clears the turnout on the selected branch", data)
			network.selected[point] = not alternate
			_place_network(network, branch, branch_junction_m + facing_direction * 65.0)
			network.move_train(-64.0 * facing_direction)
			_check(network._point_occupied(point) and network.selected[point] == alternate, "Wheels align a trailing turnout to the branch under the train", data)
			network.move_train(-2.0 * facing_direction)
			_check(network.edge_at() == trunk, "Trailing turnout joins its trunk", data)


func _verify_long_running_routes() -> void:
	scenario = "Sustained railway traversal"
	for reverse in [false, true]:
		var network := Network.new()
		network.set_consist_extents(42.5, 6.0)
		var direction := -1.0 if reverse else 1.0
		var visited := {}
		var maximum_step := 0.0
		var maximum_off_rail := 0.0
		var last := network.pose_at()
		var last_changed := -1
		for step in 12000:
			var next := network.upcoming(reverse)
			if next.distance < 60.0 and next.distance > 48.0 and next.id != last_changed:
				last_changed = network.throw_points(reverse)
			elif next.distance > 100.0:
				last_changed = -1
			network.move_train(direction * 5.0)
			var pose := network.pose_at()
			visited[network.edge_at()] = true
			maximum_step = maxf(maximum_step, pose.origin.distance_to(last.origin))
			last = pose
			if step % 25 == 0:
				for offset: float in [-42.5, -24.0, -12.0, 0.0, 6.0]:
					var sample := network.pose_at(offset)
					var curve := network.curves[network.edge_at(offset)]
					maximum_off_rail = maxf(maximum_off_rail, curve.get_closest_point(sample.origin).distance_to(sample.origin))
		_check(visited.size() == 18, "Sustained traversal visits every edge", {"reverse": reverse, "visited_edges": visited.keys(), "travel_m": 60000})
		_check(maximum_step < 5.02 and maximum_off_rail < 0.02, "Train extremities stay on connected rails over 60 km", {"reverse": reverse, "maximum_step_m": maximum_step, "maximum_off_rail_m": maximum_off_rail})


func _place_network(network: Network, edge: int, metres: float) -> void:
	network._route.assign([edge])
	network._index = 0
	network._distance = metres
	network.set_consist_extents(network.rear_extent, network.front_extent)


func _verify_look() -> void:
	scenario = "Gravity scenery looking"
	var look_script: Script = load("res://scripts/alder_rail_look.gd")
	if look_script == null:
		_check(false, "The dedicated gravity scenery controller loads")
		return
	var neutral := Vector3(0, -8, -5).normalized() * 9.81
	for opposite in [false, true]:
		var look: RefCounted = look_script.new()
		var gravity := _opposite_gravity(neutral, opposite)
		_sample_look(look, gravity, opposite)
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "First valid posture centres the scenic view", {"opposite_bottom": opposite})
		for angle in [-20.0, 20.0]:
			_sample_look(look, _opposite_gravity(neutral.rotated(Vector3.BACK, deg_to_rad(angle)), opposite), opposite)
			_check(look.yaw * angle > 0.01, "Tilting toward either hand looks to the same scenery side", {"opposite_bottom": opposite, "tilt_deg": angle, "yaw_deg": rad_to_deg(look.yaw)})
		_sample_look(look, gravity, opposite)
		var raised := neutral.rotated(Vector3.RIGHT, deg_to_rad(-15.0))
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		_check(look.pitch > deg_to_rad(2.0), "Raising the held viewing direction looks toward the sky", {"opposite_bottom": opposite, "pitch_deg": rad_to_deg(look.pitch)})
		var lowered := neutral.rotated(Vector3.RIGHT, deg_to_rad(15.0))
		_sample_look(look, _opposite_gravity(lowered, opposite), opposite)
		_check(look.pitch < deg_to_rad(-2.0), "Lowering the held viewing direction looks toward the rails", {"opposite_bottom": opposite, "pitch_deg": rad_to_deg(look.pitch)})
		var before := Vector2(look.yaw, look.pitch)
		_sample_look(look, Vector3(0, 0, -9.81), opposite)
		_check(before.distance_to(Vector2(look.yaw, look.pitch)) < 0.001, "A flat tablet holds the last usable view", {"opposite_bottom": opposite})
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		look.center()
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "Centre view immediately recentres the camera")
		_sample_look(look, _opposite_gravity(raised, opposite), opposite)
		_check(absf(look.yaw) < 0.001 and absf(look.pitch) < 0.001, "Recentring stores the current physical posture")
		for turning_direction: float in [-1.0, 1.0]:
			look = look_script.new()
			_sample_look(look, gravity, opposite)
			var turn_rate := gravity.normalized() * deg_to_rad(10.0) * turning_direction
			for frame in range(120):
				look.sample_gravity(gravity, turn_rate, opposite, 1.0 / 60.0)
			_check(look.yaw * turning_direction > deg_to_rad(15.0), "Turning the tablet around gravity pans the view without needing a steering tilt", {"opposite_bottom": opposite, "direction": turning_direction, "yaw_deg": rad_to_deg(look.yaw)})
			look.center()
			var residual_drift := gravity.normalized() * deg_to_rad(0.1)
			for frame in range(120):
				look.sample_gravity(gravity, residual_drift, opposite, 1.0 / 60.0)
			_check(absf(look.yaw) < 0.001, "A stationary gyro noise floor does not accumulate camera drift", {"opposite_bottom": opposite})
	var motion := MotionControls.new()
	for sample in [[119.0, false], [120.0, false], [121.0, true], [90.0, true], [60.0, true], [59.0, false]]:
		var angle := deg_to_rad(float(sample[0]))
		motion.update_from_gravity(Vector3(sin(angle), -cos(angle), 0) * 9.81)
		_check(motion.opposite_bottom == sample[1], "The existing landscape edge follows the strict 120 degree rule", {"angle_deg": sample[0]})


func _sample_look(look: RefCounted, gravity: Vector3, opposite: bool) -> void:
	for frame in range(180):
		look.sample_gravity(gravity, Vector3.ZERO, opposite, 1.0 / 60.0)


func _opposite_gravity(gravity: Vector3, opposite: bool) -> Vector3:
	return Vector3(-gravity.x, -gravity.y, gravity.z) if opposite else gravity


func _verify_game() -> void:
	scenario = "Real Garage railway lifecycle"
	game = load("res://scenes/main.tscn").instantiate()
	record_path = "res://build/railway-smoke-%d.cfg" % OS.get_process_id()
	game.record_path = record_path
	root.add_child(game)
	await _frames(2)
	game.hud.vehicle_requested.emit()
	game.hud.course_requested.emit()
	var selection := Vector3i(game.course_index, game.vehicle_index, game.event_index)
	var course_fog: float = game._environment.fog_density
	var course_shadow: float = game._sun.directional_shadow_max_distance
	var railway_button: Button = game.hud._railway_button
	_tap(railway_button)
	_check(game.hud.is_choosing_railway() and game.railway == null, "The Garage Railway button opens train selection")
	_key(KEY_ESCAPE)
	_check(game.hud._overlay_kind == "start" and railway_button.has_focus(), "Escape restores Garage focus to Railway")
	var built_at := Time.get_ticks_usec()
	game.hud.railway_requested.emit()
	var builds_ms: Array[float] = [(Time.get_ticks_usec() - built_at) / 1000.0]
	await _frames(3)
	var rail: Node = game.railway
	_check(rail != null and rail.train_id == Stock.TrainId.ALDER_27, "Direct railway signal boards the default Alder Vale 27")
	if rail == null:
		game.queue_free()
		return
	var spawn: Transform3D = rail.network.pose_at()
	_check(not rail.paused and not rail.reverse and is_zero_approx(rail.speed_mps), "The train begins stopped and faces forward")
	_check(rail.camera.far == 3200.0 and is_equal_approx(game._environment.fog_density, 0.00045) and is_equal_approx(game._sun.directional_shadow_max_distance, 220.0), "Railway enters with clear daylight and distant visibility")
	var map: Control = rail.hud.get_node("RailDeck/RailMap")
	_check(map.size == Vector2(300, 196) and map.station_positions.size() == 18 and map.point_positions.size() == 12 and map.projected_lines.size() == 18 and map.crossing_positions.size() == 8, "The 300 by 196 map plots all eighteen stations and the connected network")
	await _verify_train_notches(rail, spawn)
	await _verify_passenger_loop(rail)
	await _verify_road_animation(rail)
	await _verify_fleet(rail)
	_verify_camera(rail)
	rail.hud.garage_requested.emit()
	await _frames(3)
	_check(game.railway == null and not game.running and not game.free_drive, "Garage action exits the railway to road event selection")
	_check(Vector3i(game.course_index, game.vehicle_index, game.event_index) == selection, "Returning preserves the selected road car, course and event")
	_check(is_equal_approx(game._environment.fog_density, course_fog) and is_equal_approx(game._sun.directional_shadow_max_distance, course_shadow), "Garage restores the selected course lighting")

	scenario = "Garage train choices"
	for id in Stock.train_count():
		_tap(railway_button)
		var picker: Button = game.hud._rail_train_button
		_check(game.hud.is_choosing_railway() and picker.has_focus(), "Railway settings focus the train picker", {"id": id})
		for selection_step in Stock.train_count():
			if game.hud.selected_train_id == id:
				break
			_tap(picker)
		_check(game.railway == null and game.hud.selected_train_id == id, "Train picker selects without launching", {"id": id})
		built_at = Time.get_ticks_usec()
		_tap(game.hud._rail_launch_button)
		builds_ms.append((Time.get_ticks_usec() - built_at) / 1000.0)
		await _frames(2)
		rail = game.railway
		_check(rail != null and rail.train_id == id and game.hud.selected_train_id == id, "Garage launch boards the selected train", {"id": id})
		if rail == null:
			break
		_check(rail.service.onboard.is_empty() and rail.service.fare_total == 0 and rail.drive_notch == 0 and rail.service.phase == rail.Service.Phase.CLOSED, "Each launch starts a fresh passenger operation", {"id": id})
		rail.hud.garage_requested.emit()
		await _frames(2)
	metrics["railway_build_ms"] = builds_ms
	_check(float(builds_ms.max()) < 1000.0, "Every headless railway build completes in less than a second", {"builds_ms": builds_ms})
	game.hud.free_drive_requested.emit()
	await _frames(3)
	_check(game.free_drive and game.running and game.railway == null, "Existing Free Drive still enters the open car map")
	game.queue_free()
	await _frames(2)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)


func _verify_camera(rail: Node) -> void:
	scenario = "Railway camera"
	rail.hud.restart_requested.emit()
	var zoom_out: Button = rail.hud.get_node("RailDeck/ZoomOut")
	var zoom_in: Button = rail.hud.get_node("RailDeck/ZoomIn")
	_check(is_equal_approx(rail.chase_zoom, 1.0) and zoom_in.visible and zoom_out.visible and not zoom_in.disabled and not zoom_out.disabled, "Chase view begins at default zoom with active zoom controls")
	var default_local: Vector3 = rail.stock.tail_car.to_local(rail.camera.global_position)
	_check(default_local.length() < 20.0 and default_local.y > 5.0 and default_local.z > rail.network.REAR_EXTENT + rail.Stock.COACH_OFFSET, "Default chase view sits closer than the old offset while staying above and behind the coach", {"local": str(default_local)})
	_tap(zoom_in)
	var nearer_zoom: float = rail.chase_zoom
	var nearer_local: Vector3 = rail.stock.tail_car.to_local(rail.camera.global_position)
	_check(nearer_zoom < 1.0 and nearer_local.length() < default_local.length(), "Zoom-in button pulls the chase camera closer", {"zoom": nearer_zoom})
	_tap(zoom_out)
	_check(is_equal_approx(rail.chase_zoom, 1.0), "Zoom-out button steps back to the default chase distance", {"zoom": rail.chase_zoom})
	for step in 8:
		_tap(zoom_in)
	var min_local: Vector3 = rail.stock.tail_car.to_local(rail.camera.global_position)
	_check(is_equal_approx(rail.chase_zoom, rail.CHASE_ZOOM_MIN) and zoom_in.disabled and not zoom_out.disabled and min_local.y > 5.0 and min_local.z > rail.network.REAR_EXTENT + rail.Stock.COACH_OFFSET, "Maximum zoom-in clamps cleanly without clipping the train", {"zoom": rail.chase_zoom, "local": str(min_local)})
	for step in 12:
		_tap(zoom_out)
	var max_local: Vector3 = rail.stock.tail_car.to_local(rail.camera.global_position)
	_check(is_equal_approx(rail.chase_zoom, rail.CHASE_ZOOM_MAX) and zoom_out.disabled and not zoom_in.disabled and max_local.length() > default_local.length(), "Maximum zoom-out clamps and disables further zoom-out", {"zoom": rail.chase_zoom, "local": str(max_local)})
	_key(KEY_EQUAL)
	var after_plus: float = rail.chase_zoom
	_key(KEY_MINUS)
	_check(after_plus < rail.CHASE_ZOOM_MAX and is_equal_approx(rail.chase_zoom, rail.CHASE_ZOOM_MAX), "Keyboard plus and minus zoom the chase camera", {"after_plus": after_plus, "after_minus": rail.chase_zoom})
	rail._set_chase_zoom(1.0)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	var after_wheel_up: float = rail.chase_zoom
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(after_wheel_up < 1.0 and is_equal_approx(rail.chase_zoom, 1.0), "Mouse wheel zooms the chase camera in and out", {"wheel_up": after_wheel_up, "wheel_down": rail.chase_zoom})
	var magnify := InputEventMagnifyGesture.new()
	magnify.factor = 1.25
	root.push_input(magnify, true)
	var after_magnify: float = rail.chase_zoom
	_check(is_equal_approx(after_magnify, 0.8), "Trackpad magnify gesture zooms the chase camera", {"zoom": after_magnify})
	_touch(11, Vector2(540, 420), true)
	_touch(12, Vector2(740, 420), true)
	_drag(12, Vector2(640, 420))
	var after_pinch_out: float = rail.chase_zoom
	_drag(12, Vector2(840, 420))
	var after_pinch_in: float = rail.chase_zoom
	_touch(11, Vector2(540, 420), false)
	_touch(12, Vector2(840, 420), false)
	_check(after_pinch_out > after_magnify and after_pinch_in < after_pinch_out, "Two-finger pinch zooms the chase camera out and in", {"pinch_out": after_pinch_out, "pinch_in": after_pinch_in})
	var saved_zoom: float = rail.chase_zoom
	var cab_before: bool = rail.cab_view
	rail.hud.view_requested.emit()
	_check(rail.cab_view != cab_before and not zoom_in.visible and not zoom_out.visible, "View action switches to cab and hides chase zoom controls")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_key(KEY_MINUS)
	_check(is_equal_approx(rail.chase_zoom, saved_zoom), "Zoom input leaves chase zoom unchanged while in cab view")
	rail.hud.view_requested.emit()
	_check(not rail.cab_view and zoom_in.visible and zoom_out.visible and is_equal_approx(rail.chase_zoom, saved_zoom), "Returning to chase view restores zoom controls and saved distance")
	rail.set_paused(true)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(is_equal_approx(rail.chase_zoom, saved_zoom), "Paused state ignores chase zoom input")
	rail.set_paused(false)
	rail.hud.horn_requested.emit()
	rail.hud.center_requested.emit()
	rail.hud.restart_requested.emit()
	_check(is_equal_approx(rail.chase_zoom, 1.0), "Restart restores default chase zoom")
	rail.set_process(false)
	rail.set_physics_process(false)
	rail.controls.visual_roll = 0.0
	for reverse_view in [false, true]:
		rail.reverse = reverse_view
		for cab_view in [false, true]:
			if rail.cab_view != cab_view:
				rail.hud.view_requested.emit()
			rail.look.yaw = 0.0
			rail.look.pitch = 0.0
			rail._update_camera()
			var neutral_camera: Basis = rail.camera.global_basis
			var camera_case := {"reverse": reverse_view, "cab_view": cab_view}
			rail.look.yaw = deg_to_rad(25.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.x) > 0.3, "Positive scenery yaw turns the camera toward the right", camera_case)
			rail.look.yaw = deg_to_rad(-25.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.x) < -0.3, "Negative scenery yaw turns the camera toward the left", camera_case)
			rail.look.yaw = 0.0
			rail.look.pitch = deg_to_rad(20.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.y) > 0.3, "Positive scenery pitch raises the camera", camera_case)
			rail.look.pitch = deg_to_rad(-20.0)
			rail._update_camera()
			_check((-rail.camera.global_basis.z).dot(neutral_camera.y) < -0.3, "Negative scenery pitch lowers the camera", camera_case)
	rail.set_process(true)
	rail.set_physics_process(true)


func _verify_fleet(rail: Node) -> void:
	scenario = "Selectable rolling stock"
	var limits := [126.0, 140.0, 140.0, 150.0, 65.0]
	var speed_results := {}
	for id in [Stock.TrainId.PUYUMA, Stock.TrainId.TAROKO, Stock.TrainId.EMU3000, Stock.TrainId.METRO_EMU3000, Stock.TrainId.ALDER_27]:
		var spec := Stock.train_spec(id)
		rail._restart()
		rail._toggle_doors()
		var phase: int = rail.service.phase
		var position: Vector2 = rail.network.location_at()
		rail.set_paused(true)
		var button: Button = rail.hud._train_buttons[id]
		_tap(button)
		var stock: Stock = rail.stock
		var data := {"id": id, "train": spec.name}
		_check(rail.train_id == id and stock.train_id == id and rail.hud._train_id == id and rail.paused, "Pause card selects the requested train and keeps the game paused", data)
		_check(rail.network.location_at() == position and rail.service.phase == phase and rail.network.front_extent == spec.front_extent and rail.network.rear_extent == spec.rear_extent, "Swap retains track position and service state and reserves the new footprint", data)
		_check(stock.cars.size() == spec.cars and stock.bogies.size() == spec.cars * 2 and stock._couplers.size() == spec.cars - 1 and stock.tail_car == stock.cars.back(), "Cars, bogies, tail and gangways form the selected consist", data)
		var all_open := stock._service_doors.size() >= 1
		for door in stock._service_doors:
			all_open = all_open and is_equal_approx(door.position.z, float(door.get_meta("closed_z")) + 0.88)
		_check(all_open and stock.door_sill.position == Stock.SERVICE_DOOR_SILL and stock.door_sill.get_parent() == stock.coach, "Every service door opens by 0.88 m on swap and the coach sill keeps its exact position", data)
		rail.set_paused(false)
		rail._toggle_doors()
		for station in rail.network.stations:
			_place_network(rail.network, station.edge, station.stop_m)
			rail._sync_train()
			rail._toggle_doors()
			_check(rail.service.boarding_aligned and rail.service.current_station_id == station.id, "The selected coach door aligns with the station queue", {"id": id, "station": station.id})
			rail._toggle_doors()
		rail.network.reset()
		rail.network.throw_points(false)
		rail.network.move_train(124.0)
		rail._sync_train()
		_check(rail.network.edge_at() == 2 and rail.network.edge_at(-rail.network.rear_extent) == 0 and _stock_on_rails(rail), "The articulated consist follows the selected turnout while spanning both edges", data)
		var diamonds: Array[Dictionary] = rail.network.find_diamond_crossings()
		var diamond: Dictionary = diamonds[0]
		_place_network(rail.network, diamond.edge_a, diamond.dist_a - 5.0)
		for metre in 11:
			rail.network.move_train(1.0)
			rail._sync_train()
		_check(rail.network.edge_at() == diamond.edge_a and _stock_on_rails(rail), "The articulated consist keeps its own rails across a diamond", data)
		if id != Stock.TrainId.ALDER_27:
			_place_network(rail.network, 0, rail.network.lengths[0] * 0.5 - 32.0)
			for tick in 25:
				stock.update_pose(rail.network, 28.0)
			var body := stock.locomotive.get_node("CarBodyPivot") as Node3D
			var inward: Vector3 = (rail.network.pose_at(3.45).origin + rail.network.pose_at(-3.45).origin) * 0.5 - rail.network.pose_at().origin
			var tilt := absf(body.rotation.z)
			_check((tilt > deg_to_rad(0.15) and tilt <= deg_to_rad(5.5) + 0.00001 and body.global_basis.y.dot(inward) > 0.0) if spec.tilting else is_zero_approx(tilt), "Express banking matches the train design and points inward on the curve", {"id": id, "tilt_deg": rad_to_deg(tilt)})
			stock.update_pose(rail.network)
			_check(is_zero_approx(body.rotation.z), "The body is level at a standstill", data)
		rail._restart()
		rail.set_drive_notch(8)
		await _frames(1240)
		var speed: float = rail.speed_mps * 3.6
		speed_results[spec.key] = speed
		_check(is_equal_approx(speed, limits[id]), "Full power reaches the selected train's top speed", {"id": id, "speed_kph": speed})
	metrics["top_speed_kph"] = speed_results
	rail._restart()


func _stock_on_rails(rail: Node) -> bool:
	var stock: Stock = rail.stock
	for index in stock.bogies.size():
		var offset := stock._bogie_offsets[index]
		var frame: Transform3D = rail.network.pose_at(offset)
		var curve: Curve3D = rail.network.curves[rail.network.edge_at(offset)]
		if not stock.bogies[index].global_transform.is_equal_approx(frame) or curve.get_closest_point(stock.bogies[index].global_position).distance_to(stock.bogies[index].global_position) >= 0.02:
			return false
	return true


func _verify_road_animation(rail: Node) -> void:
	scenario = "Level crossing signals and traffic"
	rail._restart()
	var system: Crossings = rail.crossings
	_check(system.crossings.size() == 8, "All eight level crossings exist in the playable scene")
	var crossing: Dictionary = system.crossings[0]
	var definition: Network.LevelCrossingDef = crossing.definition
	var approach: Dictionary = crossing.vehicles[0]
	var clearing: Dictionary = crossing.vehicles[1]
	_place_network(rail.network, definition.edge, definition.distance_m - 160.0)
	system.reset(rail.network)
	await _frames(2)
	_check(crossing.phase == Crossings.Phase.OPEN and not system._bell.playing, "Beyond the trigger radius the road is open and the bell is silent")
	system.update_crossings(1.0 / 60.0, rail.network, 40.0, false, true)
	_check(crossing.phase == Crossings.Phase.WARNING, "A fast train starts the warning beyond the minimum trigger range")
	system.reset(rail.network)
	approach.road_offset = -20.0
	approach.speed = 8.8
	clearing.road_offset = 2.0
	clearing.speed = 2.0
	rail.network.move_train(40.0)
	await _frames(2)
	_check(crossing.phase == Crossings.Phase.WARNING and crossing.arm_fraction > 0.0 and system._bell.playing, "An approaching train starts the warning lamps, gate and bell")
	var lamp: StandardMaterial3D = crossing.lamps[0]
	var first_color := lamp.albedo_color
	var frozen := [system.clock, crossing.clock, crossing.arm_fraction, approach.road_offset, clearing.road_offset, first_color]
	rail.set_paused(true)
	await _frames(36)
	_check(frozen == [system.clock, crossing.clock, crossing.arm_fraction, approach.road_offset, clearing.road_offset, lamp.albedo_color] and system._bell.stream_paused, "Pause freezes lamps, gates, traffic and bell")
	rail.set_paused(false)
	await _frames(23)
	_check(lamp.albedo_color != first_color and lamp.albedo_color != crossing.lamps[1].albedo_color, "The two red lamps alternate on the 0.36-second cadence")
	await _frames(130)
	_check(crossing.phase == Crossings.Phase.CLOSED and crossing.arm_fraction == 1.0 and is_zero_approx(crossing.arms[0].rotation.z) and is_zero_approx(crossing.arms[1].rotation.z), "Both boom gates lower to horizontal")
	_check(approach.road_offset <= -9.5 and is_zero_approx(approach.speed), "An approaching driver stops with the car behind the stop line")
	_check(clearing.road_offset < -8.5 and clearing.speed > 2.0, "A car already in the crossing accelerates clear of the rails")
	rail.set_drive_notch(8)
	var occupied := false
	var reopened := false
	for frame in 1400:
		await physics_frame
		var distance: float = rail.network.consist_distance_to(definition.edge, definition.distance_m)
		if is_zero_approx(distance):
			occupied = occupied or crossing.phase == Crossings.Phase.CLOSED
		if crossing.phase == Crossings.Phase.REOPENING:
			reopened = reopened or distance > 32.0
		if crossing.phase == Crossings.Phase.OPEN:
			break
	_check(occupied and reopened and crossing.phase == Crossings.Phase.OPEN and is_zero_approx(crossing.arm_fraction), "The gate holds for the entire consist and raises after it clears")
	var stopped_at: float = approach.road_offset
	await _frames(45)
	_check(approach.road_offset > stopped_at and approach.speed > 0.0 and not system._bell.playing, "Traffic resumes when the booms are up and the bell stops")
	rail.hud.restart_requested.emit()
	_check(system.clock == 0.0 and rail.network.edge_at() == 0 and not system._bell.playing, "Restart resets the crossing clock at Alder Vale")
	for state in system.crossings:
		var clean: bool = state.phase == Crossings.Phase.OPEN and state.arm_fraction == 0.0
		for vehicle in state.vehicles:
			clean = clean and vehicle.road_offset == vehicle.initial_offset and vehicle.speed == 0.0
		_check(clean, "Restart restores the crossing gate and road traffic", {"crossing": state.id})


func _verify_train_notches(rail: Node, spawn: Transform3D) -> void:
	scenario = "Railway notches and passenger operation"
	var throttle: Control = rail.hud.get_node("RailDeck/Throttle")
	var points: Button = rail.hud.get_node("RailDeck/Points")
	for opposite: bool in [true, false]:
		var transform := throttle.get_global_transform_with_canvas()
		var f1 := Vector2(throttle.size.x * 0.5, 14.0 + 7.0 / 11.0 * (throttle.size.y - 28.0))
		_touch(2, transform * f1, true)
		_check(rail.drive_notch == 1, "Touch selects F1")
		rail.hud.set_opposite_bottom(opposite)
		var at := points.get_global_transform_with_canvas() * (points.size * 0.5)
		var previous: int = rail.network.upcoming(false).branch
		_touch(5, at, true)
		_touch(5, at, false)
		_check(rail.drive_notch == 1 and rail.network.upcoming(false).branch != previous, "A second finger changes points without altering the captured notch", {"opposite": opposite})
		_drag(2, transform * Vector2(throttle.size.x * 0.5, 14.0))
		_check(rail.drive_notch == 8, "Press-time coordinates survive a HUD flip")
		_touch(2, transform * f1, false)
		_check(rail.drive_notch == 8, "Releasing throttle retains selected notch")
	rail.hud.set_opposite_bottom(false)
	rail._restart()
	_key(KEY_W)
	_key(KEY_W, true)
	_check(rail.drive_notch == 1, "Keyboard repeat leaves one W press at F1")
	_key(KEY_S)
	_check(rail.drive_notch == 0, "Keyboard S decreases one notch")
	_key(KEY_W)
	_key(KEY_X)
	_check(rail.drive_notch == 0, "Keyboard X selects zero immediately")
	_key(KEY_O)
	_key(KEY_O, true)
	_check(rail.service.phase != rail.Service.Phase.CLOSED, "Door keyboard repeat toggles only once")
	_key(KEY_O)
	rail.set_drive_notch(1)
	await _frames(1)
	_check(rail.speed_mps > 0.0 and rail.speed_mps < 5.0 / 3.6, "F1 accelerates over actual physical frames")
	await _frames(60)
	_check(is_equal_approx(rail.speed_mps * 3.6, 5.0), "F1 reaches five kilometres per hour within one second")
	var forward_eye: Vector3 = rail.stock.coach.to_local(rail.camera.global_position)
	_check(forward_eye.y > 5.0 and forward_eye.z > rail.network.REAR_EXTENT + rail.Stock.COACH_OFFSET, "Forward chase follows above and behind the coach")
	rail.set_drive_notch(4)
	await _frames(240)
	var fast: float = rail.speed_mps
	rail.set_drive_notch(1)
	await _frames(1)
	_check(rail.speed_mps < fast and rail.speed_mps > 5.0 / 3.6, "F4 to F1 slows smoothly")
	rail.set_drive_notch(-1)
	var stopped_forward := false
	for frame in range(240):
		await _frames(1)
		if rail.speed_mps == 0.0 and not rail.reverse:
			stopped_forward = true
		if rail.reverse:
			break
	_check(stopped_forward and rail.reverse, "Direction reversal has an exact stationary frame in the old direction")
	await _frames(60)
	_check(is_equal_approx(rail.speed_mps * 3.6, 5.0), "R1 reaches its reverse target")
	var reverse_eye: Vector3 = rail.stock.locomotive.to_local(rail.camera.global_position)
	_check(reverse_eye.y > 5.0 and reverse_eye.z < -rail.network.FRONT_EXTENT, "Reverse chase follows above and behind the locomotive")
	Input.action_press("brake")
	await _frames(60)
	_check(rail.speed_mps == 0.0 and rail.drive_notch == -1 and rail.reverse, "Independent brake stops train while retaining notch and direction")
	Input.action_release("brake")
	await _frames(60)
	_check(rail.speed_mps > 1.0 and rail.reverse, "Brake release resumes selected target")
	for notification: int in [-1, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED, -2]:
		var before: Transform3D = rail.network.pose_at()
		var speed: float = rail.speed_mps
		var elapsed: float = rail.service.elapsed
		var throttle_at := throttle.get_global_transform_with_canvas() * Vector2(56, 14.0 + 9.0 / 11.0 * 292.0)
		_touch(9, throttle_at, true)
		var brake: Button = rail.hud.get_node("RailDeck/Brake")
		_touch(10, brake.get_global_transform_with_canvas() * (brake.size * 0.5), true)
		if notification == -1:
			rail._pause()
		elif notification == -2:
			rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			rail._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		else:
			rail._notification(notification)
		rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		rail._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await _frames(30)
		_check(rail.paused and rail.drive_notch == -1 and rail.speed_mps == speed and rail.service.elapsed == elapsed and rail.network.pose_at().origin.distance_to(before.origin) < 0.0001, "Each pause and background route freezes a moving train until Resume", {"notification": notification})
		_check(not Input.is_action_pressed("brake") and not rail.hud._throttle_captured, "Pausing releases throttle capture and the second brake finger", {"notification":notification})
		rail.set_paused(false)
		_drag(9, throttle.get_global_transform_with_canvas() * Vector2(56, 14))
		_check(rail.drive_notch == -1, "An old drag cannot change notch after Resume")

	rail.hud.restart_requested.emit()
	_check(rail.network.pose_at().is_equal_approx(spawn), "Restart returns the stopped train to the Alder Vale marker")
	var before: Transform3D = rail.network.pose_at()
	Input.action_press("steer_right")
	await _frames(30)
	Input.action_release("steer_right")
	_check(rail.network.pose_at().is_equal_approx(before), "Scenery look and road steering leave the stopped train on its track")


func _verify_passenger_loop(rail: Node) -> void:
	scenario = "Passenger service across the expanded route"
	_check(rail.service.onboard.is_empty() and rail.service.fare_total == 0, "New operation begins empty with zero fares")
	for station in rail.network.stations:
		_check(rail.service.waiting_at(station.id).size() == 3, "Each platform begins with three passengers", {"station":station.id})
	await _verify_station_boundaries(rail)
	rail._restart()
	rail._toggle_doors()
	await _verify_service_pause(rail)
	await _frames(90)
	_check(rail.service.onboard.size() == 3 and rail.drive_notch == 0, "Alder boards the initial three passengers through the actual door")
	var alder_east = rail.service.onboard[1]
	rail.set_drive_notch(8)
	_check(rail.drive_notch == 0 and rail.speed_mps == 0.0, "Open doors interlock traction")
	rail._toggle_doors()
	var totals := [2, 4, 6, 9]
	var station_ids := ["orchard", "sunbrook", "meadow", "east"]
	for index in station_ids.size():
		await _drive_to_station(rail, station_ids[index])
		rail._toggle_doors()
		if station_ids[index] == "east":
			_check(rail.service.opened_at >= alder_east.deadline_at and alder_east.locked_fare == 0, "The through passenger expires during the multi-stop trip", {"deadline_s": alder_east.deadline_at, "arrival_s": rail.service.opened_at})
		var initial_total: int = rail.service.fare_total
		await _frames(15)
		_check(rail.service.fare_total == initial_total, "Fares wait for completed door crossing", {"station": station_ids[index]})
		await _frames(180)
		_check(rail.service.fare_total == totals[index], "The service pays only completed timely arrivals", {"station":station_ids[index], "total":rail.service.fare_total})
		rail._toggle_doors()
	rail._restart()
	_check(rail.network.pose_at().origin.distance_to(rail.network.edge_frame(0, rail.network.stations[0].stop_m).origin) < 0.01 and rail.service.onboard.is_empty() and rail.service.fare_total == 0, "Restart resets operation and spawn")
	rail._toggle_doors()
	await _frames(90)
	rail._toggle_doors()
	await _frames(1201)
	rail._toggle_doors()
	await _frames(30)
	rail._toggle_doors()
	_check(rail.service.onboard.any(func(passenger) -> bool: return passenger.destination_id == "kiln"), "The Alder refill boards a new Kiln Works passenger")
	rail._throw_points()
	await _drive_to_station(rail, "kiln")
	rail._toggle_doors()
	await _frames(150)
	_check(rail.service.fare_total == 1, "The selected Kiln branch earns the timely passenger fare")
	rail._restart()


func _verify_station_boundaries(rail: Node) -> void:
	for station in rail.network.stations:
		for offset: float in [0.0, -4.0, 4.0, -8.0, 8.0, -10.5, 10.5, 12.0, 12.1]:
			rail._restart()
			_place_network(rail.network, station.edge, station.stop_m + offset)
			rail.reverse = station.id == "east"
			rail._sync_train()
			rail._toggle_doors()
			_check((rail.service.phase != rail.Service.Phase.CLOSED) == (absf(offset) <= 12.0), "Door boundary uses station edge and twelve metre limit", {"station":station.id,"offset":offset})
			if absf(offset) <= 12.0:
				_check(rail.service.boarding_aligned == (absf(offset) <= 8.0), "Relaxed doorway alignment boards within eight metres and asks to align farther out", {"station":station.id,"offset":offset})
				if offset == 0.0 or (station.id == "alder" and offset == 8.0):
					await _frames(90)
					_check(rail.service.onboard.size() == 3, "Each station boards its visible queue including relaxed offset and reverse arrival", {"station":station.id,"offset":offset,"reverse":rail.reverse})
			var platform_height: float = rail.network.edge_frame(station.edge, station.stop_m).origin.y + 0.30
			_check(is_equal_approx(rail.landscape.queue_mouth(station.id).y, platform_height), "Queue feet share the local platform top", {"station":station.id})


func _verify_service_pause(rail: Node) -> void:
	await _frames(12)
	for notification: int in [-1, Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		var elapsed: float = rail.service.elapsed
		var progress: float = rail.service.transfer_progress
		var income: int = rail.service.fare_total
		if notification == -1:
			rail._pause()
		else:
			rail._notification(notification)
		rail._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		rail._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		await _frames(12)
		_check(rail.paused and rail.service.elapsed == elapsed and rail.service.transfer_progress == progress and rail.service.fare_total == income, "Pause and foreground preserve an unfinished door transfer until Resume", {"notification":notification})
		rail._pause()


func _drive_to_station(rail: Node, station_id: String, backing := false) -> void:
	var station
	for candidate in rail.network.stations:
		if candidate.id == station_id:
			station = candidate
	var cruise_notch := -3 if backing else 8
	var approach_notch := -1 if backing else 1
	var reached := false
	for frame in range(15000):
		var next: Dictionary = rail.network.next_station(backing)
		var remaining: float = next.distance_m if next.station_id == station_id else INF
		var position: Vector2 = rail.network.location_at()
		if int(position.x) == station.edge:
			remaining = position.y - station.stop_m if backing else station.stop_m - position.y
		if remaining < 0.07 and remaining >= -0.1 and int(position.x) == station.edge:
			rail.set_drive_notch(0)
			Input.action_press("brake")
			await _frames(60)
			Input.action_release("brake")
			reached = rail.speed_mps == 0.0
			break
		var stopping: float = rail.speed_mps * rail.speed_mps / (2.0 * rail._train_spec.decel)
		if remaining < stopping + 0.15 and rail.speed_mps > 5.0 / 3.6:
			rail.set_drive_notch(approach_notch)
		elif remaining > stopping + 15.0:
			rail.set_drive_notch(cruise_notch)
		elif rail.drive_notch == cruise_notch:
			rail.set_drive_notch(approach_notch)
		await _frames(1)
	_check(reached, "Player notch commands drive to the next stopping marker", {"station":station_id,"speed":rail.speed_mps,"position":str(rail.network.location_at())})


func _tap(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	_touch(1, point, true)
	_touch(1, point, false)


func _wheel(button: MouseButton, factor: float = 1.0) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.factor = factor
	event.pressed = true
	event.position = Vector2(640, 400)
	root.push_input(event, true)


func _key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	event.echo = false
	root.push_input(event, true)


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(condition: bool, message: String, data: Dictionary = {}) -> void:
	observations.append({"scenario": scenario, "check": message, "passed": condition, "data": data})
	if not condition:
		failures += 1
		push_error("%s: %s %s" % [scenario, message, JSON.stringify(data)])
