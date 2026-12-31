extends SceneTree

const MetroCity = preload("res://scripts/metro_city.gd")
const Roads = preload("res://scripts/metro_city_roads.gd")
const CityLayout = preload("res://scripts/metro_city_layout.gd")
const CityActors = preload("res://scripts/metro_city_actors.gd")
const Building = preload("res://scripts/breakable_building.gd")
const Driver = preload("res://tools/road_input.gd")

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
		_verify_road_graph,
		_verify_pause_map_entry,
		_verify_expanded_streets,
		_verify_skyline_drive,
		_verify_expanded_barriers,
		_verify_building_clearance,
		_verify_curbs_and_runways,
		_verify_signals_and_traffic,
		_verify_signal_impact,
		_verify_parked_cars_and_collision,
		_verify_moving_traffic_damage,
		_verify_wreck_sweep,
		_verify_settled_wreck_collision,
		_verify_wreck_lane_blocking,
		_verify_disabled_crash_effects,
		_verify_narrow_alleys,
		_verify_pedestrians_and_dodge,
		_verify_districts_plaza_and_train,
		_verify_props_and_restart,
		_verify_building_impact,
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
	game.hud.open_free_drive_maps()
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
	_check(game.hud._lap.text == AppLocale.t("MIDTOWN STRIP"), "Starts in Midtown Strip district", {"district": game.hud._lap.text})
	_check(game.hud._map.street_lines.size() >= 20, "Minimap draws full avenue and alley network", {"lines": game.hud._map.street_lines.size()})
	var building_count := game.track.get_node("CityBuildings").get_child_count()
	_check(building_count >= 90, "City is densely packed with collidable buildings", {"buildings": building_count})
	await _capture("01-midtown-avenue-spawn")
	var start_pos := game.car.position
	await _accelerate(115)
	_check(start_pos.z - game.car.position.z > 14.0 and game.car.grounded, "Drives smoothly north along Midtown boulevard", {"pos": str(game.car.position)})
	return true


func _verify_road_graph() -> bool:
	var city := game.track as MetroCity
	_check(city.destination_bounds() == Rect2(-1140, -1140, 2280, 2280), "Metro City covers 5.1984 square kilometres")
	var minimap := game.hud._map
	_check(minimap.course_bounds == city.destination_bounds() and minimap.streets == Roads.minimap_lines() and minimap.street_lines.size() == Roads.edges().size(), "Minimap draws every graph edge at the expanded scale")
	_check(minimap.shore == PackedVector2Array(city.destination_shore()) and minimap.island.size() == minimap.shore.size(), "Minimap draws the expanded shoreline")
	var classes := {}
	var curve_count := 0
	var roundabout_count := 0
	var roundabout_spokes := 0
	var total_length := 0.0
	for edge in Roads.edges():
		var points: PackedVector2Array = edge.points
		var measured := 0.0
		var max_segment := 0.0
		for i in range(1, points.size()):
			var distance := points[i - 1].distance_to(points[i])
			measured += distance
			max_segment = maxf(max_segment, distance)
		_check(points[0].is_equal_approx(Roads.node_by_id(edge.from_id).pos) and points[-1].is_equal_approx(Roads.node_by_id(edge.to_id).pos), "Road endpoints share canonical graph nodes " + edge.id)
		_check(is_equal_approx(measured, edge.length) and edge.width > 0.0 and edge.walk_width > 0.0 and edge.speed_weight > 0.0, "Road metadata measures its actual geometry " + edge.id)
		var sample := Roads.sample_edge(edge, edge.length * 0.37)
		_check(is_equal_approx((sample.dir as Vector2).length(), 1.0) and absf((sample.dir as Vector2).dot(sample.right)) < 0.0001 and Roads.distance_to_roads(sample.pos).dist_asphalt <= 0.001, "Road sampling stays on asphalt " + edge.id)
		classes[edge.road_class] = true
		total_length += edge.length
		if points.size() > 2:
			curve_count += 1
			_check(max_segment <= 12.0, "Curved road samples stay below twelve metres " + edge.id)
		if edge.road_class == "roundabout":
			roundabout_count += 1
			var a := points[0] - Roads.CIVIC_CENTER
			var b := points[1] - Roads.CIVIC_CENTER
			_check(edge.one_way and edge.bus_allowed and a.cross(b) < 0.0 and is_equal_approx(a.length(), 44.0), "Civic arc follows counter-clockwise one-way travel " + edge.id)
		elif String(edge.from_id).begins_with("circle_") or String(edge.to_id).begins_with("circle_"):
			roundabout_spokes += 1
		if edge.road_class == "alley":
			_check(is_equal_approx(edge.width, 7.6) and not edge.bus_allowed, "Narrow alley preserves bus restrictions " + edge.id)
	_check(classes.size() == 7 and curve_count >= 14 and roundabout_count == 6 and roundabout_spokes == 6, "Graph contains the complete set of diverse road forms", {"classes": classes.keys(), "curves": curve_count, "arcs": roundabout_count, "spokes": roundabout_spokes})
	for bus_only: bool in [false, true]:
		var required := {}
		for edge in Roads.edges():
			if not bus_only or edge.bus_allowed:
				required[edge.from_id] = true
				required[edge.to_id] = true
		_check(_reachable_nodes(bus_only, false).size() == required.size() and _reachable_nodes(bus_only, true).size() == required.size(), "Directed graph connects every permitted node", {"bus_only": bus_only, "nodes": required.size()})
	var loop_ids := {}
	for loop in CityLayout.traffic_loops():
		loop_ids[loop.id] = true
		var points: PackedVector2Array = loop.points
		var on_asphalt := true
		for i in range(points.size()):
			var start := points[i]
			var finish := points[(i + 1) % points.size()]
			for step in range(ceili(start.distance_to(finish) / 4.0) + 1):
				var point := start.move_toward(finish, step * 4.0)
				on_asphalt = on_asphalt and Roads.distance_to_roads(point).dist_asphalt <= -0.3
		_check(on_asphalt, "Traffic loop follows drivable graph asphalt " + loop.id)
	_check(loop_ids.size() >= 6, "Traffic covers roundabout, harbor, park, diagonals, central boulevards and outer ring", {"loops": loop_ids.keys()})
	print("Metro topology: nodes=%d edges=%d length_m=%.1f buildings=%d signals=%d traffic=%d pedestrians=%d parked=%d" % [Roads.nodes().size(), Roads.edges().size(), total_length, city.get_node("CityBuildings").get_child_count(), city.actors.signal_root.get_child_count(), city.actors.traffic_cars.size(), city.actors.pedestrians.size(), city.actors.parked_bodies.size()])
	return true


func _verify_pause_map_entry() -> bool:
	var hud := game.hud
	var picker := hud._pages["free_drive_select"] as Control
	game.toggle_pause()
	_tap(hud._pause_maps)
	_tap(picker.get_node("PinePass"))
	await _frames(35)
	if not _check(game.running and game.track.name == "PinePass", "Touch Change Map leaves Metro City for Pine Pass"):
		return false
	game.toggle_pause()
	_tap(hud._pause_maps)
	_tap(picker.get_node("MetroCity"))
	await _frames(35)
	var city := game.track as MetroCity
	if not _check(city != null and game.running, "Touch Change Map returns to Metro City"):
		return false
	_check(hud._map.course_bounds == Rect2(-1140, -1140, 2280, 2280) and hud._map.course_bounds == city.destination_bounds(), "Metro City's world and minimap retain full bounds after changing maps")
	_check(hud._menu_best.text == AppLocale.t("2.28 × 2.28 KM") and game.car.grounded, "Changing to Metro City shows its full size and starts on the road")
	return true


func _verify_expanded_streets() -> bool:
	var city := game.track as MetroCity
	var hud := game.hud
	_check(city.nav_target_name.is_empty() and hud._map.nav_path.is_empty(), "Returning to Metro City starts without a route")
	_tap(hud._metro_mode_button)
	var midtown: Dictionary = Roads.landmarks()[0]
	var chevrons := city.guidance.get_node("RouteChevrons") as MultiMeshInstance3D
	for connection in [
		[Vector2(-470, -40), Vector2.LEFT, "West End", 500],
		[Vector2(460, -440), Vector2.RIGHT, "East Shore", 500],
		[Vector2(-319, -470), Vector2.UP, "Northgate", 500],
		[Vector2(-60, 460), Vector2.DOWN, "Southbank", 500],
		[Vector2(-950, -40), Vector2.LEFT, "Foundry Row", 1000],
		[Vector2(950, -650), Vector2.RIGHT, "Quayside", 1000],
		[Vector2(-319, -950), Vector2.UP, "North Heights", 1000],
		[Vector2(-440, 950), Vector2.DOWN, "South Gardens", 1000],
	]:
		var origin: Vector2 = connection[0]
		var outward: Vector2 = connection[1]
		var district: String = connection[2]
		var boundary: int = connection[3]
		var lane_offset := Roads.right_of(outward) * 4.0
		var lane := origin + lane_offset
		await _place_at(Vector3(lane.x, 0.76, lane.y), atan2(-outward.x, -outward.y))
		await _accelerate(255)
		var position := game.car.global_position
		var expanded := Vector2(position.x, position.z)
		_check(expanded.dot(outward) > boundary + 20.0 and game.car.grounded and game.car.damage == 0.0 and hud._lap.text == AppLocale.t(district.to_upper()), "Drive from the original city into %s" % district, {"position": position})
		_check(hud._map.car_position.distance_to(expanded) < 1.0 and Roads.distance_to_roads(expanded).dist_asphalt < 0.0, "The %s minimap tracks the car on its expanded street" % district)
		lane = expanded - lane_offset * 2.0
		await _place_at(Vector3(lane.x, 0.76, lane.y), atan2(outward.x, outward.y))
		var path := hud._map.nav_path
		_check(city.active_route.valid and path.size() > 1 and path[0].distance_to(expanded) < 12.0 and path[-1].distance_to(midtown.pos) < 10.0, "Route Assist connects %s to Midtown Plaza" % district)
		_check(hud._metro_nav_panel.visible and hud._metro_target_label.text == AppLocale.t(midtown.name, true) and chevrons.visible and chevrons.multimesh.visible_instance_count > 0, "The %s landmark route appears on the road and HUD" % district)
		await _capture("expanded-" + district.to_lower().replace(" ", "-"))
		await _accelerate(265)
		position = game.car.global_position
		var returned := Vector2(position.x, position.z)
		_check(returned.dot(outward) < boundary and game.car.grounded and game.car.damage == 0.0 and Roads.distance_to_roads(returned).dist_asphalt < 0.0, "Drive from %s back into the original city" % district, {"position": position})
	return true


func _verify_skyline_drive() -> bool:
	var city := game.track as MetroCity
	await _place_at(Vector3(-290, 0.76, -1066), -PI * 0.5)
	city.set_activity_destination(Vector2(-30, -1070), "Skyline Drive", Color.GOLD)
	await _frames(5)
	var marker := city.guidance.get_node("DestinationMarker") as Node3D
	_check(marker.visible and is_equal_approx(marker.global_position.y, 12.0), "Navigation destination rests on the summit")
	city.set_activity_destination(Vector2(248, -1070), "Skyline Drive", Color.GOLD)
	var chevrons := city.guidance.get_node("RouteChevrons") as MultiMeshInstance3D
	var peak := 0.0
	var crossed := false
	Input.action_press("accelerate_third")
	for frame in 1650:
		await physics_frame
		var position := game.car.global_position
		peak = maxf(peak, position.y)
		if not crossed and position.x > -40:
			crossed = true
			_check(chevrons.is_visible_in_tree() and chevrons.multimesh.visible_instance_count > 0 and city.active_route.valid and game.hud._map.nav_path.size() > 1, "Route Assist remains active at the crest")
			if DisplayServer.get_name() != "headless":
				var arrow := chevrons.multimesh.get_instance_transform(0).origin
				_check(arrow.y > 12.0 and arrow.y < 12.2, "Route Assist chevrons follow the raised roadway", {"arrow": arrow})
			await _capture("expanded-skyline-drive")
		if position.x > 229.0:
			break
	Input.action_release("accelerate_third")
	var finish := game.car.global_position
	_check(peak > 12.0 and finish.x > 229 and finish.y < 1.0 and game.car.grounded and game.car.damage == 0.0, "Drive up and down the North Heights deck without impact", {"peak": peak, "finish": finish, "damage": game.car.damage})
	city.clear_activity_destination()
	await _place_at(Vector3(-1074, 0.76, 210), 0.0)
	await _capture("expanded-foundry-mills")
	await _place_at(Vector3(1074, 0.76, -550), PI)
	await _capture("expanded-quay-cranes")
	return true


func _verify_expanded_barriers() -> bool:
	var city := game.track as MetroCity
	var shore := Roads.coastline()
	var harbor_water := city.get_node("HarborfrontBay/HarborWater") as MeshInstance3D
	var water_vertices: PackedVector3Array = harbor_water.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in shore:
		_check(water_vertices.has(Vector3(point.x, 0, point.y)), "Water mesh follows the mapped coastline at %s" % point)
	var south_shore := (shore[-3] + shore[-2]) * 0.5
	var east_shore := (shore[1] + shore[2]) * 0.5
	var coast_wall := city.get_node("HarborfrontBay/HarborSeawall")
	var perimeter := city.get_node("CityPerimeterBarriers")
	for approach in [
		[Vector2(-192, -1126), Vector2.UP, perimeter, "northern perimeter"],
		[east_shore, -Roads.right_of(shore[1].direction_to(shore[2])), coast_wall, "East Shore railing"],
		[south_shore, -Roads.right_of(shore[-3].direction_to(shore[-2])), coast_wall, "Southbank railing"],
	]:
		var boundary: Vector2 = approach[0]
		var outward: Vector2 = approach[1]
		var toward := Vector3(outward.x, 0, outward.y)
		var crossing := Vector3(boundary.x, 0.68, boundary.y)
		var origin := crossing - toward * 15.0
		await _place_at(origin, atan2(-outward.x, -outward.y))
		var hit := _ray(origin, crossing + toward * 6.0)
		var barrier := hit.get("collider") as StaticBody3D
		if not _check(barrier != null and barrier.get_parent() == approach[2], "Found the %s collider at the mapped boundary" % approach[3]):
			return false
		var strength := await _accelerate_into(barrier, 150)
		_check(strength > 0.0 and (game.car.global_position - crossing - toward * 3.0).dot(toward) < 0.0, "The %s stops the driving car" % approach[3], {"strength": strength})
		game.restart_run()
		await _frames(12)
	return true


func _reachable_nodes(bus_only: bool, reverse: bool) -> Dictionary:
	var seen := {"core_w_n": true}
	var pending: Array[String] = ["core_w_n"]
	while not pending.is_empty():
		var current := pending.pop_back() as String
		for edge in Roads.edges():
			if bus_only and not edge.bus_allowed:
				continue
			var start: String = edge.to_id if reverse else edge.from_id
			var end: String = edge.from_id if reverse else edge.to_id
			if start == current and not seen.has(end):
				seen[end] = true
				pending.append(end)
			if not edge.one_way and end == current and not seen.has(start):
				seen[start] = true
				pending.append(start)
	return seen


func _verify_building_clearance() -> bool:
	var list := CityLayout.buildings()
	var footprints: Array[PackedVector2Array] = []
	var rotated := 0
	var districts := {}
	for i in range(list.size()):
		var building := list[i]
		if building.get("backdrop", false):
			continue
		var size: Vector3 = building.size
		var center: Vector2 = building.center
		var half := Vector2(size.x, size.z) * 0.5
		var yaw: float = building.yaw
		_check(Roads.footprint_clear_of_roads(center, half, yaw, 1.0), "Building footprint clears every road and sidewalk %d" % i)
		var polygon := PackedVector2Array()
		for corner: Vector2 in [-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			polygon.append(center + corner.rotated(-yaw))
		var overlaps := false
		for previous in footprints:
			for overlap in Geometry2D.intersect_polygons(polygon, previous):
				if overlap.size() >= 3:
					overlaps = true
		_check(not overlaps, "Building footprint avoids neighbouring buildings %d" % i)
		footprints.append(polygon)
		var body := game.track.get_node("CityBuildings/CityBuilding_%03d" % i) as Building
		_check(body != null and is_equal_approx(body.rotation.y, yaw) and body.get_child_count() > 0 and body.find_children("*", "CollisionShape3D", false, false).size() > 0, "Building hull follows its oriented footprint %d" % i)
		if absf(sin(yaw * 2.0)) > 0.05:
			rotated += 1
		districts[Roads.district_at(center)] = true
	_check(footprints.size() >= 230 and rotated >= 12 and districts.size() == 16, "Dense varied building population spans all sixteen districts", {"buildings": footprints.size(), "rotated": rotated, "districts": districts.keys()})
	return true


func _verify_curbs_and_runways() -> bool:
	var city := game.track as MetroCity
	var bus_stops := Roads.bus_stop_anchors()
	var taxi_pois := Roads.taxi_poi_anchors()
	_check(bus_stops.size() == 8 and taxi_pois.size() == 16, "Eight bus stops and sixteen taxi POIs reserve future curb access")
	var districts := {}
	for anchor: Dictionary in bus_stops + taxi_pois:
		var edge := Roads.edge_by_id(anchor.edge_id)
		var curb: Vector2 = anchor.curb_pos
		var direction: Vector2 = anchor.dir
		var nearest := Roads.distance_to_roads(curb)
		_check(is_equal_approx(direction.length(), 1.0) and absf(nearest.dist_asphalt) < 0.1 and absf((nearest.tangent as Vector2).dot(direction)) > 0.97, "Anchor follows the road curb " + anchor.id)
		_check(CityLayout.curb_reserved(curb) and anchor.district == Roads.district_at(curb), "Anchor has a reserved curb and correct district " + anchor.id)
		if anchor in bus_stops:
			_check(edge.bus_allowed and edge.width >= 16.0 and city.has_node("StreetFurniture/BusShelter_" + anchor.id), "Bus stop has a shelter on a permitted wide road " + anchor.id)
		else:
			districts[anchor.district] = true
		var parking_clear := true
		for parked in city.actors.parked_bodies:
			var point := Vector2(parked.position.x, parked.position.z)
			parking_clear = parking_clear and point.distance_to(curb) >= (18.0 if anchor in bus_stops else 12.0)
		_check(parking_clear, "Parked cars leave curb access clear " + anchor.id)
	_check(districts.size() == 8, "Taxi POIs cover all eight districts", {"districts": districts.keys()})
	var first_stop: Dictionary = bus_stops.filter(func(anchor: Dictionary) -> bool: return anchor.id == "midtown_plaza")[0]
	_check(first_stop.dir.dot(Vector2.UP) > 0.99 and first_stop.curb_pos.x > 70.0 and first_stop.pos.y < 40.0, "First bus stop is on the east curb ahead of Midtown spawn")
	var static_exclusions: Array[RID] = [game.car.get_rid()]
	for car in city.actors.traffic_cars:
		static_exclusions.append((car.body as PhysicsBody3D).get_rid())
	var space := game.get_world_3d().direct_space_state
	var ground_body := city.get_node("MetroCityTerrain/MetroCityGroundBody")
	for x: float in [50.0, 55.0, 60.0, 65.0, 70.0]:
		for z in range(40, 221, 10):
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, 8.0, z), Vector3(x, -0.1, z), 1, static_exclusions)
			var hit := space.intersect_ray(query)
			_check(hit.get("collider") == ground_body and absf((hit.position as Vector3).y) < 0.001, "Landing corridor stays flat and statically unobstructed", {"x": x, "z": z, "collider": str(hit.get("collider"))})
	for z in range(40, 221, 10):
		var query := PhysicsRayQueryParameters3D.create(Vector3(CityLayout.AIRFIELD_SPAWN.x, 7.0, z), Vector3(CityLayout.AIRFIELD_SPAWN.x, -0.1, z), 1, static_exclusions)
		var hit := space.intersect_ray(query)
		_check(hit.get("collider") == ground_body and absf((hit.position as Vector3).y) < 0.001, "Aircraft taxi corridor has a clear northward run", {"z": z})
	_check(city.flight_start_position() == Vector3(60.0, 88.0, 205.0) and CityLayout.PLAZA_LOOKOUT == Vector3(-24, 0, 24), "Flight start and plaza panorama anchors preserve compatibility")
	for node_name: String in ["CivicCircleMonument", "HarborfrontBay", "HarborPier", "HarborBeacon", "HarborBoats", "UptownBotanicalPark", "ArtsMuseumPlaza", "CentralTerminal", "Skybridge", "MetroPlazaFountain", "PlazaLookoutRing"]:
		_check(city.find_child(node_name, true, false) != null, "Expanded city contains landmark " + node_name)
	_check(city.get_node("HarborfrontBay/HarborWater") is MeshInstance3D and city.get_node("HarborfrontBay/HarborBoats").get_child_count() >= 3, "Harbor bay has a water mesh and moored boats")
	_check(city.get_node("UptownBotanicalPark/BotanicalPond") is MeshInstance3D and city.get_node("UptownBotanicalPark/UptownParkGazebo") is StaticBody3D, "Botanical park has a pond and gazebo")
	_check(city.get_node("ArtsMuseumPlaza/MuseumLowerHall") is StaticBody3D and city.get_node("CivicCircleMonument/CivicObelisk") is StaticBody3D, "Museum halls and civic monument have physical geometry")
	var terrain := city.get_node("MetroCityTerrain") as MeshInstance3D
	var ground_shape := ground_body.get_child(0).shape as BoxShape3D
	_check(is_equal_approx(terrain.get_aabb().size.x, 2680.0) and is_equal_approx(terrain.get_aabb().size.z, 2680.0) and ground_shape.size == Vector3(2680, 2, 2680), "Terrain and ground collider cover the city and outer apron")
	var sidewalk := _ray(Vector3(79, 8, 112), Vector3(79, -0.1, 112))
	_check(city.get_node("CitySidewalks") is MeshInstance3D and city.get_node("CityCurbs") is MeshInstance3D and city.get_node_or_null("CitySidewalkBody") == null and sidewalk.get("collider") == ground_body and absf((sidewalk.position as Vector3).y) < 0.001, "Sidewalks remain visually raised without a curb-edge collision wall")
	var sweep_exclusions := static_exclusions.duplicate()
	for parked in city.actors.parked_bodies:
		sweep_exclusions.append(parked.get_rid())
	var curb_box := BoxShape3D.new()
	curb_box.size = Vector3(1.8, 1.35, 3.6)
	var curb_sweeps := 0
	var curb_blocked := 0
	for edge in Roads.edges():
		if edge.road_class == "alley" or edge.length < 40.0:
			continue
		var sample := Roads.sample_edge(edge, float(edge.length) * 0.5)
		for side: float in [-1.0, 1.0]:
			var outward: Vector2 = sample.right * side
			var walk_point: Vector2 = sample.pos + outward * (float(edge.width) * 0.5 + 1.0)
			if CityLayout.curb_reserved(walk_point, 3.0) or CityLayout.landmark_reserved(walk_point, 3.0):
				continue
			var road_point: Vector2 = sample.pos + outward * (float(edge.width) * 0.5 - 2.0)
			var curb_query := PhysicsShapeQueryParameters3D.new()
			curb_query.shape = curb_box
			curb_query.collision_mask = 1
			curb_query.exclude = sweep_exclusions
			curb_query.transform = Transform3D(Basis(Vector3.UP, atan2(-outward.x, -outward.y)), Vector3(road_point.x, 0.68, road_point.y))
			curb_query.motion = Vector3(outward.x, 0.0, outward.y) * 2.0
			curb_sweeps += 1
			if space.cast_motion(curb_query)[0] < 1.0:
				curb_blocked += 1
	_check(curb_sweeps >= 100 and curb_blocked == 0, "Road-to-sidewalk curbs across the map have no invisible walls", {"sweeps": curb_sweeps, "blocked": curb_blocked})
	var pier_road: Vector2 = Roads.node_by_id("harbor_pier").pos
	var beacon_pos := (city.get_node("HarborfrontBay/HarborPier/HarborBeacon") as Node3D).global_position
	var pier_dir := Vector2(beacon_pos.x - pier_road.x, beacon_pos.z - pier_road.y).normalized()
	var pier_query := PhysicsShapeQueryParameters3D.new()
	pier_query.shape = curb_box
	pier_query.collision_mask = 1
	pier_query.exclude = sweep_exclusions
	pier_query.transform = Transform3D(Basis(Vector3.UP, atan2(-pier_dir.x, -pier_dir.y)), Vector3(pier_road.x, 0.68, pier_road.y))
	pier_query.motion = Vector3(pier_dir.x, 0.0, pier_dir.y) * 38.0
	_check(space.cast_motion(pier_query)[0] >= 1.0, "Harborfront sidewalk and pier deck allow unobstructed vehicle entry")
	await _place_at(Vector3(68.0, 0.76, 112.0), -PI * 0.5)
	await _accelerate(85)
	_check(game.car.global_position.x > 74.0 and game.car.grounded and game.car.damage == 0.0, "Car drives smoothly over the sidewalk curb without crashing", {"pos": str(game.car.global_position), "damage": game.car.damage})
	await _place_at(Vector3(-24.0, 0.76, 56.0), 0.0)
	await _accelerate(135)
	_check(game.car.global_position.z < 36.0 and city.near_plaza_lookout(game.car.global_position) and game.car.grounded and game.car.damage == 0.0, "Car drives from Plaza Boulevard onto Metro Plaza lookout without hitting a curb wall", {"pos": str(game.car.global_position), "damage": game.car.damage})
	return true


func _verify_signals_and_traffic() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.signal_root.get_child_count() == Roads.signal_intersections().size() * 4, "Every signalized intersection has four traffic signal posts", {"posts": actors.signal_root.get_child_count()})
	_check(actors.traffic_cars.size() >= 24, "Active AI traffic fleet populates avenues", {"traffic": actors.traffic_cars.size()})
	var seen_states := {}
	var initial_positions: Array[Vector3] = []
	for c in actors.traffic_cars:
		initial_positions.append(c.pos)
	await _place_at(Vector3(62.4, 0.76, 86.0), 0.0)
	await _capture("02-intersection-traffic-lights")
	for step in range(13):
		seen_states[actors.signal_state(0, 0)] = true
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
	var diagonal_approaches := 0
	for intersection in Roads.signal_intersections():
		for approach: Dictionary in intersection.approaches:
			var outward: Vector2 = approach.dir
			var across := Vector2(outward.y, -outward.x)
			var point: Vector2 = approach.stop_pos + outward * 3.0 + across * float(approach.half_width) * 0.45
			var position := Vector3(point.x, 0.0, point.y)
			var forward := Vector3(-outward.x, 0.0, -outward.y)
			var active_start: float = (0.0 if approach.axis == 0 else CityActors.HALF_CYCLE) - intersection.signal_group * CityActors.HALF_CYCLE
			actors.elapsed = active_start + 1.0
			_check(actors._signal_speed_limit(position, forward, 2.4, 12.0) == 12.0, "Green permits the incoming signal approach " + intersection.id, {"axis": approach.axis, "heading": outward})
			actors.elapsed = active_start + 8.5
			_check(is_zero_approx(actors._signal_speed_limit(position, forward, 2.4, 12.0)), "Amber stops the incoming signal approach " + intersection.id, {"axis": approach.axis, "heading": outward})
			actors.elapsed = active_start + 12.0
			_check(is_zero_approx(actors._signal_speed_limit(position, forward, 2.4, 12.0)), "Red stops the incoming signal approach " + intersection.id, {"axis": approach.axis, "heading": outward})
			if absf(outward.x) > 0.2 and absf(outward.y) > 0.2:
				diagonal_approaches += 1
	_check(diagonal_approaches >= 4, "Signal tests include diagonal approaches", {"approaches": diagonal_approaches})
	actors.reset_actors()
	var probe: Dictionary = actors.traffic_cars[1]
	var ahead: Vector3 = probe.pos + probe.forward * (probe.half_len + 2.0)
	actors.step_city(1.0 / 60.0, ahead + Vector3.UP * 88.0)
	_check(probe.hold == 0.0, "AI traffic ignores an aircraft overhead")
	actors.reset_actors()
	actors.step_city(1.0 / 60.0, ahead + Vector3.UP * 0.76)
	_check(probe.hold >= 0.8, "AI traffic yields to the same approach at street level")
	return true


func _verify_signal_impact() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	game.restart_run()
	await _frames(10)
	var post := actors.signal_root.get_node("Signal_core_w_n_0") as CityActors.BreakableSignalPost
	var neighbor: CityActors.BreakableSignalPost
	for candidate: CityActors.BreakableSignalPost in actors.signal_root.get_children():
		if candidate != post and candidate.lenses[0].material_override == post.lenses[0].material_override:
			neighbor = candidate
			break
	if not _check(neighbor != null, "Signal neighbor shares the same live phase materials"):
		return false
	var live_materials: Array[Material] = []
	for lens in post.lenses:
		live_materials.append(lens.material_override)
	_check(get_nodes_in_group(&"metro_city_signals").size() == Roads.signal_intersections().size() * 4 and live_materials.size() == 5, "All signal posts can break and have five controllable lenses")
	var start := post.global_position
	_check(post.apply_crash_impact(6999.0, Vector3.RIGHT, start + Vector3.UP) == &"sign_hit" and not post.broken, "A subthreshold nudge leaves the signal upright")
	await _place_at(start + Vector3(-18.0, 0.67, 0.0), -PI * 0.5)
	var strike := await _accelerate_into(post, 170)
	_check(strike >= 7000.0 and post.broken, "Rally Pickup snaps a Metro City traffic signal", {"strength": strike})
	_check(_has_fixed_impact_damage(strike), "Signal impact deals full fixed-obstacle car damage", {"damage": game.car.damage})
	var dark_lenses := true
	var neighbor_powered := false
	for i in live_materials.size():
		var failed_lens := post.lenses[i].material_override as StandardMaterial3D
		var live_lens := neighbor.lenses[i].material_override as StandardMaterial3D
		dark_lenses = dark_lenses and failed_lens != live_lens and not failed_lens.emission_enabled and failed_lens.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		neighbor_powered = neighbor_powered or live_lens.emission_enabled
		_check(live_lens == live_materials[i], "Neighbor signal retains shared lens %d" % i)
	_check(dark_lenses and neighbor_powered, "Only the broken signal loses power")
	var paused_pose := post.visual.transform
	game.toggle_pause()
	await _frames(15)
	_check(post.visual.transform.is_equal_approx(paused_pose), "Signal toppling freezes while paused")
	game.start_run()
	await _frames(30)
	var landed_pose := post.visual.transform
	await _frames(18)
	_check(post.visual.transform.is_equal_approx(landed_pose) and post.visual.position.y <= 0.17, "Signal fall ends within half a second and the pole rests flush")
	var hit := _ray(start + Vector3.UP * 2.0 + Vector3.LEFT, start + Vector3.UP * 2.0 + Vector3.RIGHT)
	var lean := post.visual.global_basis.y
	_check(lean.y < 0.8 and lean.slide(Vector3.UP).normalized().dot(Vector3.RIGHT) > 0.8 and post.stump.visible and hit.get("collider") != post and post.colliders.all(func(h: CollisionShape3D) -> bool: return h.disabled), "Sheared signal leans along the impact and frees the passage")
	game.restart_run()
	await _frames(12)
	hit = _ray(start + Vector3.UP * 2.0 + Vector3.LEFT, start + Vector3.UP * 2.0 + Vector3.RIGHT)
	_check(not post.broken and not post.stump.visible and post.visual.transform.is_equal_approx(Transform3D.IDENTITY) and hit.get("collider") == post, "Restart restores the upright signal and real collision")
	var power_restored := false
	for i in live_materials.size():
		var lens := post.lenses[i].material_override as StandardMaterial3D
		power_restored = power_restored or lens.emission_enabled
		_check(lens == live_materials[i], "Restart restores signal lens %d to its live material" % i)
	_check(power_restored, "Restart powers the signal again")
	return true


func _verify_parked_cars_and_collision() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	_check(actors.parked_bodies.size() >= 45, "Roadside parked cars line city curbs", {"parked": actors.parked_bodies.size()})
	var clear_of_alleys := true
	for body in actors.parked_bodies:
		var point := Vector2(body.position.x, body.position.z)
		for edge in Roads.edges():
			if edge.road_class != "alley":
				continue
			var points: PackedVector2Array = edge.points
			for i in range(1, points.size()):
				var closest := Geometry2D.get_closest_point_to_segment(point, points[i - 1], points[i])
				clear_of_alleys = clear_of_alleys and point.distance_to(closest) > edge.width * 0.5 + 2.4
	_check(clear_of_alleys, "No parked car obstructs an alley entrance")
	var sample_parked := actors.parked_bodies[0]
	var approach := sample_parked.position + sample_parked.basis.z * 16.0 + Vector3.UP * 0.76
	await _place_at(approach, sample_parked.rotation.y)
	await _capture("03-roadside-parking-and-traffic")
	var before_damage := game.car.damage
	var parking_pose := sample_parked.global_transform
	var paint := sample_parked.damage.paint
	var paint_color := paint.albedo_color
	var twin: CityActors.ParkedCar
	for candidate in actors.parked_bodies:
		if candidate != sample_parked and candidate.damage.paint == paint:
			twin = candidate
			break
	var strike := await _accelerate_into(sample_parked, 160)
	_check(game.car.damage > before_damage, "Parked roadside cars have solid collision that damages player on impact", {"damage": game.car.damage})
	_check(_has_fixed_impact_damage(strike), "Parked car still deals full fixed-obstacle damage")
	var damage := sample_parked.damage
	await _frames(16)
	_check(damage.wrecked and damage.smoke != null and damage.smoke.emitting and damage.collider.disabled, "Parked car impact leaves a smoking wreck with a clear collision path", {"strength": strike})
	_check(sample_parked.global_position.y > 0.2 and sample_parked.global_position.distance_to(parking_pose.origin) > 0.5 and damage.basis.y.dot(Vector3.UP) < 0.98, "Parked wreck hops and tumbles away from the collision")
	_check(twin != null and not twin.damage.wrecked and twin.damage.paint_meshes[0].material_override == paint and paint.albedo_color == paint_color and damage.paint_meshes[0].material_override != paint, "Parked wreck gets its own charred paint and leaves a matching car intact")
	game.restart_run()
	await _frames(12)
	_check(not damage.wrecked and not damage.smoke.emitting and not damage.collider.disabled and sample_parked.global_transform.is_equal_approx(parking_pose) and damage.paint_meshes[0].material_override == paint, "Restart restores parked car pose, material, smoke and collision")
	return true


func _verify_moving_traffic_damage() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	var entry: Dictionary = actors.traffic_cars[1]
	var traffic: CityActors.TrafficCar = entry.body
	var damage := traffic.damage
	var paint := damage.paint
	var paint_color := paint.albedo_color
	var visible_lights := damage.light_materials.duplicate()
	var oncoming: Vector3 = entry.forward
	var moving_start := traffic.global_position
	await _place_at(moving_start + oncoming * 28.0 + Vector3.UP * 0.76, atan2(oncoming.x, oncoming.z))
	_check(traffic.global_position.distance_to(moving_start) > 0.5 and entry.speed > 0.5, "Approaching AI car is moving before the crash")
	var strike := await _accelerate_into(traffic, 210)
	var wreck_start := traffic.global_position
	var stopped_dist: float = entry.dist
	_check(strike >= damage.wreck_strength and damage.wrecked and entry.speed == 0.0, "Head-on crash wrecks moving traffic and stops its AI", {"strength": strike})
	_check(_has_fixed_impact_damage(strike), "Moving AI car still deals full fixed-obstacle damage", {"damage": game.car.damage})
	await _frames(14)
	var private_material := damage.paint_meshes[0].material_override as StandardMaterial3D
	var lights_off := not damage.brake_lights.visible and damage.lights.all(func(light: MeshInstance3D) -> bool: return not (light.material_override as StandardMaterial3D).emission_enabled)
	_check(damage.smoke != null and damage.smoke.emitting and damage.collider.disabled and lights_off and private_material != paint and paint.albedo_color == paint_color, "Traffic wreck has dark paint and smoke, power off and disabled collision")
	_check(traffic.global_position.distance_to(wreck_start) > 0.5 and traffic.global_position.y > 0.2 and damage.basis.y.dot(Vector3.UP) < 0.98 and is_equal_approx(entry.dist, stopped_dist), "Traffic wreck tumbles freely without advancing along the AI loop")
	var paused_pose := traffic.global_transform
	var paused_tilt := damage.transform
	game.toggle_pause()
	await _frames(16)
	_check(traffic.global_transform.is_equal_approx(paused_pose) and damage.transform.is_equal_approx(paused_tilt), "Traffic wreck pauses mid-tumble")
	game.start_run()
	await _frames(170)
	var settled := traffic.global_position
	await _frames(20)
	var lowest_vertex := INF
	for part: MeshInstance3D in damage.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			for vertex in part.mesh.get_faces():
				lowest_vertex = minf(lowest_vertex, part.to_global(vertex).y)
	_check(settled.distance_to(traffic.global_position) < 0.02 and absf(lowest_vertex) < 0.08 and damage.basis.y.dot(Vector3.UP) < 0.997 and is_equal_approx(entry.dist, stopped_dist), "Traffic wreck lands, slides to a stop and rests crookedly at street level", {"lowest_vertex": lowest_vertex})
	game.restart_run()
	_check(traffic.transform.is_equal_approx(damage.start_transform) and is_equal_approx(entry.dist, entry.start_dist), "Restart returns wrecked traffic to its original loop position")
	await _frames(20)
	var restored_lights := true
	for i in visible_lights.size():
		restored_lights = restored_lights and damage.lights[i].material_override == visible_lights[i]
	_check(not damage.wrecked and not damage.smoke.emitting and not damage.collider.disabled and damage.paint_meshes[0].material_override == paint and restored_lights and is_zero_approx(damage.wheels[0].rotation.y), "Restart restores traffic paint, headlights, wheels, smoke and collision")
	_check(entry.speed > 0.0 and absf(entry.dist - entry.start_dist) > 0.5, "Restored traffic resumes its AI loop")
	var toward := -traffic.global_basis.z
	var light_hit := traffic.apply_crash_impact(4499.0, toward, traffic.global_position + Vector3.UP)
	_check(light_hit == &"drum_hit" and damage.damage_ratio == 0.0 and not damage.smoke.emitting, "A gentle traffic hit leaves its bodywork intact")
	var dent := traffic.apply_crash_impact(4500.0, toward, traffic.global_position + Vector3.UP)
	_check(dent == &"drum_hit" and not damage.wrecked and damage.smoke.emitting and damage.chassis.scale.y < 1.0 and entry.hold >= 1.4 and damage.paint_meshes[0].material_override == paint, "Medium road impact dents, smokes and briefly holds traffic")
	var bus: CityActors.TrafficCar = actors.traffic_cars[0].body
	var bus_hit := bus.global_position + Vector3.UP
	_check(bus.damage.wreck_strength == 28000.0 and bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_hit" and not bus.damage.wrecked, "First cannon round dents the heavier bus")
	_check(bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_hit" and not bus.damage.wrecked, "Bus remains driveable after its second cannon round")
	_check(bus.apply_cannon_hit(Vector3.RIGHT, bus_hit) == &"drum_break" and bus.damage.wrecked, "Third cannon round wrecks the bus")
	game.restart_run()
	await _frames(10)
	_check(not bus.damage.wrecked and not bus.damage.smoke.emitting and not bus.damage.collider.disabled and damage.damage_ratio == 0.0 and entry.hold == 0.0, "Restart clears bus wreck and cumulative traffic damage")
	return true


func _verify_wreck_sweep() -> bool:
	var city := game.track as MetroCity
	var wall: Dictionary
	var wreck: CityActors.ParkedCar
	var push := Vector3.ZERO
	for body in city.actors.parked_bodies:
		var height := body.global_position + Vector3.UP
		for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var hit := _ray(height + direction * 3.0, height + direction * 8.0)
			if hit.get("collider") is Building and (hit.normal as Vector3).dot(-direction) > 0.99:
				wall = hit
				wreck = body
				push = direction
				break
		if wreck != null:
			break
	if not _check(wreck != null, "A parked car has a clear run to a nearby storefront"):
		return false
	var wall_normal: Vector3 = wall.normal
	var wall_offset := wall_normal.dot(wall.position)
	var start := wreck.global_position
	var closest := INF
	var approach := 0.0
	var bounced := false
	wreck.apply_crash_impact(wreck.damage.wreck_strength * 2.4, push, start + Vector3.UP)
	for frame in 155:
		await physics_frame
		var chassis: AABB = wreck.damage.chassis.global_transform * wreck.damage.chassis_bounds
		closest = minf(closest, wall_normal.dot(chassis.get_support(-wall_normal)) - wall_offset)
		approach = maxf(approach, (wreck.global_position - start).dot(push))
		bounced = bounced or wreck.damage._velocity.dot(push) < -0.2
	_check(approach > 0.6 and closest >= -0.05 and bounced, "A wreck reaches the storefront and rebounds without its chassis clipping inside", {"approach": approach, "clearance": closest, "bounced": bounced})
	game.restart_run()
	await _frames(4)
	wreck.global_position = Vector3(60.0, 3.0, CityLayout.BARRIER_LIMIT - 5.0)
	var limit := CityLayout.BARRIER_LIMIT - Vector2(wreck.damage.hull.x, wreck.damage.hull.z).length() * 0.5
	wreck.apply_crash_impact(wreck.damage.wreck_strength * 2.4, Vector3.BACK, wreck.global_position + Vector3.UP)
	var furthest := -INF
	for frame in 120:
		await physics_frame
		furthest = maxf(furthest, wreck.global_position.z)
	_check(furthest > CityLayout.BARRIER_LIMIT - 4.9 and furthest <= limit + 0.01 and absf(wreck.global_position.x) <= limit, "Even a wreck launched above a barrier stays within the hull-adjusted map bounds", {"furthest": furthest, "limit": limit})
	game.restart_run()
	return true


func _verify_settled_wreck_collision() -> bool:
	var city := game.track as MetroCity
	var wreck := city.actors.parked_bodies[0]
	await _place_at(Vector3(60.0, 0.76, 113.0), 0.0)
	wreck.global_transform = Transform3D(Basis.IDENTITY, Vector3(60.0, 0.0, 113.0))
	var damage := wreck.damage
	wreck.apply_crash_impact(damage.wreck_strength, Vector3.RIGHT, wreck.global_position + Vector3.UP)
	damage._velocity = Vector3.ZERO
	damage._spin = Vector3.ZERO
	await _frames(90)
	_check(damage._settled and damage.collider.disabled, "A settled wreck keeps the hull disabled while the player overlaps it")
	await _place_at(Vector3(60.0, 0.76, 100.0), 0.0)
	var shape := damage.collider.shape as BoxShape3D
	var right := damage.chassis.global_basis.x.normalized() * 3.0
	var center := damage.collider.global_position
	_check(not damage.collider.disabled and _ray(center + right, center - right).get("collider") == wreck, "The settled wreck has a solid hull once the player clears it")
	_check(shape.size.y < damage.hull.y and damage.collider.global_basis.y.is_equal_approx(damage.chassis.global_basis.y.normalized()), "The wreck hull follows the crushed chassis height and tilt")
	game.restart_run()
	await _frames(4)
	_check(not damage.collider.disabled and (damage.collider.shape as BoxShape3D).size.is_equal_approx(damage.hull) and damage.collider.basis.is_equal_approx(Basis.IDENTITY), "Restart restores the original vehicle collider shape and orientation")
	return true


func _verify_wreck_lane_blocking() -> bool:
	var city := game.track as MetroCity
	var actors := city.actors
	await _place_at(Vector3(-61.0, 0.76, 100.0), 0.0)
	var fleet := actors.traffic_cars
	var driver: Dictionary = fleet[1].duplicate()
	driver.pts = PackedVector2Array([Vector2(60.0, 155.0), Vector2(60.0, 95.0), Vector2(64.0, 95.0), Vector2(64.0, 155.0)])
	driver.segs = PackedFloat32Array([60.0, 64.0, 124.0, 128.0])
	driver.total = 128.0
	for obstacle: PhysicsBody3D in [actors.parked_bodies[0], fleet[0].body]:
		var damage: CityActors.VehicleDamage = obstacle.damage
		var lane_traffic: Array[Dictionary] = [driver]
		if obstacle == fleet[0].body:
			lane_traffic.append(fleet[0])
		actors.traffic_cars = lane_traffic
		driver.dist = 0.0
		driver.speed = driver.cruise_speed
		driver.hold = 0.0
		actors._place_traffic_car(driver, 0.0)
		obstacle.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(60.0, 0.0, 140.0))
		obstacle.apply_crash_impact(damage.wreck_strength, Vector3.FORWARD, obstacle.global_position + Vector3.UP)
		damage._velocity = Vector3.ZERO
		damage._spin = Vector3.ZERO
		await _frames(185)
		_check(driver.braking and is_zero_approx(driver.speed) and driver.pos.z > 144.0, "Intact traffic stops behind a lane-blocking %s" % obstacle.name, {"speed": driver.speed, "position": driver.pos})
		obstacle.position.x = 72.0
		await _frames(200)
		_check(driver.pos.z < 138.0 and driver.speed > 1.0, "Traffic passes %s when the wreck clears the lane" % obstacle.name, {"speed": driver.speed, "position": driver.pos})
		damage.reset()
	actors.traffic_cars = fleet
	game.restart_run()
	return true


func _verify_disabled_crash_effects() -> bool:
	var city := game.track as MetroCity
	var car := city.actors.parked_bodies.back() as CityActors.ParkedCar
	var intensity := city.crash_effect_intensity
	city.crash_effect_intensity = 0.0
	car.apply_crash_impact(car.damage.wreck_strength, Vector3.FORWARD, car.global_position + Vector3.UP)
	await _frames(4)
	_check(car.damage.wrecked and car.damage.smoke == null, "Effects at zero produce a wreck without creating smoke")
	game.restart_run()
	await _frames(4)
	_check(not car.damage.wrecked and car.damage.smoke == null and not car.damage.collider.disabled, "Restart restores a wreck with effects disabled and no smoke node")
	city.crash_effect_intensity = 1.0
	car.apply_crash_impact(car.damage.wreck_strength, Vector3.FORWARD, car.global_position + Vector3.UP)
	await _frames(2)
	var existing_smoke := car.damage.smoke
	_check(existing_smoke != null and existing_smoke.emitting, "A wreck produces smoke when crash effects are enabled")
	city.crash_effect_intensity = 0.0
	await _frames(2)
	_check(existing_smoke != null and not existing_smoke.emitting and not existing_smoke.visible, "Turning off crash effects stops smoke from an existing wreck")
	city.crash_effect_intensity = intensity
	game.restart_run()
	return true


func _verify_narrow_alleys() -> bool:
	await _place_at(Vector3(-240.0, 0.76, 291.0), 0.0)
	_check(game.hud._lap.text == AppLocale.t("OLD TOWN ALLEYS"), "Old Town alley shows Old Town Alleys district", {"district": game.hud._lap.text})
	await _capture("04-old-town-alley")
	var start_z := game.car.position.z
	await _accelerate(220)
	_check(start_z - game.car.position.z > 30.0 and absf(game.car.position.x + 240.0) < 3.6 and game.car.grounded, "Drives cleanly through narrow Old Town cobblestone alley", {"pos": str(game.car.position)})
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
		if ped.kind == "crosswalk" and ped.signal_id == "core_w_n":
			target_ped = ped
			break
	actors.elapsed = (1.0 if target_ped.walk_axis == 0 else 12.0) - target_ped.signal_group * CityActors.HALF_CYCLE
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
	game.restart_run()
	var a: Vector2 = target_ped.a
	var b: Vector2 = target_ped.b
	var midpoint := a.lerp(b, 0.5)
	target_ped.dist = target_ped.total * 0.5
	var center := Vector3(midpoint.x, 0.0, midpoint.y)
	actors.step_city(1.0 / 60.0, center + Vector3.UP * 48.0)
	_check((target_ped.dodge as Vector2).is_zero_approx() and target_ped.hop == 0.0, "A pedestrian underneath an aircraft keeps walking without dodging")
	var road := (b - a).normalized().orthogonal()
	var forward := Vector3(road.x, 0.0, road.y)
	await _place_at(center - forward * 7.0 + Vector3.UP * 0.76, atan2(-forward.x, -forward.z))
	var dodge := 0.0
	var hop_height := 0.0
	Input.action_press("accelerate")
	for _i in range(100):
		await physics_frame
		dodge = maxf(dodge, (target_ped.dodge as Vector2).length())
		hop_height = maxf(hop_height, target_ped.node.position.y)
	Input.action_release("accelerate")
	_check(dodge > 0.4 and hop_height > 0.34 and (game.car.global_position - center).dot(forward) > 1.0 and game.car.damage == 0.0, "Ground approach makes the pedestrian hop and dodge while the car crosses without damage", {"dodge": dodge, "height": hop_height, "damage": game.car.damage})
	return true


func _verify_districts_plaza_and_train() -> bool:
	var city := game.track as MetroCity
	var checks_list := [
		[Vector3(-24.0, 0.76, 33.0), -0.35, "FINANCIAL CORE"],
		[Vector3(62.4, 0.76, 112.0), 0.0, "MIDTOWN STRIP"],
		[Vector3(-335.0, 0.76, -40.0), 0.0, "CIVIC CIRCLE"],
		[Vector3(-319.0, 0.76, -310.0), 0.0, "UPTOWN PARK"],
		[Vector3(-240.0, 0.76, 291.0), 0.0, "OLD TOWN ALLEYS"],
		[Vector3(0.0, 0.76, -355.0), 0.0, "TRANSIT QUARTER"],
		[Vector3(262.0, 0.76, -235.0), 0.0, "ARTS DISTRICT"],
		[Vector3(337.0, 0.76, 215.0), 0.0, "HARBORFRONT"],
	]
	for item in checks_list:
		await _place_at(item[0], item[1])
		_check(game.hud._lap.text == AppLocale.t(item[2]), "District updates to %s" % item[2], {"got": game.hud._lap.text})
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
	var rail := city.elevated_rail
	rail.reset_automatic()
	var train_x0 := rail.stock.locomotive.position.x
	for _i in range(120):
		city.update_city(Vector3(999.0, 0.0, 999.0), 1.0 / 60.0)
	_check(absf(rail.stock.locomotive.position.x - train_x0) > 10.0, "Elevated metro train glides across northern viaduct")
	_check(is_equal_approx(rail.stock.locomotive.position.z, -355.0), "Elevated train uses the extended northern corridor")
	var central := rail.network.station_for_id("central_terminal").stop_m
	for _i in range(480):
		rail.step_automatic(1.0 / 60.0)
		if rail.speed_mps == 0.0:
			break
	rail.step_automatic(1.0)
	_check(is_equal_approx(rail.network.location_at().y, central) and rail.speed_mps == 0.0, "Elevated train pauses at Central Terminal")
	await _place_at(Vector3(24.0, 0.76, -355.0), 0.35)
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


func _verify_building_impact() -> bool:
	await _select_vehicle("concrete_mixer")
	var building: Building
	var outside := Vector3.ZERO
	var inside := Vector3.ZERO
	var outward := Vector3.ZERO
	var candidates := game.track.get_node("CityBuildings").get_children()
	candidates.sort_custom(func(a: Node3D, b: Node3D) -> bool: return absf(sin(a.rotation.y * 2.0)) > absf(sin(b.rotation.y * 2.0)))
	for candidate: Building in candidates:
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var half := absf(candidate.size.dot(side)) * 0.5
			var normal := candidate.global_basis * side
			var face := candidate.global_position + normal * half + Vector3.UP * 1.75
			var from := face + normal * 10.0
			if _ray(from, face - normal).get("collider") == candidate:
				building = candidate
				outside = from
				inside = face - normal
				outward = normal
				break
		if building != null:
			break
	if not _check(building != null and building.is_in_group(&"breakable_buildings"), "Metro City streetscape uses accessible breakable structures"):
		return false
	var approach := outside - Vector3.UP * 0.97
	await _place_at(approach, atan2(outward.x, outward.z))
	_check(_ray(outside, inside).get("collider") == building, "Intact Metro City building has solid exterior collision")
	game.car.linear_velocity = -outward * 22.0
	var strike := await _accelerate_into(building, 60)
	await _frames(2)
	var ruin: MeshInstance3D
	if building.damage_art != null:
		ruin = building.damage_art.get_node_or_null("FallenStructure") as MeshInstance3D
	_check(strike >= Building.COLLAPSE[building.kind] and building.damage_stage == 3 and ruin != null and ruin.mesh != null and game.car.damage > 0.0, "Heavy road vehicle collapses a Metro City building into visible ruins", {"strength": strike, "yaw": building.rotation.y})
	_check(_ray(outside, inside).get("collider") != building, "Building collapse clears the struck passage")
	game.restart_run()
	await _frames(12)
	_check(building.damage_stage == 0 and building.damage_art == null and _ray(outside, inside).get("collider") == building, "Restart restores the intact Metro City building and collision")
	return true


func _verify_aircraft_taxi() -> bool:
	await _select_vehicle("airfield_plane", "10-metro-garage-ticket")
	var before := game.car.global_position
	_check(game.car.is_aircraft and game.car.grounded and before.distance_to(CityLayout.AIRFIELD_SPAWN) < 1.5, "Aircraft spawns grounded on wide western boulevard", {"pos": str(before)})
	await _accelerate(150)
	_check(before.z - game.car.global_position.z > 14.0 and game.car.grounded, "Aircraft taxis cleanly along boulevard", {"dist": before.z - game.car.global_position.z})
	return true


func _select_vehicle(id: String, garage_capture := "") -> void:
	if game.running:
		game.toggle_pause()
		await process_frame
	game.hud.selection_requested.emit()
	await process_frame
	if not garage_capture.is_empty():
		await _capture(garage_capture)
	var target := RacingGame.VEHICLE_IDS.find(id)
	while game.vehicle_index != target:
		game.hud.vehicle_requested.emit()
		await process_frame
	game.hud._drive_button.pressed.emit()
	await _frames(35)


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
	var throttle := Driver.cruise_action(game.car)
	Input.action_press(throttle)
	for _i in count:
		if not game.running and game._started:
			game.start_run()
		await physics_frame
	Input.action_release(throttle)


func _accelerate_into(target: PhysicsBody3D, frame_limit: int) -> float:
	var strengths: Array[float] = []
	var collect := func(body: PhysicsBody3D, strength: float, _normal: Vector3) -> void:
		if body == target:
			strengths.append(strength)
	game.car.free_drive_impact.connect(collect)
	var throttle := Driver.cruise_action(game.car)
	Input.action_press(throttle)
	for _i in frame_limit:
		await physics_frame
		if not strengths.is_empty():
			break
	Input.action_release(throttle)
	game.car.free_drive_impact.disconnect(collect)
	return strengths[0] if not strengths.is_empty() else 0.0


func _has_fixed_impact_damage(strength: float) -> bool:
	var safe_speed := 4.0 + game.car.mass * 0.0009
	var expected := clampf((strength / game.car.mass - safe_speed) / ArcadeCar.CRUSH_SPEED_RANGE, 0.0, 1.0)
	return expected > 0.0 and is_equal_approx(game.car.damage, expected)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [game.car.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(query)


func _tap(button: Button) -> void:
	var position := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = position
		touch.pressed = pressed
		root.push_input(touch, true)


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
