class_name MetroCityRoads
extends RefCounted

const Facilities = preload("res://scripts/metro_city_facilities.gd")

const HALF_EXTENT := 1140.0
const BARRIER_LIMIT := HALF_EXTENT - 14.0
const BOUNDS := Rect2(-HALF_EXTENT, -HALF_EXTENT, HALF_EXTENT * 2.0, HALF_EXTENT * 2.0)
const INNER_CITY_HALF_EXTENT := 500.0
const INNER_BOUNDS := Rect2(-INNER_CITY_HALF_EXTENT, -INNER_CITY_HALF_EXTENT, INNER_CITY_HALF_EXTENT * 2.0, INNER_CITY_HALF_EXTENT * 2.0)
const SKYLINE_Z := -1070.0
const SKYLINE_DECK := Rect2(-280.0, SKYLINE_Z - 9.0, 500.0, 18.0)
const SKYLINE_PROFILE := [
	Vector2(-280, -0.2), Vector2(-240, 0.6), Vector2(-210, 2.4), Vector2(-130, 9.6),
	Vector2(-100, 11.4), Vector2(-70, 12), Vector2(10, 12), Vector2(40, 11.4),
	Vector2(70, 9.6), Vector2(150, 2.4), Vector2(180, 0.6), Vector2(220, -0.2),
]
const CIVIC_CENTER := Vector2(-180.0, -40.0)
const CIVIC_RADIUS := 44.0
const PARK_CENTER := Vector2(-319.0, -235.0)
const PARK_RADII := Vector2(83.0, 75.0)
const MUSEUM_CENTER := Vector2(315.0, -186.0)
const VIADUCT_Z := -355.0
const MIN_WEIGHT := 0.72
const ROUTE_CELL_SIZE := 96.0
const ROUTE_NEARBY_RADIUS := 48.0
const ROUTE_START := "@start"
const ROUTE_GOAL := "@goal"
const TURN_ALIGNMENT := cos(deg_to_rad(28.0))
const CURB_ALIGNMENT := cos(deg_to_rad(5.0))

const ROAD_PROFILES := {
	"boulevard": Vector3(22.0, 5.0, 0.85),
	"avenue": Vector3(18.0, 4.5, 1.0),
	"diagonal": Vector3(18.0, 4.5, 0.85),
	"roundabout": Vector3(16.0, 3.5, 1.0),
	"parkway": Vector3(16.0, 4.0, 0.85),
	"old_street": Vector3(14.0, 3.5, 1.15),
	"alley": Vector3(7.6, 1.2, 0.72),
}
const CIVIC_ANGLES := [0.0, -55.0, -135.0, -180.0, -235.0, -280.0, -360.0]
const PARK_NODES := ["park_e", "park_n", "park_w", "park_s"]
const COAST_NODES := ["coast_n", "harbor_gate", "harbor_pier", "harbor_south", "ring_marina"]
const COAST_TANGENTS := [
	Vector2(0.0, 1.0), Vector2(-0.20, 0.98), Vector2(-0.65, 0.76), Vector2(-0.72, 0.69), Vector2(-0.86, 0.51),
]
const NODE_POSITIONS := {
	"ring_nw": Vector2(-440, -440), "ring_n_park": Vector2(-319, -440),
	"ring_n_w": Vector2(-60, -440), "ring_n_e": Vector2(60, -440),
	"ring_n_arts": Vector2(262, -440), "ring_ne": Vector2(425, -440),
	"transit_outer_w": Vector2(-440, VIADUCT_Z), "transit_park": Vector2(-319, VIADUCT_Z),
	"transit_w": Vector2(-60, VIADUCT_Z), "transit_e": Vector2(60, VIADUCT_Z),
	"transit_arts": Vector2(262, VIADUCT_Z), "transit_outer_e": Vector2(425, VIADUCT_Z),
	"ring_w_park": Vector2(-440, -235), "uptown_gate": Vector2(-116, -235),
	"fin_w_n": Vector2(-60, -235), "fin_e_n": Vector2(60, -235),
	"art_cross": Vector2(110, -235), "arts_museum": Vector2(262, -235),
	"ring_e_arts": Vector2(425, -235), "arts_hub": Vector2(166, -150),
	"ring_w_civic": Vector2(-440, -40), "west_civic": Vector2(-335, -40),
	"coast_n": Vector2(425, -82), "harbor_gate": Vector2(415, 35),
	"harbor_pier": Vector2(337, 215), "harbor_south": Vector2(235, 315),
	"core_w_n": Vector2(-60, -60), "alley_n": Vector2(0, -60),
	"core_e_n": Vector2(60, -60), "liberty_e": Vector2(195, -22),
	"civic_s": Vector2(-154, 60), "core_w_s": Vector2(-60, 60),
	"alley_s": Vector2(0, 60), "core_e_s": Vector2(60, 60), "mid_e": Vector2(224, 60),
	"harbor_inner": Vector2(245, 120),
	"ring_w_old": Vector2(-440, 155), "old_market": Vector2(-316, 155),
	"old_shortcut_n": Vector2(-240, 155), "old_north": Vector2(-138, 155),
	"market_lane_t": Vector2(-307, 230), "old_alley_w": Vector2(-240, 220),
	"old_alley_e": Vector2(-240, 258), "old_lane_t": Vector2(-132, 253),
	"south_w": Vector2(-60, 240), "south_mid": Vector2(60, 240), "south_e": Vector2(155, 240),
	"ring_w_s": Vector2(-440, 305), "old_offset_w": Vector2(-380, 296),
	"old_south_w": Vector2(-298, 305), "old_shortcut_s": Vector2(-240, 311.25),
	"old_offset_e": Vector2(-196, 316), "old_south_e": Vector2(-130, 296),
	"ring_sw": Vector2(-440, 430), "ring_market": Vector2(-246, 430),
	"ring_old_e": Vector2(-133, 430), "ring_s_w": Vector2(-60, 430),
	"ring_s_e": Vector2(60, 430), "ring_marina": Vector2(152, 404),
	"west_park_outer": Vector2(-870, -235), "west_park_inner": Vector2(-650, -235),
	"west_civic_outer": Vector2(-870, -40), "west_civic_inner": Vector2(-650, -40),
	"west_market_outer": Vector2(-870, 155), "west_market_inner": Vector2(-650, 155),
	"west_south_outer": Vector2(-870, 305), "west_south_inner": Vector2(-650, 305),
	"north_park_outer": Vector2(-319, -870), "north_park_inner": Vector2(-319, -650),
	"north_terminal_outer": Vector2(-60, -870), "north_terminal_inner": Vector2(-60, -650),
	"north_arts_outer": Vector2(262, -870), "north_arts_inner": Vector2(262, -650),
	"east_north_inner": Vector2(650, -650), "east_north_outer": Vector2(870, -650),
	"east_mid_inner": Vector2(650, -440), "east_mid_outer": Vector2(870, -440),
	"east_shore_inner": Vector2(650, -270), "east_shore_outer": Vector2(870, -270),
	"south_west_outer": Vector2(-440, 870), "south_west_inner": Vector2(-440, 650),
	"south_market_outer": Vector2(-246, 870), "south_market_inner": Vector2(-246, 650),
	"south_financial_outer": Vector2(-60, 870), "south_financial_inner": Vector2(-60, 650),
	"south_marina_outer": Vector2(60, 870), "south_marina_inner": Vector2(60, 650),
	"heights_west": Vector2(-319, SKYLINE_Z), "heights_east": Vector2(262, SKYLINE_Z),
	"foundry_north": Vector2(-1070, -235), "foundry_center": Vector2(-1070, -40),
	"foundry_south": Vector2(-1070, 305),
	"quay_north": Vector2(1070, -650), "quay_south": Vector2(1070, -270),
	"gardens_west": Vector2(-440, 1070), "gardens_east": Vector2(60, 1070),
}
const SIGNAL_GROUPS := {
	"core_w_n": 0, "fin_w_n": 1, "fin_e_n": 1, "arts_hub": 0, "mid_e": 1,
	"transit_park": 1, "transit_w": 0, "transit_e": 1, "transit_arts": 0, "south_w": 0,
	"west_civic_inner": 0, "west_market_inner": 1, "foundry_center": 1,
	"north_terminal_inner": 1, "north_arts_inner": 0, "north_arts_outer": 1,
	"east_mid_inner": 1, "east_north_outer": 0,
	"south_financial_inner": 1, "south_market_inner": 0, "south_marina_outer": 0,
}
const BUS_STOPS := [
	["midtown_plaza", "Midtown Plaza", "core_e_s", "core_e_n", 34.0],
	["financial_core", "Financial Core", "core_w_n", "alley_n", 30.0],
	["civic_circle", "Civic Circle", "west_civic", "circle_3", 65.0],
	["uptown_park", "Uptown Park", "park_n", "park_e", 63.0],
	["central_terminal", "Central Terminal", "transit_w", "transit_e", 80.0],
	["arts_museum", "Arts Museum", "arts_museum", "ring_e_arts", 49.0],
	["harbor_pier", "Harbor Pier", "harbor_pier", "harbor_gate", 40.0],
	["old_town_market", "Old Town Market", "old_market", "old_shortcut_n", 39.0],
]
const LANDMARK_ENTRANCES := [
	["midtown_plaza", "Midtown Plaza", "core_w_s", "alley_s", 36.0],
	["financial_core", "Financial Core", "core_w_n", "core_w_s", 35.5],
	["civic_circle", "Civic Circle", "circle_3", "circle_4", 20.0],
	["uptown_park", "Uptown Park", "park_e", "uptown_gate", 20.0],
	["central_terminal", "Central Terminal", "transit_w", "transit_e", 60.0],
	["arts_museum", "Arts Museum", "arts_museum", "ring_e_arts", 18.0],
	["harbor_pier", "Harbor Pier", "harbor_pier", "harbor_south", 13.0],
	["old_town_market", "Old Town Market", "old_market", "market_lane_t", 33.0],
]
const TAXI_POIS := [
	["metro_plaza", "Metro Plaza", "core_w_s", "alley_s", 36.0],
	["apex_lobby", "Apex Plaza", "core_e_n", "alley_n", 26.0],
	["midtown_cinema", "Midtown Cinema", "core_e_s", "mid_e", 54.0],
	["grand_hotel", "Grand Hotel", "south_mid", "south_e", 45.0],
	["civic_gallery", "Civic Gallery", "civic_s", "core_w_s", 41.0],
	["liberty_cafe", "Liberty Cafe", "circle_3", "west_civic", 65.0],
	["botanical_gate", "Botanical Gate", "park_e", "uptown_gate", 56.0],
	["pond_walk", "Pond Walk", "park_w", "park_s", 58.0],
	["market_hall", "Market Hall", "ring_w_old", "old_market", 55.0],
	["lantern_lane", "Lantern Lane", "old_south_w", "ring_market", 57.0],
	["terminal_west", "Terminal West", "transit_w", "transit_park", 48.0],
	["railway_hotel", "Railway Hotel", "transit_e", "transit_arts", 61.0],
	["sculpture_court", "Sculpture Court", "arts_hub", "arts_museum", 76.0],
	["arts_bookshop", "Arts Bookshop", "ring_e_arts", "coast_n", 68.0],
	["beacon_walk", "Beacon Walk", "harbor_pier", "harbor_south", 57.0],
	["harbor_cafe", "Harbor Cafe", "harbor_inner", "harbor_pier", 63.0],
]
const OUTER_TAXI_NAMES := {
	"west_end_taxi_a": "Cedar Square", "west_end_taxi_b": "Cedar Library",
	"east_shore_taxi_a": "Shore Market", "east_shore_taxi_b": "East Promenade",
	"northgate_taxi_a": "Northgate Mall", "northgate_taxi_b": "North Depot",
	"southbank_taxi_a": "Southbank Market", "southbank_taxi_b": "River Steps",
	"north_heights_taxi_a": "Summit Lodge", "north_heights_taxi_b": "Heights Lookout",
	"foundry_row_taxi_a": "Brickworks", "foundry_row_taxi_b": "Foundry Gate",
	"quayside_taxi_a": "Quay Wharf", "quayside_taxi_b": "Crane Yard",
	"south_gardens_taxi_a": "Garden Terrace", "south_gardens_taxi_b": "Rose Gate",
}

static var _nodes: Array[Dictionary] = []
static var _edges: Array[Dictionary] = []
static var _nodes_by_id: Dictionary[String, Dictionary] = {}
static var _edges_by_id: Dictionary[String, Dictionary] = {}
static var _incident: Dictionary[String, Array] = {}
static var _route_cells: Dictionary[Vector2i, Array] = {}
static var _max_half_width := 0.0
static var _max_walk_reach := 0.0
static var _signals: Array[Dictionary] = []
static var _bus_stops: Array[Dictionary] = []
static var _landmarks: Array[Dictionary] = []
static var _taxi_pois: Array[Dictionary] = []
static var _taxi_by_id: Dictionary[String, Dictionary] = {}
static var _coastline := PackedVector2Array()
static var _pavement: Dictionary[String, Array] = {}
static var _footprints: Array[Dictionary] = []
static var _land: Array[PackedVector2Array] = []
static var _delivery_pair_distances: Dictionary[String, float] = {}
static var _delivery_site_starts: Dictionary[StringName, Dictionary] = {}


static func nodes() -> Array[Dictionary]:
	_build_graph()
	return _nodes


static func edges() -> Array[Dictionary]:
	_build_graph()
	return _edges


static func node_by_id(id: String) -> Dictionary:
	_build_graph()
	return _nodes_by_id.get(id, {})


static func edge_by_id(id: String) -> Dictionary:
	_build_graph()
	return _edges_by_id.get(id, {})


static func edge_between(from_id: String, to_id: String) -> Dictionary:
	_build_graph()
	var key := from_id + "__" + to_id
	if _edges_by_id.has(key):
		return _edges_by_id[key]
	return _edges_by_id[to_id + "__" + from_id]


static func sample_edge(edge: Dictionary, dist_m: float) -> Dictionary:
	var points: PackedVector2Array = edge.points
	var distances: PackedFloat32Array = edge.distances
	var offset := clampf(dist_m, 0.0, edge.length)
	var index := clampi(distances.bsearch(offset), 1, points.size() - 1)
	var start := points[index - 1]
	var finish := points[index]
	var fraction := (offset - distances[index - 1]) / (distances[index] - distances[index - 1])
	var tangent := start.direction_to(finish)
	return {"pos": start.lerp(finish, fraction), "dir": tangent, "right": right_of(tangent)}


static func compute_route(from_pos: Vector2, to_pos: Vector2, bus_only := false) -> Dictionary:
	_build_graph()
	var start := _nearest_route_edge(from_pos, bus_only)
	var goal := _nearest_route_edge(to_pos, bus_only)
	var start_id: String = start.node_id if start.node_id != "" else ROUTE_START
	var goal_id: String = goal.node_id if goal.node_id != "" else ROUTE_GOAL
	var legs := _find_route(start, goal, start_id, goal_id, bus_only)
	return _route_from_legs(start, goal, start_id, goal_id, legs)


static func _route_from_legs(start: Dictionary, goal: Dictionary, start_id: String, goal_id: String, legs: Array[Dictionary]) -> Dictionary:
	var valid := start_id == goal_id or not legs.is_empty()
	var polyline := PackedVector2Array()
	var edge_ids: Array[String] = []
	var node_ids: Array[String] = []
	var roundabout_entries := PackedInt32Array()
	if valid:
		polyline.append(start.pos)
		if start_id != ROUTE_START:
			node_ids.append(start_id)
		var on_roundabout := false
		for leg in legs:
			if leg.to != ROUTE_GOAL:
				node_ids.append(leg.to)
			if leg.start_m == leg.end_m:
				continue
			var edge: Dictionary = leg.edge
			var roundabout: bool = edge.road_class == "roundabout"
			if roundabout and not on_roundabout and leg.start_m == 0.0:
				roundabout_entries.append(polyline.size() - 1)
			on_roundabout = roundabout
			edge_ids.append(edge.id)
			polyline.append_array(_intermediate_points(edge, leg.start_m, leg.end_m))
			var finish: Vector2 = goal.pos if leg.to == goal_id else _nodes_by_id[leg.to].pos
			if polyline[-1] != finish:
				polyline.append(finish)
	var route := {
		"valid": valid, "polyline": polyline, "edge_ids": edge_ids,
		"node_ids": node_ids, "roundabout_entries": roundabout_entries,
	}
	var maneuver := analyze_maneuver(route, start.pos, Vector2.ZERO)
	route["distance_m"] = maneuver.remaining_m
	route["next_turn"] = maneuver.next_turn
	route["turn_dist_m"] = maneuver.turn_dist_m
	return route


static func route_to_curb(point: Vector2, forward: Vector2, site: Dictionary, bus_only := false) -> Dictionary:
	var edge := edge_by_id(site.edge_id)
	if (bus_only and not edge.bus_allowed) or (edge.one_way and site.side < 0):
		return {}
	var start := _nearest_route_edge(point, bus_only)
	var heading: Vector2 = sample_edge(start.edge, start.dist_m).dir
	var lane := right_of(heading).dot(point - start.pos)
	var departure := signf(heading.dot(forward))
	var target := sample_edge(edge, site.dist_m)
	if start.edge.id == edge.id and absf(start.dist_m - site.dist_m) < 0.001:
		start.dist_m = site.dist_m
		start.pos = target.pos
	if forward.is_zero_approx() and absf(lane) > 0.001:
		departure = signf(lane)
	if start.edge.one_way:
		departure = 1.0
	var goal := {"edge": edge, "pos": target.pos, "dist_m": site.dist_m}
	var legs := _find_route(start, goal, ROUTE_START, ROUTE_GOAL, bus_only, departure, site.side, true)
	if legs.is_empty():
		return {}
	return _route_from_legs(start, goal, ROUTE_START, ROUTE_GOAL, legs)


static func _in_departure_lane(edge: Dictionary, offset: float) -> bool:
	return absf(offset) < edge.width * 0.5 and (edge.one_way or offset > 0.0)


static func delivery_start(from_pos: Vector3, departure: Vector3) -> Dictionary:
	var point := Vector2(from_pos.x, from_pos.z)
	var heading := Vector2(departure.x, departure.z).normalized()
	if not BOUNDS.has_point(point) or heading.is_zero_approx():
		return {}
	_build_graph()
	var road := _nearest_route_edge(point, true)
	var driveway := PackedVector2Array()
	if point.distance_to(road.pos) >= road.edge.width * 0.5:
		for repair in Facilities.sites():
			if repair.kind != "repair":
				continue
			var local: Vector3 = repair.pose.inverse() * from_pos
			if not repair.bay.merge(repair.apron).has_point(Vector2(local.x, local.z)):
				continue
			driveway.append(point)
			driveway.append(repair.entrance)
			point = repair.pos
			heading = repair.dir
			road = _nearest_route_edge(point, true)
			break
		if driveway.is_empty():
			return {}
	var tangent: Vector2 = sample_edge(road.edge, road.dist_m).dir
	var lane := right_of(tangent).dot(point - road.pos)
	if lane < 0.0 and not road.edge.one_way:
		tangent = -tangent
	var alignment := heading.dot(tangent)
	if alignment < TURN_ALIGNMENT and not is_equal_approx(alignment, TURN_ALIGNMENT):
		return {}
	if not _in_departure_lane(road.edge, right_of(tangent).dot(point - road.pos)):
		return {}
	return {"road": road, "point": point, "heading": heading, "driveway": driveway}


static func delivery_route(from_pos: Vector3, site: Dictionary, departure: Vector3, delivery_leg := false) -> Dictionary:
	var start := delivery_start(from_pos, departure)
	if start.is_empty():
		return {}
	return delivery_route_from(start, site, delivery_leg)


static func _delivery_site_valid(site: Dictionary) -> Dictionary:
	var edge := edge_by_id(site.edge_id)
	if edge.is_empty() or not edge.bus_allowed or edge.one_way or edge.width < 14.0:
		return {}
	var bay := Vector2(site.bay.x, site.bay.z)
	var target := sample_edge(edge, site.dist_m)
	var arrival := Vector2(site.forward.x, site.forward.z).normalized()
	var offset: Vector2 = bay - target.pos
	if offset.length() >= edge.width * 0.5 or offset.normalized().dot(right_of(arrival)) < CURB_ALIGNMENT:
		return {}
	return {"edge": edge, "pos": target.pos, "dist_m": site.dist_m, "bay": bay, "arrival": arrival, "dir": target.dir}


static func delivery_reachable_from(start: Dictionary, site: Dictionary) -> bool:
	var goal := _delivery_site_valid(site)
	if goal.is_empty():
		return false
	var start_tangent: Vector2 = sample_edge(start.edge, start.dist_m).dir if start.has("edge") else sample_edge(start.road.edge, start.road.dist_m).dir
	var road: Dictionary = start.road
	var departure := 1.0 if road.edge.one_way or start.heading.dot(start_tangent) >= 0.0 else -1.0
	var arrival := 1.0 if site.dir.dot(goal.dir) > 0.0 else -1.0
	var legs := _find_route(road, goal, ROUTE_START, ROUTE_GOAL, true, departure, arrival)
	if legs.is_empty():
		return false
	var total := 0.0
	for leg in legs:
		total += absf(leg.end_m - leg.start_m)
	if total < 20.0:
		return not delivery_route_from(start, site, false).is_empty()
	return _leg_direction(legs[-1], legs[-1].end_m).dot(goal.arrival) >= CURB_ALIGNMENT


static func delivery_pair_distance(shop: Dictionary, customer: Dictionary, need_exact := false) -> float:
	var key := String(shop.id) + ">" + String(customer.id)
	if _delivery_pair_distances.has(key):
		var cached: float = _delivery_pair_distances[key]
		if not need_exact or cached <= 0.0 or cached != INF:
			return cached
	var shop_id: StringName = shop.id
	var start: Dictionary
	if _delivery_site_starts.has(shop_id):
		start = _delivery_site_starts[shop_id]
	else:
		start = delivery_start(shop.bay, shop.forward)
		_delivery_site_starts[shop_id] = start
	if start.is_empty():
		_delivery_pair_distances[key] = -1.0
		return -1.0
	var goal := _delivery_site_valid(customer)
	if goal.is_empty() or start.point.distance_to(goal.bay) < 60.0:
		_delivery_pair_distances[key] = -1.0
		return -1.0
	if not need_exact:
		var road: Dictionary = start.road
		var start_tangent: Vector2 = sample_edge(road.edge, road.dist_m).dir
		var departure := 1.0 if road.edge.one_way or start.heading.dot(start_tangent) >= 0.0 else -1.0
		var arrival := 1.0 if customer.dir.dot(goal.dir) > 0.0 else -1.0
		var legs := _find_route(road, goal, ROUTE_START, ROUTE_GOAL, true, departure, arrival)
		if legs.is_empty():
			_delivery_pair_distances[key] = -1.0
			return -1.0
		var raw_len := 0.0
		for leg in legs:
			raw_len += absf(leg.end_m - leg.start_m)
		if raw_len < 100.0:
			_delivery_pair_distances[key] = -1.0
			return -1.0
		if raw_len >= 150.0 and _leg_direction(legs[0], legs[0].start_m).dot(start.heading) >= CURB_ALIGNMENT and _leg_direction(legs[-1], legs[-1].end_m).dot(goal.arrival) >= CURB_ALIGNMENT:
			_delivery_pair_distances[key] = INF
			return INF
	var route := delivery_route_from(start, customer, true)
	var distance := -1.0 if route.is_empty() else float(route.distance_m)
	_delivery_pair_distances[key] = distance
	return distance


static func delivery_route_from(start: Dictionary, site: Dictionary, delivery_leg := false) -> Dictionary:
	var bay := Vector2(site.bay.x, site.bay.z)
	if delivery_leg and start.point.distance_to(bay) < 60.0:
		return {}
	var edge := edge_by_id(site.edge_id)
	if edge.is_empty() or not edge.bus_allowed or edge.one_way or edge.width < 14.0:
		return {}
	var target := sample_edge(edge, site.dist_m)
	var arrival := Vector2(site.forward.x, site.forward.z).normalized()
	var offset: Vector2 = bay - target.pos
	if offset.length() >= edge.width * 0.5 or offset.normalized().dot(right_of(arrival)) < CURB_ALIGNMENT:
		return {}
	var route := _bus_route_from(start.road, start.point, start.heading, site, start.driveway)
	var path: PackedVector2Array = route.polyline
	var origin: int = start.driveway.size()
	if not route.valid or path.size() < origin + 2 or not path[-1].is_equal_approx(bay):
		return {}
	if not path[origin].is_equal_approx(start.point) or path[-2].direction_to(path[-1]).dot(arrival) < CURB_ALIGNMENT:
		return {}
	if delivery_leg and (route.distance_m < 120.0 or path[origin].direction_to(path[origin + 1]).dot(start.heading) < CURB_ALIGNMENT):
		return {}
	return route


static func compute_bus_route(from_pos: Vector2, from_forward: Vector2, stop: Dictionary) -> Dictionary:
	_build_graph()
	return _bus_route_from(_nearest_route_edge(from_pos, true), from_pos, from_forward, stop)


static func _bus_route_from(start: Dictionary, from_pos: Vector2, from_forward: Vector2, stop: Dictionary, driveway := PackedVector2Array()) -> Dictionary:
	var goal_edge := edge_by_id(stop.edge_id)
	var goal_sample := sample_edge(goal_edge, stop.dist_m)
	var goal := {"edge": goal_edge, "pos": goal_sample.pos, "dist_m": stop.dist_m}
	var start_tangent: Vector2 = sample_edge(start.edge, start.dist_m).dir
	var departure := 1.0 if start.edge.one_way or from_forward.dot(start_tangent) >= 0.0 else -1.0
	var arrival := 1.0 if stop.dir.dot(goal_sample.dir) > 0.0 else -1.0
	var legs := _find_route(start, goal, ROUTE_START, ROUTE_GOAL, true, departure, arrival)
	var polyline := driveway.duplicate()
	var edge_ids: Array[String] = []
	var node_ids: Array[String] = []
	var turns: Dictionary[int, String] = {}
	var trims := PackedFloat32Array()
	trims.resize(legs.size() + 1)
	for i in range(1, legs.size()):
		var previous: Dictionary = legs[i - 1]
		var next: Dictionary = legs[i]
		var angle := _leg_direction(previous, previous.end_m).angle_to(_leg_direction(next, next.start_m))
		if absf(angle) >= 0.001 or _bus_lane_offset(previous.edge) != _bus_lane_offset(next.edge):
			trims[i] = lerpf(4.0, 11.0 if angle > 0.0 else 15.0, minf(absf(angle) / (PI * 0.5), 1.0))
	for i in legs.size():
		var leg: Dictionary = legs[i]
		var edge: Dictionary = leg.edge
		var length := absf(leg.end_m - leg.start_m)
		var dir_sign := -1.0 if leg.reverse else 1.0
		var start_dir := _leg_direction(leg, leg.start_m)
		var end_dir := _leg_direction(leg, leg.end_m)
		var first := i == 0
		var last := i == legs.size() - 1
		if not last:
			node_ids.append(leg.to)
		if length < 0.001:
			continue
		var start_side := right_of(start_dir).dot(from_pos - start.pos)
		var from_lane := first and _in_departure_lane(edge, start_side)
		var offset := _bus_lane_offset(edge)
		var start_blend := minf(18.0, length * 0.42) if from_lane and absf(start_side - offset) > 0.05 else 0.0
		var end_blend := minf(22.0, length * 0.45) if last else 0.0
		var begin_m: float = leg.start_m + dir_sign * maxf(start_blend, minf(trims[i], length * 0.28))
		var end_m: float = leg.end_m - dir_sign * maxf(end_blend, minf(trims[i + 1], length * 0.28))
		var centerline := PackedVector2Array([sample_edge(edge, begin_m).pos])
		centerline.append_array(_intermediate_points(edge, begin_m, end_m))
		centerline.append(sample_edge(edge, end_m).pos)
		var lane := offset_points(centerline, offset)
		if from_lane:
			polyline.append(from_pos)
			if start_blend > 0.0:
				polyline.append(from_pos + start_dir * minf(2.0, start_blend * 0.15))
			_join_bus_lane(polyline, lane[0], start_dir, lane[0].direction_to(lane[1]))
		elif polyline.size() >= 2:
			var incoming := polyline[-2].direction_to(polyline[-1])
			var outgoing := lane[0].direction_to(lane[1])
			var angle := incoming.angle_to(outgoing)
			if edge.road_class == "roundabout" and legs[i - 1].edge.road_class != "roundabout":
				turns[polyline.size() - 1] = "roundabout"
			elif incoming.dot(outgoing) <= TURN_ALIGNMENT:
				turns[polyline.size() - 1] = "left" if angle < 0.0 else "right"
			_join_bus_lane(polyline, lane[0], incoming, outgoing)
		else:
			polyline.append(lane[0])
		polyline.append_array(lane.slice(1))
		edge_ids.append(edge.id)
		if last:
			var approach: Vector2 = stop.pos - end_dir * minf(5.5, length * 0.15)
			_join_bus_lane(polyline, approach, lane[-2].direction_to(lane[-1]), end_dir)
			polyline.append(stop.pos)
	if polyline.is_empty() and not legs.is_empty():
		polyline.append(stop.pos)
	var route := {
		"valid": not legs.is_empty(), "polyline": polyline, "edge_ids": edge_ids,
		"node_ids": node_ids, "turns": turns,
	}
	var maneuver := analyze_maneuver(route, from_pos if driveway.is_empty() else driveway[0], from_forward)
	route["distance_m"] = maneuver.remaining_m
	route["next_turn"] = maneuver.next_turn
	route["turn_dist_m"] = maneuver.turn_dist_m
	return route


static func _intermediate_points(edge: Dictionary, start_m: float, end_m: float) -> PackedVector2Array:
	var distances: PackedFloat32Array = edge.distances
	var points: PackedVector2Array = edge.points
	var first := distances.bsearch(minf(start_m, end_m) + 0.001)
	var end := distances.bsearch(maxf(start_m, end_m) - 0.001)
	var middle := points.slice(first, maxi(first, end))
	if start_m > end_m:
		middle.reverse()
	return middle


static func _leg_direction(leg: Dictionary, distance: float) -> Vector2:
	var direction: Vector2 = sample_edge(leg.edge, distance).dir
	return -direction if leg.reverse else direction


static func _bus_lane_offset(edge: Dictionary) -> float:
	if edge.one_way:
		return 2.15
	if edge.width >= 18.0 and not INNER_BOUNDS.encloses(edge.bounds):
		return float(edge.width) * 0.14
	return float(edge.width) * (0.22 if edge.road_class == "old_street" else 0.25)


static func _join_bus_lane(path: PackedVector2Array, to: Vector2, incoming: Vector2, outgoing: Vector2) -> void:
	var from := path[-1]
	var span := from.distance_to(to)
	if span < 0.02:
		return
	var handle := span * 0.36
	var steps := maxi(2, ceili(span / 2.5))
	for i in range(1, steps + 1):
		path.append(from.bezier_interpolate(from + incoming * handle, to - outgoing * handle, to, float(i) / steps))


static func analyze_maneuver(route: Dictionary, player_pos: Vector2, player_forward: Vector2) -> Dictionary:
	var points: PackedVector2Array = route.polyline
	var remaining := 0.0
	var off_route := INF
	var turn_distance := 0.0
	var next_turn := "straight"
	var path_heading := Vector2.ZERO
	var trimmed := PackedVector2Array()
	if points.size() == 1:
		off_route = player_pos.distance_to(points[0])
		trimmed = points
	elif points.size() > 1:
		var projection := _project_on_polyline(points, player_pos, player_forward)
		var previous: Vector2 = projection.pos
		var first: int = projection.end_index
		path_heading = points[first - 1].direction_to(points[first])
		var entries: PackedInt32Array = route.get("roundabout_entries", PackedInt32Array())
		var turns: Dictionary = route.get("turns", {})
		off_route = sqrt(projection.distance_squared)
		trimmed.append(previous)
		if previous == points[first - 1]:
			next_turn = "roundabout" if entries.has(first - 1) else turns.get(first - 1, "straight")
		for i in range(first, points.size()):
			var point := points[i]
			if point != previous:
				remaining += previous.distance_to(point)
				trimmed.append(point)
				previous = point
			if next_turn != "straight" or i == points.size() - 1:
				continue
			var incoming := points[i - 1].direction_to(point)
			var outgoing := point.direction_to(points[i + 1])
			if entries.has(i):
				next_turn = "roundabout"
			elif turns.has(i):
				next_turn = turns[i]
			elif incoming.dot(outgoing) <= TURN_ALIGNMENT:
				next_turn = "left" if incoming.cross(outgoing) < 0.0 else "right"
			if next_turn != "straight":
				turn_distance = remaining
	if not points.is_empty() and remaining <= 35.0:
		next_turn = "arrive"
	if next_turn in ["straight", "arrive"]:
		turn_distance = remaining
	return {
		"next_turn": next_turn, "turn_dist_m": turn_distance,
		"remaining_m": remaining, "off_route_m": off_route, "trimmed_polyline": trimmed,
		"path_heading": path_heading,
	}


static func _nearest_route_edge(point: Vector2, bus_only: bool) -> Dictionary:
	var near := _project_to_edges(point, bus_only, _nearby_edges(point), ROUTE_NEARBY_RADIUS * ROUTE_NEARBY_RADIUS)
	return _project_to_edges(point, bus_only, _edges, INF) if near.is_empty() else near


static func _nearby_edges(point: Vector2) -> Array:
	var cell := Vector2i((point / ROUTE_CELL_SIZE).floor())
	return _route_cells.get(cell, [])


static func _project_to_edges(point: Vector2, bus_only: bool, candidates: Array, best: float) -> Dictionary:
	var nearest: Dictionary
	for edge: Dictionary in candidates:
		if bus_only and not edge.bus_allowed:
			continue
		var bounds: Rect2 = edge.bounds
		if point.distance_squared_to(point.clamp(bounds.position, bounds.end)) >= best:
			continue
		var points: PackedVector2Array = edge.points
		var projection := _project_on_polyline(points, point, Vector2.ZERO)
		if projection.distance_squared >= best:
			continue
		best = projection.distance_squared
		var pos: Vector2 = projection.pos
		var index: int = projection.end_index
		var offset: float = edge.distances[index - 1] + points[index - 1].distance_to(pos)
		var node_id := ""
		if pos == points[0]:
			node_id = edge.from_id
		elif pos == points[-1]:
			node_id = edge.to_id
			offset = edge.length
		nearest = {"edge": edge, "pos": pos, "dist_m": offset, "node_id": node_id}
	return nearest


static func _project_on_polyline(points: PackedVector2Array, point: Vector2, forward: Vector2) -> Dictionary:
	var best := INF
	var best_alignment := -INF
	var pos := Vector2.ZERO
	var end_index := 1
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var projection := Geometry2D.get_closest_point_to_segment(point, a, b)
		var distance := point.distance_squared_to(projection)
		if distance > best:
			continue
		var alignment := forward.dot(a.direction_to(b))
		if distance == best and alignment <= best_alignment:
			continue
		best = distance
		best_alignment = alignment
		pos = projection
		end_index = i
	return {"pos": pos, "end_index": end_index, "distance_squared": best}


static func _find_route(start: Dictionary, goal: Dictionary, start_id: String, goal_id: String, bus_only: bool, departure := 0.0, arrival := 0.0, shortest := false) -> Array[Dictionary]:
	var start_edge: Dictionary = start.edge
	var goal_edge: Dictionary = goal.edge
	var connectors: Dictionary[String, Array] = {}
	if start_id == ROUTE_START:
		var exits: Array[Dictionary] = []
		if departure >= 0.0:
			exits.append(_route_leg(start_edge, start_edge.to_id, start.dist_m, start_edge.length))
		if departure <= 0.0 and not start_edge.one_way:
			exits.append(_route_leg(start_edge, start_edge.from_id, start.dist_m, 0.0))
		if goal_id == ROUTE_GOAL and start_edge.id == goal_edge.id and (not start_edge.one_way or start.dist_m <= goal.dist_m):
			if (departure == 0.0 or departure == arrival) and (goal.dist_m - start.dist_m) * arrival >= 0.0:
				exits.append(_route_leg(start_edge, goal_id, start.dist_m, goal.dist_m))
		connectors[start_id] = exits
	if goal_id == ROUTE_GOAL:
		if arrival >= 0.0:
			connectors[goal_edge.from_id] = [_route_leg(goal_edge, goal_id, 0.0, goal.dist_m)]
		if arrival <= 0.0 and not goal_edge.one_way:
			connectors[goal_edge.to_id] = [_route_leg(goal_edge, goal_id, goal_edge.length, goal.dist_m)]
	var destination: Vector2 = goal.pos
	var origin: Vector2 = start.pos
	var start_f := origin.distance_to(destination) * MIN_WEIGHT
	var heap_f := PackedFloat64Array([start_f])
	var heap_seq := PackedInt32Array([0])
	var heap_s: Array[String] = [start_id]
	var next_seq := 1
	var seq_of: Dictionary[String, int] = {start_id: 0}
	var best_f: Dictionary[String, float] = {start_id: start_f}
	var costs: Dictionary[String, float] = {start_id: 0.0}
	var previous: Dictionary[String, Dictionary] = {}
	var locations: Dictionary[String, String] = {start_id: start_id}
	var directional := departure != 0.0 or arrival != 0.0
	var goal_edge_id: String = goal_edge.id
	while not heap_s.is_empty():
		var pop_f := heap_f[0]
		var current: String = heap_s[0]
		var last_idx := heap_s.size() - 1
		if last_idx > 0:
			var top_f := heap_f[last_idx]
			var top_seq := heap_seq[last_idx]
			var top_s := heap_s[last_idx]
			heap_f.resize(last_idx)
			heap_seq.resize(last_idx)
			heap_s.resize(last_idx)
			var idx := 0
			while true:
				var left := idx * 2 + 1
				if left >= last_idx:
					break
				var smallest := left
				var right := left + 1
				if right < last_idx and (heap_f[right] < heap_f[left] or (heap_f[right] == heap_f[left] and heap_seq[right] < heap_seq[left])):
					smallest = right
				if top_f < heap_f[smallest] or (top_f == heap_f[smallest] and top_seq <= heap_seq[smallest]):
					break
				heap_f[idx] = heap_f[smallest]
				heap_seq[idx] = heap_seq[smallest]
				heap_s[idx] = heap_s[smallest]
				idx = smallest
			heap_f[idx] = top_f
			heap_seq[idx] = top_seq
			heap_s[idx] = top_s
		else:
			heap_f.clear()
			heap_seq.clear()
			heap_s.clear()
		if pop_f > best_f.get(current, -INF):
			continue
		if current == goal_id:
			break
		best_f.erase(current)
		seq_of.erase(current)
		var cur_cost := costs[current]
		var location := locations[current]
		var prev_edge_id: String = previous[current].leg.edge.id if directional and current != start_id else ""
		var has_conn := connectors.has(location)
		var base_legs: Array = _incident.get(location, [])
		var conn_legs: Array = connectors[location] if has_conn else []
		var total_legs := base_legs.size() + conn_legs.size()
		for leg_i in total_legs:
			var leg: Dictionary = base_legs[leg_i] if leg_i < base_legs.size() else conn_legs[leg_i - base_legs.size()]
			var edge: Dictionary = leg.edge
			if (leg.reverse and edge.one_way) or (bus_only and not edge.bus_allowed):
				continue
			var next_location: String = leg.to
			var next := next_location
			if directional:
				if current != start_id:
					if edge.id == prev_edge_id or (not shortest and edge.id == goal_edge_id and next_location != goal_id):
						continue
				if next_location != goal_id:
					next = leg.dir_key
			var cost := cur_cost + (absf(leg.end_m - leg.start_m) if shortest else float(leg.cost))
			if cost >= costs.get(next, INF):
				continue
			costs[next] = cost
			locations[next] = next_location
			previous[next] = {"from": current, "leg": leg}
			var next_pos: Vector2 = destination if next == goal_id else _nodes_by_id[next_location].pos
			var f := cost + next_pos.distance_to(destination) * MIN_WEIGHT
			var seq: int = seq_of.get(next, -1)
			if seq < 0:
				seq = next_seq
				next_seq += 1
				seq_of[next] = seq
			best_f[next] = f
			var pos := heap_s.size()
			heap_f.append(f)
			heap_seq.append(seq)
			heap_s.append(next)
			while pos > 0:
				var parent := (pos - 1) >> 1
				if f > heap_f[parent] or (f == heap_f[parent] and seq >= heap_seq[parent]):
					break
				heap_f[pos] = heap_f[parent]
				heap_seq[pos] = heap_seq[parent]
				heap_s[pos] = heap_s[parent]
				pos = parent
			heap_f[pos] = f
			heap_seq[pos] = seq
			heap_s[pos] = next
	var path: Array[Dictionary] = []
	var current := goal_id
	while previous.has(current):
		var step := previous[current]
		path.append(step.leg)
		current = step.from
	path.reverse()
	return path


static func _route_leg(edge: Dictionary, to_id: String, start_m: float, end_m: float) -> Dictionary:
	return {
		"edge": edge, "to": to_id, "start_m": start_m, "end_m": end_m,
		"reverse": start_m > end_m, "cost": absf(end_m - start_m) * float(edge.speed_weight),
		"dir_key": edge.id + ":" + to_id,
	}


static func right_of(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)


static func distance_to_roads(point: Vector2) -> Dictionary:
	_build_graph()
	var nearby_limit := ROUTE_NEARBY_RADIUS - _max_half_width - 0.001
	var nearby := _distance_to_road_edges(point, _nearby_edges(point), nearby_limit)
	return _distance_to_road_edges(point, _edges, INF) if nearby.is_empty() else nearby


static func _distance_to_road_edges(point: Vector2, candidates: Array, dist_asphalt: float) -> Dictionary:
	var nearest: Dictionary
	var dist_center := INF
	var dist_m := 0.0
	var closest := Vector2.ZERO
	var tangent := Vector2.ZERO
	for edge: Dictionary in candidates:
		var half: float = edge.width * 0.5
		var reach := dist_asphalt + half
		if reach <= 0.0:
			continue
		var bounds: Rect2 = edge.bounds
		if is_finite(reach) and not bounds.grow(reach + 0.001).has_point(point):
			continue
		var points: PackedVector2Array = edge.points
		for i in range(1, points.size()):
			var projection := Geometry2D.get_closest_point_to_segment(point, points[i - 1], points[i])
			var distance := point.distance_to(projection)
			var asphalt := distance - half
			if asphalt < dist_asphalt:
				dist_asphalt = asphalt
				dist_center = distance
				nearest = edge
				closest = projection
				tangent = points[i - 1].direction_to(points[i])
				dist_m = edge.distances[i - 1] + points[i - 1].distance_to(projection)
	if nearest.is_empty():
		return {}
	return {
		"edge": nearest, "dist_center": dist_center, "dist_asphalt": dist_asphalt, "dist_m": dist_m,
		"dist_walk": dist_asphalt - float(nearest.walk_width), "closest_point": closest, "tangent": tangent,
	}


static func footprint_clear_of_roads(center: Vector2, half_size: Vector2, yaw: float, margin := 1.0) -> bool:
	_build_graph()
	var local_box := Rect2(-half_size, half_size * 2.0)
	var corners := PackedVector2Array([
		-half_size, Vector2(half_size.x, -half_size.y), half_size, Vector2(-half_size.x, half_size.y),
	])
	var radius := half_size.length()
	var reaches_index_edge := radius + _max_walk_reach + margin >= ROUTE_NEARBY_RADIUS - 0.001
	var candidates: Array = _edges if reaches_index_edge else _nearby_edges(center)
	for edge: Dictionary in candidates:
		var clearance: float = edge.width * 0.5 + edge.walk_width + margin
		var bounds: Rect2 = edge.bounds
		if not bounds.grow(radius + clearance).has_point(center):
			continue
		var points: PackedVector2Array = edge.points
		for i in range(1, points.size()):
			var a := (points[i - 1] - center).rotated(yaw)
			var b := (points[i] - center).rotated(yaw)
			if not Rect2(a.min(b), (b - a).abs()).grow(clearance).intersects(local_box):
				continue
			if local_box.has_point(a) or local_box.has_point(b):
				return false
			for side in range(4):
				var pair := Geometry2D.get_closest_points_between_segments(a, b, corners[side], corners[(side + 1) % 4])
				if pair[0].distance_squared_to(pair[1]) < clearance * clearance:
					return false
	return true


static func ground_height(point: Vector2) -> float:
	if not SKYLINE_DECK.has_point(point):
		return 0.0
	for i in range(1, SKYLINE_PROFILE.size()):
		var b: Vector2 = SKYLINE_PROFILE[i]
		if point.x <= b.x:
			var a: Vector2 = SKYLINE_PROFILE[i - 1]
			return maxf(0.0, remap(point.x, a.x, b.x, a.y, b.y))
	return 0.0


static func road_pose(sample: Vector2, direction: Vector2, half_wheelbase: float) -> Transform3D:
	var axle := direction * half_wheelbase
	var front := ground_height(sample + axle)
	var rear := ground_height(sample - axle)
	var forward := Vector3(axle.x * 2.0, front - rear, axle.y * 2.0)
	return Transform3D(Basis.looking_at(forward), Vector3(sample.x, (front + rear) * 0.5, sample.y))


static func below_skyline(position: Vector3) -> bool:
	return position.y + 0.1 < ground_height(Vector2(position.x, position.z))


static func district_at(point: Vector2) -> String:
	if point.y < -970.0:
		return "North Heights"
	if point.x < -970.0:
		return "Foundry Row"
	if point.x > 970.0:
		return "Quayside"
	if point.y > 970.0:
		return "South Gardens"
	if point.x < -INNER_CITY_HALF_EXTENT:
		return "West End"
	if point.x > INNER_CITY_HALF_EXTENT:
		return "East Shore"
	if point.y < -INNER_CITY_HALF_EXTENT:
		return "Northgate"
	if point.y > INNER_CITY_HALF_EXTENT:
		return "Southbank"
	if point.y < -315.0:
		return "Transit Quarter"
	if point.x > 96.0 and point.y < -87.0:
		return "Arts District"
	if point.x < -96.0 and point.y < -128.0:
		return "Uptown Park"
	if point.x < -90.0 and point.y < 105.0:
		return "Civic Circle"
	if point.x < -82.0 and point.y >= 105.0:
		return "Old Town Alleys"
	if (point.x > 178.0 and point.y > 32.0) or (point.x > 290.0 and point.y >= -87.0) or (point.x > 124.0 and point.y > 280.0):
		return "Harborfront"
	if point.x >= -90.0 and point.x <= 92.0 and point.y <= 82.0 and (point.y <= 0.0 or point.x < 65.0):
		return "Financial Core"
	return "Midtown Strip"


static func signal_intersections() -> Array[Dictionary]:
	_build_graph()
	if not _signals.is_empty():
		return _signals
	for id: String in SIGNAL_GROUPS:
		var node := _nodes_by_id[id]
		var axes: Array[Vector2] = node.signal_axes
		var approaches: Array[Dictionary] = []
		for leg: Dictionary in _incident[id]:
			var edge: Dictionary = leg.edge
			var outward: Vector2 = leg.dir
			var half: float = edge.width * 0.5
			var cross_distance := _junction_reach(id, leg) + 2.4
			var cross := (node.pos as Vector2) + outward * cross_distance
			var axis := 0 if absf(outward.dot(axes[0])) >= absf(outward.dot(axes[1])) else 1
			var post := cross - right_of(outward) * (half + 1.45)
			approaches.append({
				"edge_id": edge.id, "dir": outward, "axis": axis, "half_width": half, "walk_width": edge.walk_width,
				"cross_pos": cross, "stop_pos": cross + outward * 2.6, "post_pos": post,
			})
		approaches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.axis) < int(b.axis))
		for approach in approaches:
			approach.make_read_only()
		approaches.make_read_only()
		var intersection := {"id": id, "pos": node.pos, "signal_group": node.signal_group, "signal_axes": axes, "approaches": approaches}
		intersection.make_read_only()
		_signals.append(intersection)
	_signals.make_read_only()
	return _signals


static func stop_line_distance(approach: Dictionary, point: Vector2, heading: Vector2) -> float:
	var outward: Vector2 = approach.dir
	if heading.dot(-outward) < 0.88:
		return INF
	var relative: Vector2 = point - approach.stop_pos
	var lateral := relative.dot(-right_of(outward))
	if lateral < -0.8 or lateral > float(approach.half_width) + 0.8:
		return INF
	return relative.dot(outward)


static func junction_clearance(edge: Dictionary, from_start: bool, outer_signals := true) -> float:
	var id: String = edge.from_id if from_start else edge.to_id
	var legs: Array = _incident[id]
	if legs.size() == 2 and (legs[0].dir as Vector2).dot(legs[1].dir) < -0.92:
		return 0.0
	for leg: Dictionary in legs:
		if leg.edge.id == edge.id:
			var signaled := SIGNAL_GROUPS.has(id) and (outer_signals or INNER_BOUNDS.has_point(_nodes_by_id[id].pos))
			var trim := _junction_reach(id, leg) + (5.6 if signaled else 1.4)
			return minf(trim, float(edge.length) * 0.49)
	return 0.0


static func minimap_lines() -> Array:
	var lines: Array = []
	for edge in edges():
		lines.append(Array(edge.points))
	return lines


static func shore_outline() -> Array:
	var outline: Array = [Vector2(-HALF_EXTENT, -HALF_EXTENT), Vector2(HALF_EXTENT, -HALF_EXTENT)]
	outline.append_array(Array(coastline()))
	outline.append(Vector2(-HALF_EXTENT, HALF_EXTENT))
	return outline


static func coastline() -> PackedVector2Array:
	if not _coastline.is_empty():
		return _coastline
	_build_graph()
	var centerline := PackedVector2Array()
	for i in range(COAST_NODES.size() - 1):
		var edge := edge_between(COAST_NODES[i], COAST_NODES[i + 1])
		var points: PackedVector2Array = edge.points
		centerline.append_array(points.slice(0 if i == 0 else 1))
	_coastline = PackedVector2Array([
		Vector2(HALF_EXTENT, -170), Vector2(865, -188), Vector2(690, -168), Vector2(INNER_CITY_HALF_EXTENT, -112),
	])
	_coastline.append_array(offset_points(centerline, -25.0))
	_coastline.append_array(PackedVector2Array([
		Vector2(146, 472), Vector2(132, INNER_CITY_HALF_EXTENT), Vector2(122, 660), Vector2(105, 820),
		Vector2(95, HALF_EXTENT),
	]))
	return _coastline


static func offset_points(points: PackedVector2Array, offset: float) -> PackedVector2Array:
	var shifted := PackedVector2Array()
	var start_normal := right_of(points[0].direction_to(points[1]))
	shifted.append(points[0] + start_normal * offset)
	for i in range(1, points.size() - 1):
		var before := right_of(points[i - 1].direction_to(points[i]))
		var after := right_of(points[i].direction_to(points[i + 1]))
		var normal := (before + after).normalized()
		shifted.append(points[i] + normal * (offset / maxf(0.5, normal.dot(after))))
	var end_normal := right_of(points[-2].direction_to(points[-1]))
	shifted.append(points[-1] + end_normal * offset)
	return shifted


static func bus_stop_anchors() -> Array[Dictionary]:
	if _bus_stops.is_empty():
		_bus_stops = _build_anchors(BUS_STOPS, "bus")
	return _bus_stops


static func landmarks() -> Array[Dictionary]:
	if _landmarks.is_empty():
		for row: Array in LANDMARK_ENTRANCES:
			var edge := edge_between(row[2], row[3])
			var distance: float = row[4] if edge.from_id == row[2] else edge.length - row[4]
			var point: Vector2 = sample_edge(edge, distance).pos
			var entrance := {"id": row[0], "name": row[1], "pos": point, "district": district_at(point)}
			entrance.make_read_only()
			_landmarks.append(entrance)
		_landmarks.make_read_only()
	return _landmarks


static func taxi_poi_anchors() -> Array[Dictionary]:
	if _taxi_pois.is_empty():
		_taxi_pois = _build_anchors(TAXI_POIS, "taxi")
		for poi in _taxi_pois:
			_taxi_by_id[poi.id] = poi
	return _taxi_pois


static func taxi_poi_by_id(id: String) -> Dictionary:
	taxi_poi_anchors()
	return _taxi_by_id.get(id, {})


static func pavement_polygons() -> Dictionary[String, Array]:
	_build_pavement()
	return _pavement


static func land_polygons() -> Array[PackedVector2Array]:
	if not _land.is_empty():
		return _land
	_build_pavement()
	var visited := {}
	var outer := PackedVector2Array()
	for id: String in _incident:
		for leg: Dictionary in _incident[id]:
			if visited.has(leg.key):
				continue
			var face := _trace_face(id, leg, visited)
			if _signed_area(face) > 0.0:
				_land.append_array(_outside_footprints(face, _footprints))
			else:
				outer = face

	var shore := PackedVector2Array(shore_outline())
	for side: float in [-1.0, 1.0]:
		var half := PackedVector2Array([
			Vector2(0.0, -HALF_EXTENT), Vector2(side * HALF_EXTENT, -HALF_EXTENT),
			Vector2(side * HALF_EXTENT, HALF_EXTENT), Vector2(0.0, HALF_EXTENT),
		])
		var ring_half := Geometry2D.intersect_polygons(outer, half)
		for land_half in Geometry2D.intersect_polygons(shore, half):
			for border in Geometry2D.clip_polygons(land_half, ring_half[0]):
				_land.append_array(_outside_footprints(border, _footprints))
	_land.make_read_only()
	return _land


static func _build_graph() -> void:
	if not _nodes.is_empty():
		return
	for id: String in NODE_POSITIONS:
		_add_node(id, NODE_POSITIONS[id])
	for i in range(6):
		_add_node("circle_%d" % i, CIVIC_CENTER + Vector2.from_angle(deg_to_rad(CIVIC_ANGLES[i])) * CIVIC_RADIUS, "roundabout")
	for i in range(4):
		_add_node(PARK_NODES[i], PARK_CENTER + Vector2.from_angle(-i * PI * 0.5) * PARK_RADII, "curve")

	_add_chain(["ring_nw", "ring_n_park", "ring_n_w", "ring_n_e", "ring_n_arts", "ring_ne"], "avenue", "North Ring")
	_add_chain(["ring_ne", "transit_outer_e", "ring_e_arts", "coast_n"], "avenue", "East Ring")
	for i in range(COAST_NODES.size() - 1):
		var a: Vector2 = _nodes_by_id[COAST_NODES[i]].pos
		var b: Vector2 = _nodes_by_id[COAST_NODES[i + 1]].pos
		var handle := a.distance_to(b) * 0.35
		var points := _bezier(a, a + COAST_TANGENTS[i] * handle, b - COAST_TANGENTS[i + 1] * handle, b)
		_add_edge(COAST_NODES[i], COAST_NODES[i + 1], "boulevard", "Harborfront Promenade", points)
	_add_chain(["ring_marina", "ring_s_e", "ring_s_w", "ring_old_e", "ring_market", "ring_sw"], "avenue", "South Ring")
	_add_chain(["ring_sw", "ring_w_s", "ring_w_old", "ring_w_civic", "ring_w_park", "transit_outer_w", "ring_nw"], "avenue", "West Ring")
	_add_chain(["transit_outer_w", "transit_park", "transit_w", "transit_e", "transit_arts", "transit_outer_e"], "boulevard", "Northern Transit Corridor")
	_add_chain(["ring_n_w", "transit_w", "fin_w_n", "core_w_n", "core_w_s", "south_w", "ring_s_w"], "boulevard", "West Financial Boulevard")
	_add_chain(["ring_n_e", "transit_e", "fin_e_n", "core_e_n", "core_e_s", "south_mid", "ring_s_e"], "boulevard", "Midtown Boulevard")
	_add_chain(["park_e", "uptown_gate", "fin_w_n", "fin_e_n", "art_cross", "arts_museum", "ring_e_arts"], "avenue", "Garden Avenue")
	_add_chain(["core_w_n", "alley_n", "core_e_n"], "boulevard", "Liberty Diagonal")
	_add_chain(["core_e_n", "liberty_e", "mid_e", "harbor_inner", "harbor_pier"], "diagonal", "Liberty Diagonal")
	_add_chain(["civic_s", "core_w_s", "alley_s", "core_e_s", "mid_e", "harbor_gate"], "boulevard", "Plaza Boulevard")
	_add_chain(["south_w", "south_mid", "south_e", "harbor_pier"], "avenue", "Marina Avenue")
	_add_chain(["harbor_inner", "south_e", "ring_marina"], "avenue", "Dock Street")
	_add_chain(["alley_n", "alley_s"], "alley", "Skybridge Alley")
	_add_chain(["ring_n_park", "transit_park", "park_n"], "avenue", "Botanical Avenue")
	_add_chain(["ring_w_park", "park_w"], "avenue", "Garden Gate")
	for i in range(4):
		var next := (i + 1) % 4
		_add_edge(PARK_NODES[i], PARK_NODES[next], "parkway", "Uptown Park Loop",
			_arc(PARK_CENTER, PARK_RADII, -i * PI * 0.5, -(i + 1) * PI * 0.5))
	for i in range(6):
		_add_edge("circle_%d" % i, "circle_%d" % ((i + 1) % 6), "roundabout", "Civic Circle",
			_arc(CIVIC_CENTER, Vector2.ONE * CIVIC_RADIUS, deg_to_rad(CIVIC_ANGLES[i]), deg_to_rad(CIVIC_ANGLES[i + 1])))
	_add_chain(["park_s", "circle_2"], "diagonal", "Liberty Diagonal")
	_add_chain(["circle_0", "core_w_n"], "diagonal", "Liberty Diagonal")
	_add_chain(["circle_1", "uptown_gate"], "avenue", "Civic North Avenue")
	_add_chain(["ring_w_civic", "west_civic", "circle_3"], "avenue", "Civic West Avenue")
	_add_chain(["circle_4", "old_market"], "diagonal", "Market Avenue")
	_add_chain(["circle_5", "civic_s", "old_north"], "avenue", "Civic South Avenue")

	_add_chain(["ring_n_arts", "transit_arts", "arts_museum"], "avenue", "Museum Avenue")
	_add_chain(["arts_museum", "arts_hub", "core_e_n"], "diagonal", "Arts Diagonal")
	_add_chain(["core_w_s", "old_north", "old_shortcut_n", "old_market"], "diagonal", "Arts Diagonal")
	_add_chain(["art_cross", "arts_hub", "liberty_e"], "avenue", "Gallery Avenue")
	_add_chain(["west_civic", "old_market", "market_lane_t", "old_south_w", "ring_market"], "old_street", "Lantern Street")
	_add_chain(["ring_w_old", "old_market"], "old_street", "Market Street")
	_add_chain(["ring_w_s", "old_offset_w", "old_south_w", "old_shortcut_s", "old_offset_e", "old_south_e", "south_w"], "old_street", "Crooked Street")
	_add_chain(["old_north", "old_lane_t", "old_south_e", "ring_old_e"], "old_street", "Foundry Street")
	_add_chain(["old_shortcut_n", "old_alley_w", "old_alley_e", "old_shortcut_s"], "alley", "Market Passage")
	_add_chain(["market_lane_t", "old_alley_w"], "alley", "Ramen Alley")
	_add_chain(["old_alley_e", "old_lane_t"], "alley", "Lantern Alley")

	_add_chain(["west_park_outer", "west_park_inner", "ring_w_park"], "avenue", "Garden Gate")
	_add_chain(["west_civic_outer", "west_civic_inner", "ring_w_civic"], "avenue", "Civic West Avenue")
	_add_chain(["west_market_outer", "west_market_inner", "ring_w_old"], "avenue", "Market Street")
	_add_chain(["west_south_outer", "west_south_inner", "ring_w_s"], "avenue", "West End Avenue")
	_add_chain(["west_park_outer", "west_civic_outer", "west_market_outer", "west_south_outer"], "avenue", "Cedar Avenue")
	_add_chain(["west_park_inner", "west_civic_inner", "west_market_inner", "west_south_inner"], "avenue", "West End Boulevard")
	_add_chain(["north_park_outer", "north_park_inner", "ring_n_park"], "avenue", "Botanical Avenue")
	_add_chain(["north_terminal_outer", "north_terminal_inner", "ring_n_w"], "boulevard", "West Financial Boulevard")
	_add_chain(["north_arts_outer", "north_arts_inner", "ring_n_arts"], "avenue", "Museum Avenue")
	_add_chain(["north_park_outer", "north_terminal_outer", "north_arts_outer"], "avenue", "Northgate Avenue")
	_add_chain(["north_park_inner", "north_terminal_inner", "north_arts_inner", "east_north_inner", "east_north_outer"], "boulevard", "Northgate Boulevard")
	_add_chain(["ring_ne", "east_mid_inner", "east_mid_outer"], "avenue", "East Shore Avenue")
	_add_chain(["ring_e_arts", "east_shore_inner", "east_shore_outer"], "avenue", "Quayside Avenue")
	_add_chain(["east_north_inner", "east_mid_inner", "east_shore_inner"], "avenue", "Breakwater Street")
	_add_chain(["east_north_outer", "east_mid_outer", "east_shore_outer"], "avenue", "East Shore Road")
	_add_chain(["south_west_outer", "south_west_inner", "ring_sw"], "avenue", "West Ring")
	_add_chain(["south_market_outer", "south_market_inner", "ring_market"], "avenue", "Lantern Street")
	_add_chain(["south_financial_outer", "south_financial_inner", "ring_s_w"], "boulevard", "West Financial Boulevard")
	_add_chain(["south_marina_outer", "south_marina_inner", "ring_s_e"], "boulevard", "Midtown Boulevard")
	_add_chain(["south_west_inner", "south_market_inner", "south_financial_inner", "south_marina_inner"], "avenue", "Marina Drive")
	_add_chain(["south_west_outer", "south_market_outer", "south_financial_outer", "south_marina_outer"], "avenue", "Southbank Avenue")
	_add_chain(["north_park_outer", "heights_west", "heights_east", "north_arts_outer"], "avenue", "Skyline Drive")
	_add_chain(["west_park_outer", "foundry_north", "foundry_center", "foundry_south", "west_south_outer"], "avenue", "Foundry Row")
	_add_chain(["west_civic_outer", "foundry_center"], "avenue", "Civic West Avenue")
	_add_chain(["east_north_outer", "quay_north", "quay_south", "east_shore_outer"], "avenue", "Quayside")
	_add_chain(["south_west_outer", "gardens_west"], "avenue", "West Ring")
	_add_chain(["south_marina_outer", "gardens_east"], "boulevard", "Midtown Boulevard")
	_add_edge("gardens_west", "gardens_east", "parkway", "South Gardens",
		_bezier(NODE_POSITIONS.gardens_west, Vector2(-265, 968), Vector2(-105, 1120), NODE_POSITIONS.gardens_east))

	for id: String in _incident:
		var legs: Array = _incident[id]
		legs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.dir as Vector2).angle() < (b.dir as Vector2).angle())
		var node := _nodes_by_id[id]
		if SIGNAL_GROUPS.has(id):
			node.signal_group = SIGNAL_GROUPS[id]
			var axes: Array[Vector2] = [Vector2.UP, Vector2.RIGHT]
			if id == "arts_hub":
				axes = [Vector2(96, -85).normalized(), Vector2(42, 106).normalized()]
			axes.make_read_only()
			node.signal_axes = axes
		if node.kind == "intersection" and legs.size() < 4:
			node.kind = "t_junction" if legs.size() == 3 else ("alley" if legs[0].edge.road_class == "alley" else "curve")
		node.make_read_only()
	_nodes.make_read_only()
	_edges.make_read_only()


static func _add_node(id: String, point: Vector2, kind := "intersection") -> void:
	var axes: Array[Vector2] = []
	var node := {"id": id, "pos": point, "kind": kind, "signal_group": -1, "signal_axes": axes}
	_nodes.append(node)
	_nodes_by_id[id] = node
	_incident[id] = []


static func _add_chain(ids: Array, road_class: String, road_name: String) -> void:
	for i in range(ids.size() - 1):
		_add_edge(ids[i], ids[i + 1], road_class, road_name)


static func _add_edge(from_id: String, to_id: String, road_class: String, road_name: String, points := PackedVector2Array()) -> void:
	var a: Vector2 = _nodes_by_id[from_id].pos
	var b: Vector2 = _nodes_by_id[to_id].pos
	if points.is_empty():
		points = PackedVector2Array([a, b])
	else:
		points[0] = a
		points[-1] = b
	var id := from_id + "__" + to_id
	var distances := PackedFloat32Array([0.0])
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		distances.append(length)
	var profile: Vector3 = ROAD_PROFILES[road_class]
	var half_width := profile.x * 0.5
	_max_half_width = maxf(_max_half_width, half_width)
	_max_walk_reach = maxf(_max_walk_reach, half_width + profile.y)
	var edge := {
		"id": id, "from_id": from_id, "to_id": to_id, "points": points, "distances": distances, "bounds": point_bounds(points),
		"width": profile.x, "walk_width": profile.y, "road_class": road_class, "name": road_name,
		"one_way": road_class == "roundabout", "bus_allowed": road_class != "alley", "speed_weight": profile.z,
		"length": length, "cobble": road_class == "alley" and from_id != "alley_n",
	}
	edge.make_read_only()
	_edges.append(edge)
	_edges_by_id[id] = edge
	_index_route_edge(edge)
	var forward := _route_leg(edge, to_id, 0.0, length)
	forward["key"] = id
	forward["dir"] = a.direction_to(points[1])
	_incident[from_id].append(forward)
	var reverse := _route_leg(edge, from_id, length, 0.0)
	reverse["key"] = id + "_reverse"
	reverse["dir"] = b.direction_to(points[-2])
	_incident[to_id].append(reverse)


static func _index_route_edge(edge: Dictionary) -> void:
	var coverage := (edge.bounds as Rect2).grow(ROUTE_NEARBY_RADIUS)
	var first := Vector2i((coverage.position / ROUTE_CELL_SIZE).floor())
	var last := Vector2i((coverage.end / ROUTE_CELL_SIZE).floor())
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x, z)
			if not _route_cells.has(cell):
				_route_cells[cell] = []
			_route_cells[cell].append(edge)


static func _arc(center: Vector2, radii: Vector2, a: float, b: float) -> PackedVector2Array:
	var steps := ceili(absf(b - a) * maxf(radii.x, radii.y) / 8.0)
	var points := PackedVector2Array()
	for i in range(steps + 1):
		points.append(center + radii * Vector2.from_angle(lerpf(a, b, float(i) / steps)))
	return points


static func _bezier(a: Vector2, handle_a: Vector2, handle_b: Vector2, b: Vector2) -> PackedVector2Array:
	var steps := ceili((a.distance_to(handle_a) + handle_a.distance_to(handle_b) + handle_b.distance_to(b)) / 8.0)
	var points := PackedVector2Array()
	for i in range(steps + 1):
		points.append(a.bezier_interpolate(handle_a, handle_b, b, float(i) / steps))
	return points


static func point_bounds(points: PackedVector2Array) -> Rect2:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	return bounds


static func _junction_reach(id: String, leg: Dictionary) -> float:
	var outward: Vector2 = leg.dir
	var half: float = leg.edge.width * 0.5
	var reach := 0.0
	for neighbor: Dictionary in _incident[id]:
		if neighbor.key == leg.key:
			continue
		var dir: Vector2 = neighbor.dir
		var other_half: float = neighbor.edge.width * 0.5
		var alignment := outward.dot(dir)
		if alignment > 0.0:
			reach = maxf(reach, (other_half + alignment * half) / maxf(0.15, absf(outward.cross(dir))))
		elif alignment > -0.96:
			reach = maxf(reach, other_half)
	return reach


static func _build_anchors(rows: Array, kind: String) -> Array[Dictionary]:
	var anchors: Array[Dictionary] = []
	for row: Array in rows:
		var edge := edge_between(row[2], row[3])
		var reverse: bool = edge.from_id != row[2]
		var distance: float = edge.length - row[4] if reverse else row[4]
		var sample := sample_edge(edge, distance)
		var center: Vector2 = sample.pos
		var direction: Vector2 = -sample.dir if reverse else sample.dir
		var right := right_of(direction)
		var half: float = edge.width * 0.5
		var curb := center + right * half
		var anchor := {
			"id": row[0], "name": row[1], "district": district_at(curb), "edge_id": edge.id,
			"pos": center + right * (half - 2.15), "curb_pos": curb, "dir": direction, "dist_m": distance,
			"outer": false, "side": -1 if reverse else 1,
		}
		anchor.make_read_only()
		anchors.append(anchor)
	for curb in Facilities.planned_curbs():
		if curb.kind != kind:
			continue
		var anchor := curb.duplicate()
		if kind == "bus":
			anchor.id = String(curb.district).to_snake_case()
			anchor.name = curb.district
		else:
			anchor.name = OUTER_TAXI_NAMES[curb.id]
		anchor.make_read_only()
		anchors.append(anchor)
	anchors.make_read_only()
	return anchors


static func _trace_face(start: String, first: Dictionary, visited: Dictionary) -> PackedVector2Array:
	var face := PackedVector2Array()
	var id := start
	var leg := first
	while not visited.has(leg.key):
		visited[leg.key] = true
		var points: PackedVector2Array = leg.edge.points
		if leg.reverse:
			points = points.duplicate()
			points.reverse()
		for i in range(points.size() - 1):
			face.append(points[i])
		var next_id: String = leg.to
		var next_legs: Array = _incident[next_id]
		for i in range(next_legs.size()):
			if next_legs[i].to == id:
				leg = next_legs[posmod(i - 1, next_legs.size())]
				break
		id = next_id
	return face


static func _signed_area(polygon: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(polygon.size()):
		sum += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return sum * 0.5


static func _build_pavement() -> void:
	if not _pavement.is_empty():
		return
	for edge in edges():
		var polygons: Array[PackedVector2Array] = []
		for outline in Geometry2D.offset_polyline(edge.points, edge.width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			polygons.append_array(_outside_footprints(outline, _footprints))
			_footprints.append({"polygon": outline, "bounds": point_bounds(outline)})
		polygons.make_read_only()
		_pavement[edge.id] = polygons
	_pavement.make_read_only()


static func _outside_footprints(face: PackedVector2Array, asphalt: Array[Dictionary]) -> Array[PackedVector2Array]:
	var bounds := point_bounds(face)
	var patches: Array[PackedVector2Array] = [face]
	for footprint in asphalt:
		if not bounds.intersects(footprint.bounds):
			continue
		var remaining: Array[PackedVector2Array] = []
		for patch in patches:
			for land in Geometry2D.clip_polygons(patch, footprint.polygon):
				if absf(_signed_area(land)) > 0.001:
					remaining.append(land)
		patches = remaining
	return patches
