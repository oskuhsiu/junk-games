extends "res://tests/metro_repair_smoke.gd"

const PortAlder = preload("res://scripts/port_alder.gd")
const Sites = preload("res://scripts/metro_city_facilities.gd")
const Fleet = preload("res://assets/cars/vehicle_bodywork.gd")
const Recovery = preload("res://scripts/metro_crane_recovery.gd")
const Forklift = preload("res://scripts/metro_forklift_duty.gd")
const VEHICLES := {
	"repair": "family_sedan", "police": "patrol_car", "er": "ambulance",
	"transit": "baggage_tug", "warehouse": "box_truck", "transfer": "refuse_truck",
}
const SIZES := {
	"police": Vector2(40, 40), "er": Vector2(32, 30), "repair": Vector2(24, 36),
	"transit": Vector2(48, 38), "warehouse": Vector2(44, 40), "transfer": Vector2(18, 22),
}
const SOLIDS := {
	"police": ["PoliceSubstation"], "er": ["Clinic", "Canopy", "CrossBadge"],
	"repair": ["Canopy", "BackWall", "WestWall", "EastWall"],
	"transit": ["TerminalHall", "ClaimMouth", "SideDoor", "EquipmentBase", "RecyclingPad"],
	"warehouse": ["WarehouseHall", "LoadingDock", "RackALow", "RackAHigh", "RackBLow", "RackBHigh"],
	"transfer": ["TransferHall", "DumpCanopy", "Hopper"],
}
const NEARBY_BAGGAGE_SPACES := {
	"West End": [["foundry_south__west_south_outer", 168, -1], ["west_market_outer__west_market_inner", 32, -1]],
	"East Shore": [["east_north_outer__east_mid_outer", 56, -1], ["east_north_outer__east_mid_outer", 152, -1]],
	"Northgate": [["north_terminal_outer__north_arts_outer", 112, 1], ["north_terminal_outer__north_arts_outer", 208, -1]],
	"Southbank": [["south_marina_outer__gardens_east", 40, -1], ["south_marina_outer__south_marina_inner", 32, 1]],
	"North Heights": [["heights_west__heights_east", 32, -1], ["heights_east__north_arts_outer", 48, 1]],
	"Foundry Row": [["foundry_north__foundry_center", 144, 1], ["foundry_north__foundry_center", 40, -1]],
	"Quayside": [["quay_north__quay_south", 32, -1], ["quay_north__quay_south", 104, 1]],
	"South Gardens": [["gardens_west__gardens_east", 32, 1], ["gardens_west__gardens_east", 104, -1]],
}
const MOVED := {
	307: Vector2(-1007, -205.8916), 308: Vector2(-1007, -263.4435), 336: Vector2(-1040.195, -136),
	315: Vector2(289.2146, -1047), 316: Vector2(291.5037, -1009),
	328: Vector2(-352.2949, -1007), 330: Vector2(-348.3314, -1045),
}
const ORIGINAL_STOREFRONTS := "cdbf0ab2e482080f1dfe3f06bec7068a2c7d57f80b1903c27990bcaddf05429a"
const PLAN := {
	"West End": [
		"west_market_outer__west_south_outer -76", "west_market_inner__ring_w_old -104", "west_park_outer__west_park_inner 56",
		"west_market_outer__west_south_outer 76", "west_park_outer__west_civic_outer -96", "west_market_inner__ring_w_old 104",
		"west_market_inner__west_south_inner -76", "west_park_inner__ring_w_park 104", "west_south_inner__ring_w_s -104",
	],
	"East Shore": [
		"east_north_outer__quay_north -76", "ring_e_arts__east_shore_inner 96", "east_north_inner__east_mid_inner -100",
		"east_north_outer__east_mid_outer -104", "east_north_outer__east_mid_outer 112", "east_shore_inner__east_shore_outer -108",
		"ring_e_arts__east_shore_inner -120", "east_mid_inner__east_mid_outer 108", "east_north_inner__east_north_outer -116",
	],
	"Northgate": [
		"north_park_outer__north_park_inner -108", "north_park_outer__north_park_inner 108", "north_park_inner__ring_n_park -104",
		"north_terminal_outer__north_arts_outer 160", "north_park_outer__north_terminal_outer 128", "north_park_inner__ring_n_park 104",
		"north_terminal_outer__north_arts_outer -160", "north_terminal_inner__north_arts_inner -160", "north_park_outer__north_terminal_outer -128",
	],
	"Southbank": [
		"south_west_outer__south_market_outer 96", "south_market_outer__south_financial_outer -92", "south_financial_outer__south_marina_outer -60",
		"south_financial_outer__south_marina_outer 60", "south_west_outer__south_market_outer -96", "south_financial_inner__south_marina_inner -60",
		"south_market_outer__south_financial_outer 92", "south_market_inner__south_financial_inner 92", "south_west_outer__south_west_inner -112",
	],
	"North Heights": [
		"heights_east__north_arts_outer -24", "heights_west__heights_east -556", "heights_east__north_arts_outer -68",
		"north_park_outer__heights_west -128", "north_park_outer__heights_west -180", "heights_west__heights_east 552",
		"north_park_outer__heights_west 112", "heights_east__north_arts_outer 84", "north_park_outer__heights_west -152",
	],
	"Foundry Row": [
		"west_park_outer__foundry_north 124", "foundry_south__west_south_outer 64", "west_civic_outer__foundry_center 168",
		"foundry_north__foundry_center -92", "west_park_outer__foundry_north -124", "west_civic_outer__foundry_center -116",
		"foundry_center__foundry_south -164", "foundry_south__west_south_outer -88", "foundry_center__foundry_south 160",
	],
	"Quayside": [
		"east_north_outer__quay_north -180", "quay_north__quay_south -288", "quay_south__east_shore_outer 28",
		"east_north_outer__quay_north -128", "east_north_outer__quay_north 124", "east_north_outer__quay_north 160",
		"quay_north__quay_south 164", "quay_north__quay_south -192", "quay_south__east_shore_outer -84",
	],
	"South Gardens": [
		"south_west_outer__gardens_west 176", "south_marina_outer__gardens_east 120", "gardens_west__gardens_east -400",
		"south_west_outer__gardens_west 128", "south_marina_outer__gardens_east 160", "south_west_outer__gardens_west -112",
		"south_marina_outer__gardens_east -112", "gardens_west__gardens_east -240", "south_west_outer__gardens_west -136",
	],
}

class WarehouseVisuals extends "res://scripts/metro_city_scenery.gd":
	var bounds: Array[AABB] = []

	func box(_parent: Node3D, center: Vector3, size: Vector3, _color: Color, _solid_name := "", orientation := Basis.IDENTITY) -> void:
		bounds.append(Transform3D(orientation, center) * AABB(-size * 0.5, size))


var _space: PhysicsDirectSpaceState3D
var _exclusions: Array[RID] = []


func _run() -> void:
	root.size = Vector2i(1100, 720)
	var city := City.new()
	root.add_child(city)
	await _frames(3)
	_space = city.get_world_3d().direct_space_state
	for body in city.actors.traffic_root.get_children():
		_exclusions.append(body.get_rid())
	_verify_plan(city)
	_verify_layout(city)
	_verify_driveways(city)
	_verify_rack_sweeps()
	_verify_materials_and_trees(city)
	_verify_queries(city)
	for site in Sites.outer_sites() + [city.facility_by_id("Midtown")]:
		_verify_site(city, site)
		if site.kind == "repair":
			_verify_recovery(city, site)
	print("District registry, layout, queries and clearances: %d checks, %d failures" % [checks, failures])
	var poses := {}
	for site in city.facilities():
		poses[site.id] = site.bay_pose
	RenderingServer.render_loop_enabled = false
	await _drive_from_spawn(city)
	city.queue_free()
	await process_frame
	await _setup_game()
	_check(game.track is PortAlder and not game.track is City and not game.track.has_node("DistrictFacilities"), "Port Alder loads without Metro sites")
	for kind: String in VEHICLES:
		var live_city := await _start_vehicle(VEHICLES[kind], true)
		if kind == "repair":
			_check(live_city.facilities().size() == poses.size() and live_city.facilities().all(func(s: Dictionary) -> bool: return poses[s.id] == s.bay_pose), "IDs and work positions persist across map reloads")
			if DisplayServer.get_name() != "headless":
				await _view_facilities(live_city)
		for site in live_city.facilities():
			if site.kind == kind and (site.outer or kind == "repair"):
				await _drive_site(site)
		print("Finished ", kind, " drives, failures ", failures)
	await _verify_rotated_repairs()
	game.queue_free()
	RenderingServer.render_loop_enabled = true
	await _frames(2)
	OS.delay_msec(120)
	await process_frame
	AppLocale.set_mode(AppLocale.LanguageMode.AUTO)
	print("Metro district sites: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _verify_plan(city: City) -> void:
	var by_id := {}
	var inner := {}
	for site in city.facilities() + Sites.planned_curbs():
		_check(not by_id.has(site.id), "Unique ID " + site.id)
		by_id[site.id] = site
		if site.kind in VEHICLES:
			var bound := city.facility_by_id(site.id)
			_check(bound.pose == site.pose and bound.entrance == site.entrance and bound.bay_pose == site.bay_pose, "Bound work pose " + site.id)
			if not site.outer:
				inner[site.kind] = true
	_check(inner.size() == 6 and city.facility_by_id("missing").is_empty(), "All six inner uses and no substitute for a missing ID")
	_check(Sites.outer_sites().size() == 48 and Sites.planned_curbs().size() == 24, "Eight districts with 48 sites and 24 reserved curbs")
	var columns := ["police", "er", "repair", "transit", "warehouse", "transfer", "bus", "taxi_a", "taxi_b"]
	for district: String in PLAN:
		for i in columns.size():
			var key: String = columns[i]
			var id := district.to_snake_case() + "_" + key
			if id == "west_end_repair":
				id = "WestEnd"
			var site: Dictionary = by_id[id]
			var row: PackedStringArray = PLAN[district][i].split(" ")
			var distance := row[1].to_int()
			var edge := Roads.edge_by_id(row[0])
			var sample := Roads.sample_edge(edge, absi(distance))
			var inward: Vector2 = sample.right * signi(distance)
			var curb: Vector2 = sample.pos + inward * edge.width * 0.5
			var kind := "taxi" if key.begins_with("taxi") else key
			_check(site.district == district and site.kind == kind and site.edge_id == row[0] and site.dist_m == absi(distance)
				and site.side == signi(distance) and site.entrance.distance_to(curb) < 0.001 and site.dir.dot(sample.dir) * site.side > 0.999,
				id + " matches the directed design row and curb")
			_check(Layout.curb_reserved(curb), id + " reserves the curb")
			if kind not in VEHICLES:
				continue
			var front: Vector2 = curb if id == "WestEnd" else curb + inward * (edge.walk_width + 3)
			var pose: Transform3D = site.pose
			_check(site.size == SIZES[kind] and pose.origin.distance_to(Vector3(front.x, Roads.ground_height(front), front.y)) < 0.001
				and -pose.basis.z.dot(Vector3(inward.x, 0, inward.y)) > 0.999 and absf(site.footprint[0].distance_to(site.footprint[1]) - site.size.x) < 0.001
				and absf(site.footprint[1].distance_to(site.footprint[2]) - site.size.y) < 0.001, id + " footprint, height and orientation")
			for corner in site.footprint:
				_check(Roads.district_at(corner) == district and not Layout.landmark_reserved(corner)
					and Geometry2D.is_point_in_polygon(corner, Roads.shore_outline()), id + " inside district and clear of shore and landmarks")
			if id != "WestEnd":
				var middle: Vector3 = pose * Vector3(0, 0, -site.size.y * 0.5)
				_check(Roads.footprint_clear_of_roads(Vector2(middle.x, middle.z), site.size * 0.5, pose.basis.get_euler().y, 1),
					id + " building plot clears roads and sidewalks")
	_check(city.facility_by_id("Midtown").entrance == Vector2(0, 439) and city.facility_by_id("WestEnd").entrance == Vector2(-814, -226),
		"Original repair entrances")
	_check(city.police_station.global_position.distance_to(city.facility_by_id("metro_police").bay_pose.origin) <= 0.11
		and city.facility_by_id("metro_hospital").bay_pose.origin == Vector3(-212, 0.045, 317), "Original police and ER")
	_check(city.elevated_rail.network.stations.size() == 5 and city.has_node("CentralTerminal") and city.near_rail_entry(Vector3(0, 0.76, -370)),
		"Central Terminal still serves the five-station railway")
	_check(Roads.bus_stop_anchors().size() == 16 and Roads.taxi_poi_anchors().size() == 32 and city.bus_service.all_stops().size() == 16,
		"All reserved curbs serve buses and taxis alongside the original stops")


func _verify_layout(city: City) -> void:
	var signatures := PackedStringArray()
	var lots := Layout.buildings()
	var zones: Array[PackedVector2Array] = []
	for site in Sites.outer_sites() + Sites.planned_curbs():
		_check(_outside(zones, site.footprint), site.id + " has a separate plot or curb")
		if site.kind in VEHICLES and site.apron.has_area():
			_check(_outside(zones, site.driveway), site.id + " has a separate driveway")
			zones.append(site.driveway)
		zones.append(site.footprint)
	for district: String in NEARBY_BAGGAGE_SPACES:
		var hub := city.facility_by_id(district.to_snake_case() + "_transit")
		for row: Array in NEARBY_BAGGAGE_SPACES[district]:
			var edge := Roads.edge_by_id(row[0])
			var sample := Roads.sample_edge(edge, row[1])
			var center: Vector2 = sample.pos + sample.right * row[2] * (edge.width * 0.5 - 4.75)
			var pose := Roads.road_pose(center, sample.dir * row[2], 1.5)
			var space := Sites.polygon(pose, Rect2(-3, -10, 6, 20))
			_check(Roads.district_at(center) == district and _outside(zones, space)
				and _occupants(pose, Vector3.ZERO, Vector3(6, 4, 20)).is_empty()
				and not Roads.route_to_curb(center, sample.dir * row[2], hub).is_empty(), district + " has a clear street pickup and a return to the hub")
	for i in lots.size():
		var b := lots[i]
		if b.backdrop:
			continue
		if MOVED.has(i):
			var before: Vector2 = MOVED[i]
			_check(before.distance_to(b.center) > 10 and Roads.district_at(before) == Roads.district_at(b.center)
				and zones.any(func(zone: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(before, zone)), "Rehouse original lot %d within its district" % i)
		else:
			signatures.append("%s|%s|%s|%s" % [b.center, b.sign, b.alley_sign, b.sign_face])
		var half := Vector2(b.size.x, b.size.z) * 0.5
		var corners := Layout.lot_corners(b.center, half, b.yaw)
		_check(_outside(zones, corners), "Clear of ordinary building %d" % i)
	_check(signatures.size() == 349 and "\n".join(signatures).sha256_text() == ORIGINAL_STOREFRONTS, "Every unmoved storefront keeps its location, signs and facing")
	var food := lots[337]
	var door: Vector2 = food.center + Vector2.RIGHT * (food.size.z * 0.5)
	var road := Roads.distance_to_roads(door)
	var lane := Vector2(-1076.85, -136)
	var signs := city.get_node("CityBuildings").get_child(337).find_children("*", "Label3D", false, false)
	_check(food.sign == "BISTRO" and food.sign_face == 0 and food.center.distance_to(Vector2(-1101.57, -136)) < 0.01
		and signs.size() > 0 and signs[0].text == "BISTRO" and signs[0].global_basis.z.x > 0.99 and road.edge.id == "foundry_north__foundry_center"
		and door.distance_to(lane) < 10 and not Layout.curb_reserved(lane, 3) and Roads.compute_route(Vector2(62.4, 112), lane).valid,
		"Foundry Row BISTRO retains its sign and reachable same-side pickup")
	var spots := Layout.parked_spots()
	_check(spots.size() == 309 and spots[273].pos.distance_to(Vector3(269.55, 0, -1043)) > 10
		and Roads.district_at(Vector2(spots[273].pos.x, spots[273].pos.z)) == "North Heights", "North Heights parking space relocated")
	for spot in spots:
		var pt := Vector2(spot.pos.x, spot.pos.z)
		_check(_outside(zones, Layout.lot_corners(pt, Vector2(1.25, 3.5), spot.yaw)) and pt.distance_to(lane) > 6, "Parking clearance at %s" % pt)
	for label: Label3D in city.find_children("*", "Label3D", true, false):
		if city.get_node("DistrictFacilities").is_ancestor_of(label) or city.get_node("RepairStations").is_ancestor_of(label):
			continue
		var p := Vector2(label.global_position.x, label.global_position.z)
		var own_stop := Sites.planned_curbs().any(func(curb: Dictionary) -> bool:
			return curb.kind == "bus" and Geometry2D.is_point_in_polygon(p, curb.footprint) \
				and city.get_node("StreetFurniture/BusShelter_" + curb.district.to_snake_case()).is_ancestor_of(label))
		_check(own_stop or not Layout.district_reserved(p, 0), "Sign clear of other reserved sites " + label.text)
	for curb in Sites.planned_curbs():
		if curb.kind == "taxi":
			_clear(curb, Vector3.ZERO, Vector3(24, 7, 8.9), "taxi curb")
			continue
		var shelter := city.get_node("StreetFurniture/BusShelter_" + curb.district.to_snake_case())
		var hits := _occupants(curb.pose, Vector3.ZERO, Vector3(36, 7, 8.9))
		_check(not hits.is_empty() and hits.all(func(hit: Dictionary) -> bool: return shelter.is_ancestor_of(hit.collider)),
			curb.id + " reserved curb contains only its own shelter")
		_clear(curb, Vector3.BACK * 2.15, Vector3(12.5, 7, 4.2), "boarding bay")


func _outside(zones: Array[PackedVector2Array], corners: PackedVector2Array) -> bool:
	for zone in zones:
		if not Geometry2D.intersect_polygons(zone, corners).is_empty():
			return false
	return true


func _verify_driveways(city: City) -> void:
	var asphalt: Array[PackedVector2Array] = []
	for patches: Array in Roads.pavement_polygons().values():
		asphalt.append_array(patches)
	var area := 0.0
	for site in Sites.outer_sites():
		if site.id == "WestEnd":
			_check(site.driveway.is_empty(), "West End apron already starts at the curb")
			continue
		var drive: PackedVector2Array = site.driveway
		_check(drive.size() >= 4 and _outside(asphalt, drive), site.id + " driveway clears every asphalt polygon")
		var triangles := Geometry2D.triangulate_polygon(drive)
		var coverage := 0.0
		for i in range(0, triangles.size(), 3):
			var a := drive[triangles[i]]
			coverage += absf((drive[triangles[i + 1]] - a).cross(drive[triangles[i + 2]] - a)) * 0.5
		_check(coverage >= site.apron.get_area() * 0.99, site.id + " retains the full street approach")
		area += coverage
	var arrays: Array = city.get_node("FacilityDriveways").mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var rendered := 0.0
	for i in range(0, indices.size(), 3):
		var triangle := PackedVector2Array()
		for j in 3:
			var vertex := vertices[indices[i + j]]
			triangle.append(Vector2(vertex.x, vertex.z))
		_check(_outside(asphalt, triangle), "Driveway surface %d clears the asphalt" % i)
		rendered += absf((triangle[1] - triangle[0]).cross(triangle[2] - triangle[0])) * 0.5
	_check(is_equal_approx(area, rendered), "Rendered and registered driveway areas agree")


func _verify_rack_sweeps() -> void:
	var equipment := Forklift.Equipment.new()
	var pallet := equipment.pallet(equipment, 0)
	var load_bounds := AABB()
	for part in pallet.get_children():
		if part is MeshInstance3D:
			var piece: AABB = part.transform * part.get_aabb()
			load_bounds = load_bounds.merge(piece) if load_bounds.has_volume() else piece
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.exclude = _exclusions
	for site in Sites.outer_sites():
		if site.kind != "warehouse":
			continue
		var visuals := WarehouseVisuals.new()
		City.CityScenery.Yard.build_warehouse(equipment, site, visuals)
		for key: String in ["rack_a", "rack_b"]:
			for socket: Vector3 in Forklift.Equipment.RACK_DECKS:
				var stop: Vector3 = site.anchors[key] + socket
				var carry := Vector3(stop.x, Forklift.TRAVEL_LIFT, stop.z)
				var reach := Vector3.BACK * 3.1
				for move: Array in [[carry + reach, carry], [carry, stop], [stop, stop + reach]]:
					var start: Vector3 = move[0]
					var end: Vector3 = move[1]
					box.size = load_bounds.size + (end - start).abs()
					var sweep := AABB(load_bounds.position + start.min(end), box.size)
					query.transform = site.pose.translated_local(sweep.get_center())
					var label := "%s %s loaded sweep at %.2f m from %s to %s" % [site.id, key, socket.y, start, end]
					_check(_space.intersect_shape(query, 1).is_empty(), label + " clears colliders")
					_check(not visuals.bounds.is_empty() and not visuals.bounds.any(func(part: AABB) -> bool: return part.intersects(sweep)),
						label + " clears visible supports")
	equipment.free()


func _verify_materials_and_trees(city: City) -> void:
	var palette := {}
	var finishes := {}
	for site in Sites.outer_sites():
		finishes[site.id] = {}
		for paint: Color in [site.facade, site.roof]:
			var key := paint.to_rgba32()
			if not palette.has(key):
				palette[key] = []
			palette[key].append(site)
	var crowns := 0
	var blocked := 0
	var leaf := City.CityScenery.LEAF.to_rgba32()
	for batch: MeshInstance3D in city.get_node("CityBatchedGeometry").get_children():
		var arrays := batch.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_COLOR] == null or not batch.is_visible_in_tree():
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in vertices.size():
			if vertices[i].y < 1:
				continue
			var point := Vector2(vertices[i].x, vertices[i].z)
			var color := colors[i].to_rgba32()
			if color == leaf:
				crowns += 1
				if Layout.district_reserved(point, 0):
					blocked += 1
			if palette.has(color):
				for site: Dictionary in palette[color]:
					if Geometry2D.is_point_in_polygon(point, site.footprint):
						finishes[site.id][color] = true
	_check(crowns > 0 and blocked == 0, "Tree crowns clear the plots, driveways and planned stops")
	for site in Sites.outer_sites():
		if site.kind == "police":
			if DisplayServer.get_name() == "headless":
				continue
			var mesh: MultiMesh = city.get_node("DistrictFacilities/" + site.id + "/PoliceSubstation/Facade").multimesh
			for i in mesh.instance_count:
				var paint := mesh.get_instance_color(i).to_rgba32()
				if paint in [site.facade.to_rgba32(), site.roof.to_rgba32()]:
					finishes[site.id][paint] = true
		_check(finishes[site.id].size() == 2, site.id + " shows district wall and roof finishes")


func _verify_queries(city: City) -> void:
	var circle := Roads.edge_by_id("circle_0__circle_1")
	var start := Roads.sample_edge(circle, circle.length - 2.0)
	for kind: String in VEHICLES:
		var south := city.facility_by_id("southbank_" + kind)
		var road := Roads.sample_edge(Roads.edge_by_id(south.edge_id), south.dist_m)
		var across: Vector2 = road.pos - Roads.right_of(south.dir) * 3
		var nearest := city.closest_facility(kind, across, -south.dir)
		_check(nearest.site.id == "south_gardens_" + kind and nearest.distance > 100
			and nearest.site.kind == kind, kind + " compares directed detours even when another entrance is opposite")
		var near: Vector2 = south.pos - south.dir * 18
		var direct := city.closest_facility(kind, near, south.dir)
		_check(direct.site.id == south.id and absf(direct.distance - 18) < 0.001, kind + " same-side arrival")
		var past: Vector2 = south.pos + south.dir * 18
		var inferred := Roads.route_to_curb(past, Vector2.ZERO, south)
		var directed := Roads.route_to_curb(past, south.dir, south)
		var approach: PackedVector2Array = inferred.polyline
		_check(inferred.distance_m > 18 and is_equal_approx(inferred.distance_m, directed.distance_m)
			and approach[0].direction_to(approach[1]).dot(south.dir) > 0.99
			and approach[-2].direction_to(approach[-1]).dot(south.dir) > 0.99,
			kind + " keeps the lane and arrival direction after passing the entrance")
		var eligible := city.closest_facility(kind, near, south.dir, false, func(s: Dictionary) -> bool: return s.id != south.id)
		_check(eligible.site.kind == kind and eligible.site.id != south.id and eligible.site.serviceable
			and city.facility_by_id(south.id).entrance == south.entrance, kind + " excludes an unavailable station without rebinding")
		var detour := city.closest_facility(kind, start.pos, -start.dir)
		var path: PackedVector2Array = detour.path
		_check(detour.site.kind == kind and path[0].direction_to(path[1]).dot(start.dir) > 0.99
			and path[-2].direction_to(path[-1]).dot(detour.site.dir) > 0.99, kind + " leaves the roundabout in its legal direction and reaches the correct curb")
		var blocked := south.duplicate()
		blocked.edge_id = circle.id
		blocked.dist_m = circle.length - 1
		blocked.side = -1
		var options: Array[Dictionary] = [blocked, eligible.site]
		var reachable := Sites.closest(options, kind, start.pos)
		_check(reachable.site.id == eligible.site.id and Sites.closest([blocked], kind, start.pos).is_empty(),
			kind + " ignores a nearby entrance on the wrong side of a one-way street")
	var passed := Vector3(-18, 0.76, 863.15)
	city.request_repair_navigation(passed, Vector3.LEFT)
	var navigation := city.step_navigation(passed, Vector3.LEFT, 0.25)
	_check(navigation.target_name == "Midtown Repair" and is_equal_approx(city.active_route.distance_m, 542),
		"Repair GPS chooses Midtown over a backwards approach to Southbank")
	city.dismiss_repair_navigation(false)
	var civic := Vector3(-280, 0.76, -36)
	city.request_repair_navigation(civic, Vector3.RIGHT)
	navigation = city.step_navigation(civic, Vector3.RIGHT, 0.25)
	_check(navigation.next_turn == "roundabout" and is_equal_approx(navigation.turn_dist_m, 56),
		"Repair GPS announces the roundabout 56 metres ahead")
	city.dismiss_repair_navigation(false)
	for site in Sites.outer_sites():
		var home := city.closest_facility(site.kind, site.pos, site.dir)
		_check(home.site.id == site.id and home.distance < 0.05, site.id + " can serve a vehicle at its own curb")


func _verify_site(city: City, site: Dictionary) -> void:
	var group := "RepairStations/" if site.kind == "repair" else "DistrictFacilities/"
	var station := city.get_node(group + site.id) as Node3D
	var labels := station.find_children("*", "Label3D", true, false)
	_check(station.global_transform.is_equal_approx(site.pose) and labels.any(func(label: Label3D) -> bool:
		return label.is_visible_in_tree() and not label.text.is_empty() and label.global_basis.z.dot(site.pose.basis.z) > 0.99), site.id + " visible service sign faces the road")
	for node_name: String in SOLIDS[site.kind]:
		var body := station.get_node(node_name) as StaticBody3D
		_check(body.collision_layer & 1 and body.get_child(0) is CollisionShape3D and not body.get_child(0).disabled, site.id + " solid " + node_name)
	var size: Vector2 = site.size
	var center := Vector3(0, 0, -size.y * 0.5)
	var hits := _occupants(site.pose, center, Vector3(size.x - 0.02, 16, size.y - 0.02))
	_check(not hits.is_empty() and hits.all(func(hit: Dictionary) -> bool: return station.is_ancestor_of(hit.collider)),
		site.id + " plot contains only its own static bodies")
	_check(station.find_children("*", "PhysicsBody3D", true, false).all(func(node: Node) -> bool: return node is StaticBody3D)
		and station.find_children("*", "GPUParticles3D", true, false).is_empty()
		and station.find_children("*", "MeshInstance3D", true, false).all(func(node: Node) -> bool: return node is Label3D),
		site.id + " no idle vehicles, people, fires or loose loads")
	var apron: Rect2 = site.apron
	if apron.has_area():
		_clear(site, Vector3.BACK * apron.size.y * 0.5, Vector3(apron.size.x, 7, apron.size.y - 0.02), "driveway")
	var a: Dictionary = site.anchors
	_clear(site, a.camera, Vector3.ONE * 0.2, "camera")
	match site.kind:
		"police":
			_check(site.bay.size == Vector2(11, 17) and station.has_node("PoliceSubstation/PoliceBadge")
				and station.get_node("PoliceSubstation/Facade").multimesh.instance_count > 20, site.id + " badge and forecourt")
			_clear(site, Vector3(0, 0, -10), Vector3(11, 3, 17), "forecourt")
			_clear(site, Vector3(2.5, 0.1, -15), Vector3(1.6, 2, 12), "escort lane")
			_clear(site, site.door, Vector3(0.9, 2, 0.9), "police entrance")
		"er":
			_clear(site, Vector3(0, 0, -16.5), Vector3(2, 2.2, 6.5), "stretcher from rear doors to ER")
			_check(site.bay_pose.basis.z.dot(site.pose.basis.z) < -0.99 and station.get_node("Canopy").position.z > site.door.z, site.id + " covered reverse bay")
		"repair":
			_check(site.bay.size == Vector2(16, 22), site.id + " painted repair area")
			_clear(site, a.unload, Vector3(15.98, 6.95, 21.98), "seven metre crane envelope")
			for offset: Vector3 in [Vector3.UP * 7, Vector3.RIGHT * 8, Vector3.LEFT * 8, Vector3.FORWARD * 11]:
				_check(not _occupants(site.pose, a.unload + offset, Vector3.ONE * 0.18).is_empty(), site.id + " canopy and walls border the bay")
			var outside: Vector3 = site.pose * (a.unload + Vector3.RIGHT * 7.8)
			_check(not city.encloses_repair_footprint(Rect2(Vector2(outside.x, outside.z) - Vector2.ONE, Vector2.ONE * 2)), site.id + " rejects overhang")
		"transit":
			for at: Vector3 in [a.claim, a.side_door]:
				_clear(site, at, Vector3(0.8, 2, 0.8), "walk to entrance")
			_clear(site, a.side_door + Vector3.RIGHT * 2.3, Fleet.CHASSIS[Fleet.Kind.MAIL_VAN].size, "mail van")
			_clear(site, a.crane, Vector3(3.5, 4, 6.5), "deployed stabilizers")
			var crane := ArcadeCar.new()
			crane.vehicle_index = Fleet.Kind.MOBILE_CRANE
			crane.freeze = true
			root.add_child(crane)
			crane.global_transform = site.pose.translated_local(a.crane + Vector3.UP * 0.675)
			for pad: Vector3 in [a.equipment, a.staging, a.recycle]:
				_clear(site, pad + Vector3.UP * 0.36, Vector3(0.86, 3.5, 0.66), "hoist path")
				var eye: Vector3 = site.pose * (pad + Vector3.UP * 1.45)
				crane.reach_with_crane(eye, 1.0)
				_check(crane.work_tip_world().distance_to(eye) < 0.02, site.id + " crane reaches equipment")
			crane.free()
			for pickup: Vector3 in [a.pickup_a, a.pickup_b]:
				_clear(site, pickup, Fleet.CHASSIS[Fleet.Kind.BAGGAGE_TUG].size, "pickup")
			_clear(site, Vector3(0, 0, -11), Vector3(3, 2.5, 19), "tug and two carts")
		"warehouse":
			for rack: Vector3 in [a.rack_a, a.rack_b]:
				_clear(site, rack + Vector3.FORWARD * 0.87, Fleet.CHASSIS[Fleet.Kind.FORKLIFT].size, "fork insertion")
				for deck: float in [0.65, 2.20]:
					_clear(site, rack + Vector3(0, deck, -2.1), Vector3(1.84, 1.18, 1.48), "loaded pallet on rack")
			for at: Vector3 in [a.pallet_a, a.pallet_b, a.recovery, a.handover]:
				_clear(site, at, Fleet.CHASSIS[Fleet.Kind.FORKLIFT].size, "forklift work bay")
		"transfer":
			_clear(site, Vector3(0, 0, -12), Fleet.CHASSIS[Fleet.Kind.REFUSE_TRUCK].size, "dump truck")
			_clear(site, a.hopper + Vector3.UP * 0.69, Vector3(0.79, 1.1, 0.66), "full load")


func _occupants(pose: Transform3D, at: Vector3, size: Vector3) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	query.shape = box
	query.exclude = _exclusions
	query.transform = pose.translated_local(at + Vector3.UP * (size.y * 0.5 + 0.03))
	return _space.intersect_shape(query, 64)


func _clear(site: Dictionary, at: Vector3, size: Vector3, label: String) -> void:
	var hits := _occupants(site.pose, at, size)
	_check(hits.is_empty(), "%s %s clearance %s" % [site.id, label, hits.map(func(hit: Dictionary) -> NodePath: return hit.collider.get_path())])


func _verify_recovery(city: City, site: Dictionary) -> void:
	var car := ArcadeCar.new()
	car.vehicle_index = RacingGame.VEHICLE_IDS.find("family_sedan")
	root.add_child(car)
	var start: Vector2 = site.pos - site.dir * 17
	car.reset_to(Transform3D(Basis.looking_at(Vector3(site.dir.x, 0, site.dir.y)), Vector3(start.x, 0.76, start.y)))
	var dispatch := city.crane_recovery_route(car.global_position, -car.global_basis.z)
	var crane := Recovery.new()
	city.add_child(crane)
	crane.setup(car, dispatch)
	var complete := false
	for step in 450:
		if crane.advance(0.05):
			complete = true
			break
	_check(complete and crane.station_name == site.name and city.encloses_repair_vehicle(car)
		and car.global_position.distance_to(site.bay_pose.origin + Vector3.UP * 0.76) < 0.05
		and car.global_basis.z.dot(site.pose.basis.z) < -0.99, site.id + " crane backs in and unloads in the oriented bay")
	crane.release_car()
	crane.free()
	car.free()


func _view_facilities(city: City) -> void:
	var camera := Camera3D.new()
	city.add_child(camera)
	game.hud.hide()
	camera.make_current()
	RenderingServer.render_loop_enabled = true
	for site in Sites.outer_sites():
		var pose: Transform3D = site.pose
		camera.global_position = pose * Vector3(7, 14, 14)
		camera.look_at(pose * Vector3(0, 3, -site.size.y * 0.5))
		camera.reset_physics_interpolation()
		await RenderingServer.frame_post_draw
		_check(camera.is_current() and camera.is_position_in_frustum(pose * site.door), site.id + " entrance in frame on desktop")
		if OS.get_cmdline_user_args().has("--pictures") and site.district == "Foundry Row":
			root.get_texture().get_image().save_png("/tmp/wtfc03-%s.png" % site.kind)
	RenderingServer.render_loop_enabled = false
	camera.free()
	game.camera.make_current()
	game.hud.show()


func _drive_from_spawn(city: City) -> void:
	var fleet: Array[Dictionary] = []
	var spawn := city.get_spawn_transform()
	for site in city.facilities():
		if not site.outer:
			continue
		var route := Roads.route_to_curb(Vector2(spawn.origin.x, spawn.origin.z), Vector2.UP, site, true)
		if not _check(not route.is_empty() and route.polyline.size() > 1, site.id + " has a road path from spawn"):
			continue
		var car := ArcadeCar.new()
		car.vehicle_index = RacingGame.VEHICLE_IDS.find(VEHICLES[site.kind])
		car.collision_layer = 0
		car.free_drive_impacts = true
		car.hide()
		root.add_child(car)
		car.set_physics_process(false)
		for actor in city.actors.traffic_root.get_children():
			car.add_collision_exception_with(actor)
		car.reset_to(spawn)
		fleet.append({"car": car, "route": route.polyline, "leg": 1, "site": site})
	for tick in 24000:
		await physics_frame
		for i in range(fleet.size() - 1, -1, -1):
			var run := fleet[i]
			var car: ArcadeCar = run.car
			var path: PackedVector2Array = run.route
			var point := Vector2(car.position.x, car.position.z)
			var leg: int = run.leg
			var end := path[leg]
			var forward := -Vector2(car.basis.z.x, car.basis.z.z)
			var tangent := path[leg - 1].direction_to(end)
			var gap := (end - point).dot(tangent)
			if gap < 1.5 and leg < path.size() - 1:
				run.leg += 1
				continue
			var last := leg == path.size() - 1
			if car.obstacle_contact or tick == 23999 or (last and gap < 1.2 and car.speed_kph < 0.5):
				_check(not car.obstacle_contact and point.distance_to(run.site.pos) < 3 and car.grounded
					and forward.dot(run.site.dir) > 0.95 and car.speed_kph < 0.5,
					"%s drives from spawn and stops in its curb lane at %s" % [run.site.id, point])
				car.queue_free()
				fleet.remove_at(i)
				continue
			var next := tangent if last else end.direction_to(path[leg + 1])
			var aim := end - tangent * maxf(0, gap - 6) + next * maxf(0, 6 - gap)
			var approach := point.distance_to(path[-1])
			if approach < 30 and tangent.dot(run.site.dir) > 0.9:
				aim += (run.site.pos - path[-1]) * (1.0 - smoothstep(6, 30, approach))
			var steer := forward.angle_to(point.direction_to(aim)) * 3.0
			var target := 18.0 if not last and tangent.dot(next) > 0.98 else clampf((gap - 10.0) * 0.5, 4.5, 18.0)
			if absf(steer) > 0.35 or approach < 25:
				target = minf(target, 5)
			if last and gap < 1.2:
				car.set_controls(0, 0, 1)
				continue
			var speed := car.speed_kph / 3.6
			car.set_controls(steer, clampf(target - speed, 0, 1), clampf((speed - target - 0.5) * 0.5, 0, 1))
		if fleet.is_empty():
			break
