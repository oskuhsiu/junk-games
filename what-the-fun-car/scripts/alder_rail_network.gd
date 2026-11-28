class_name AlderRailNetwork
extends RefCounted

const EDGE_NAMES: Array[String] = [
	"West Coast Return", "Orchard Line", "Kiln West Cut", "Sunbrook Line", "Meadow Line", "Quarry Loop",
	"East Cliff Return", "Harbour Line", "Reed East Cut", "Highland Line", "Lagoon Line", "Marsh Loop",
	"Kiln North Cut", "Valley South Dip", "Kiln East Cut", "River South Cut", "Valley North Arch", "Reed West Cut"
]
const EDGE_SHORT_NAMES: Array[String] = [
	"ACORN", "APPLE", "KILN CUT", "BROOK", "WOOLLY", "PEBBLE",
	"CAPE", "CRAB", "VALLEY", "SQUIRREL", "SHELL", "FROG",
	"KILN", "SOUTH DIP", "EAST CUT", "BUTTERFLY", "NORTH ARCH", "WEST CUT"
]
const EDGE_START: Array[int] = [7, 0, 0, 1, 2, 2, 3, 4, 4, 5, 6, 6, 8, 8, 9, 10, 10, 11]
const EDGE_END: Array[int] = [0, 1, 8, 2, 3, 5, 4, 5, 10, 6, 7, 1, 9, 9, 3, 11, 11, 7]
const JUNCTIONS: Array[Vector3] = [
	Vector3(-840, 0.32, 300), Vector3(-240, 0.32, 340), Vector3(240, 0.32, 340), Vector3(840, 0.32, 300),
	Vector3(840, 0.32, -300), Vector3(240, 0.32, -340), Vector3(-240, 0.32, -340), Vector3(-840, 0.32, -300),
	Vector3(-340, 0.32, -90), Vector3(340, 0.32, -90), Vector3(340, 0.32, 90), Vector3(-340, 0.32, 90)
]
const JUNCTION_TANGENTS: Array[Vector2] = [
	Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT,
	Vector2.LEFT, Vector2.LEFT, Vector2.LEFT, Vector2.LEFT,
	Vector2.RIGHT, Vector2.RIGHT, Vector2.LEFT, Vector2.LEFT
]
const JUNCTION_IS_SPLIT: Array[bool] = [true, false, true, false, true, false, true, false, true, false, true, false]
const JUNCTION_TRUNK: Array[int] = [0, 3, 3, 6, 6, 9, 9, 0, 2, 14, 8, 17]
const JUNCTION_BRANCHES: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(1, 11), Vector2i(4, 5), Vector2i(4, 14), Vector2i(7, 8), Vector2i(7, 5),
	Vector2i(10, 11), Vector2i(10, 17), Vector2i(12, 13), Vector2i(12, 13), Vector2i(15, 16), Vector2i(15, 16)
]
const REAR_EXTENT := 18.0
const FRONT_EXTENT := 6.0
const TRACK_HEIGHT := 0.32

class Station:
	var id: String
	var label: String
	var edge: int
	var stop_m: float
	var initial_destinations: Array[String]
	var refill_destinations: Array[String]
	var kind: String

	func _init(station_id: String, station_label: String, station_edge: int, station_stop_m: float, initial: Array[String], refill: Array[String], biome: String) -> void:
		id = station_id
		label = station_label
		edge = station_edge
		stop_m = station_stop_m
		initial_destinations = initial
		refill_destinations = refill
		kind = biome

class LevelCrossingDef:
	var id: String
	var label: String
	var edge: int
	var distance_m: float
	var road_length: float
	var style: String
	var has_traffic: bool

	func _init(crossing_id: String, crossing_label: String, crossing_edge: int, track_m: float, road_m: float, road_style: String, traffic: bool) -> void:
		id = crossing_id
		label = crossing_label
		edge = crossing_edge
		distance_m = track_m
		road_length = road_m
		style = road_style
		has_traffic = traffic


static var POINT_NAMES := PackedStringArray([
	"West Point", "Orchard Merge", "Sunbrook Fork", "Meadow East", "Harbour East", "Quay Merge",
	"Pine Fork", "Harbour West", "Kiln West", "Kiln East", "Valley East", "Valley West"
])

var stations: Array[Station] = []
var crossings: Array[LevelCrossingDef] = []
var curves: Array[Curve3D] = []
var lengths: Array[float] = []
var selected: Array[bool] = []
var rear_extent := REAR_EXTENT
var front_extent := FRONT_EXTENT

var _route: Array[int] = []
var _index := 0
var _distance := 0.0
var _diamonds: Array[Dictionary] = []


func _init() -> void:
	var waypoints: Array[Array] = [
		[Vector2(-1150, 0)],
		[Vector2(-540, 515)],
		[Vector2(-600, 185), Vector2(-475, -5)],
		[Vector2(0, 395)],
		[Vector2(540, 515)],
		[Vector2(575, 230), Vector2(685, 0), Vector2(575, -230)],
		[Vector2(1150, 0)],
		[Vector2(540, -515)],
		[Vector2(600, -185), Vector2(475, 5)],
		[Vector2(0, -395)],
		[Vector2(-540, -515)],
		[Vector2(-575, -230), Vector2(-685, 0), Vector2(-575, 230)],
		[Vector2(0, -145)],
		[Vector2(-170, 35), Vector2(0, 235), Vector2(170, 35)],
		[Vector2(475, 5), Vector2(600, 185)],
		[Vector2(0, 145)],
		[Vector2(170, -35), Vector2(0, -235), Vector2(-170, -35)],
		[Vector2(-475, -5), Vector2(-600, -185)]
	]
	for edge in waypoints.size():
		var start := JUNCTIONS[EDGE_START[edge]]
		var end := JUNCTIONS[EDGE_END[edge]]
		var points: Array[Vector2] = [Vector2(start.x, start.z)]
		points.append_array(waypoints[edge])
		points.append(Vector2(end.x, end.z))
		var curve := Curve3D.new()
		curve.bake_interval = 0.35
		var turnaround := edge == 0 or edge == 6
		for index in points.size():
			var point := points[index]
			var tangent: Vector2
			if index == 0:
				var handle_length := 168.4 if turnaround else minf(92.0, point.distance_to(points[1]) * 0.34)
				tangent = JUNCTION_TANGENTS[EDGE_START[edge]] * handle_length
			elif index == points.size() - 1:
				var handle_length := 168.4 if turnaround else minf(92.0, point.distance_to(points[index - 1]) * 0.34)
				tangent = JUNCTION_TANGENTS[EDGE_END[edge]] * handle_length
			elif turnaround:
				tangent = (Vector2.DOWN if edge == 0 else Vector2.UP) * 168.4
			else:
				var before := point - points[index - 1]
				var after := points[index + 1] - point
				tangent = (before.normalized() + after.normalized()).normalized() * minf(before.length(), after.length()) * 0.38
			var handle := Vector3(tangent.x, 0, tangent.y)
			curve.add_point(Vector3(point.x, TRACK_HEIGHT, point.y), -handle, handle)
		curves.append(curve)
		lengths.append(curve.get_baked_length())
	stations.assign([
		Station.new("alder", "Acorn Town", 0, lengths[0] - 110.0, ["orchard", "east", "orchard"], ["kiln", "east", "orchard"], "town"),
		Station.new("orchard", "Apple Mill", 1, lengths[1] * 0.5, ["sunbrook", "meadow", "sunbrook"], ["sunbrook", "east", "quarry"], "rural"),
		Station.new("sunbrook", "Bubble Brook", 3, lengths[3] * 0.5, ["meadow", "east", "quarry"], ["east", "meadow", "pinecross"], "town"),
		Station.new("meadow", "Woolly Meadow", 4, lengths[4] * 0.5, ["east", "quay", "east"], ["east", "quay", "riverbend"], "rural"),
		Station.new("east", "Seagull Cape", 6, lengths[6] * 0.5, ["quay", "pinecross", "riverbend"], ["quay", "riverbend", "pinecross"], "town"),
		Station.new("quay", "Crab Quay", 7, lengths[7] * 0.5, ["pinecross", "lagoon", "alder"], ["pinecross", "reed", "alder"], "harbour"),
		Station.new("pinecross", "Squirrel Woods", 9, lengths[9] * 0.5, ["lagoon", "alder", "reed"], ["lagoon", "alder", "orchard"], "forest"),
		Station.new("lagoon", "Seashell Bay", 10, lengths[10] * 0.5, ["alder", "orchard", "alder"], ["alder", "orchard", "kiln"], "lagoon"),
		Station.new("kiln", "Puffing Kiln", 12, lengths[12] * 0.5, ["east", "quay", "east"], ["east", "riverbend", "quay"], "industrial"),
		Station.new("riverbend", "Butterfly Vale", 15, lengths[15] * 0.5, ["alder", "orchard", "alder"], ["alder", "kiln", "orchard"], "valley"),
		Station.new("reed", "Frog Pond", 11, lengths[11] * 0.5, ["sunbrook", "meadow", "quarry"], ["sunbrook", "east", "meadow"], "marsh"),
		Station.new("quarry", "Pebble Canyon", 5, lengths[5] * 0.5, ["pinecross", "lagoon", "reed"], ["pinecross", "alder", "lagoon"], "quarry")
	])
	crossings.assign([
		LevelCrossingDef.new("alder_ave", "Alder Avenue", 0, lengths[0] * 0.44, 160.0, "town", true),
		LevelCrossingDef.new("orchard_lane", "Orchard Lane", 1, lengths[1] * 0.24, 132.0, "rural", true),
		LevelCrossingDef.new("sunbrook_rd", "Sunbrook Road", 3, lengths[3] * 0.22, 164.0, "town", true),
		LevelCrossingDef.new("meadow_way", "Meadow Way", 4, lengths[4] * 0.74, 144.0, "rural", true),
		LevelCrossingDef.new("eastcliff_hwy", "Eastcliff Highway", 6, lengths[6] * 0.24, 176.0, "highway", true),
		LevelCrossingDef.new("quay_rd", "Quay Road", 7, lengths[7] * 0.74, 148.0, "town", true),
		LevelCrossingDef.new("pine_trail", "Pine Trail", 9, lengths[9] * 0.78, 122.0, "rural", false),
		LevelCrossingDef.new("valley_rd", "Valley Road", 15, lengths[15] * 0.24, 104.0, "rural", true)
	])
	selected.resize(JUNCTIONS.size())
	reset()


func reset() -> void:
	selected.fill(false)
	_route.assign([0])
	_index = 0
	_distance = stations[0].stop_m
	_reserve_footprint()


func set_consist_extents(rear: float, front: float) -> void:
	rear_extent = rear
	front_extent = front
	_reserve_footprint()


func move_train(signed_metres: float) -> void:
	_distance += signed_metres
	while _distance >= lengths[_route[_index]]:
		_distance -= lengths[_route[_index]]
		if _index + 1 == _route.size():
			_route.append(_forward_edge(_route[_index]))
		_align_points(_route[_index], _route[_index + 1])
		_index += 1
	while _distance < 0.0:
		var departed_edge := _route[_index]
		if _index == 0:
			_route.push_front(_backward_edge(_route[0]))
		else:
			_index -= 1
		_align_points(_route[_index], departed_edge)
		_distance += lengths[_route[_index]]
	_reserve_footprint()


func pose_at(offset_from_loco_m: float = 0.0) -> Transform3D:
	var location := location_at(offset_from_loco_m)
	return edge_frame(int(location.x), location.y)


func location_at(offset: float = 0.0) -> Vector2:
	var index := _index
	var edge := _route[index]
	var distance := _distance + offset
	while distance >= lengths[edge]:
		distance -= lengths[edge]
		index += 1
		edge = _route_edge(index, edge, false)
	while distance < 0.0:
		index -= 1
		edge = _route_edge(index, edge, true)
		distance += lengths[edge]
	return Vector2(edge, distance)


func edge_frame(edge: int, distance: float) -> Transform3D:
	distance = clampf(distance, 0.0, lengths[edge])
	var curve := curves[edge]
	var position := curve.sample_baked(distance)
	var tangent: Vector3
	if distance == 0.0 or distance == lengths[edge]:
		var point := EDGE_START[edge] if distance == 0.0 else EDGE_END[edge]
		var direction := JUNCTION_TANGENTS[point]
		tangent = Vector3(direction.x, 0.0, direction.y)
	else:
		tangent = curve.sample_baked(minf(distance + 0.3, lengths[edge])) - curve.sample_baked(maxf(distance - 0.3, 0.0))
	return Transform3D(Basis.looking_at(tangent.normalized(), Vector3.UP), position)


func edge_at(offset: float = 0.0) -> int:
	return int(location_at(offset).x)


func upcoming(reverse: bool) -> Dictionary:
	var edge := _route[_index]
	var route_index := _index
	var distance := _distance if reverse else lengths[edge] - _distance
	for step in 32:
		var point := EDGE_START[edge] if reverse else EDGE_END[edge]
		if JUNCTION_IS_SPLIT[point] != reverse and not _point_occupied(point):
			var branches := branch_edges(point)
			return {"id": point, "distance": distance, "branch": branches.y if selected[point] else branches.x}
		route_index += -1 if reverse else 1
		edge = _route_edge(route_index, edge, reverse)
		distance += lengths[edge]
	assert(false, "The railway must have an unoccupied facing turnout")
	return {}


func next_station(reverse: bool) -> Dictionary:
	var edge := _route[_index]
	var route_index := _index
	var distance := 0.0
	var position := _distance
	for step in 32:
		for station in stations:
			if station.edge != edge:
				continue
			var ahead := position - station.stop_m if reverse else station.stop_m - position
			if ahead > 0.0:
				return {"station_id": station.id, "distance_m": distance + ahead}
		distance += position if reverse else lengths[edge] - position
		route_index += -1 if reverse else 1
		edge = _route_edge(route_index, edge, reverse)
		position = lengths[edge] if reverse else 0.0
	assert(false, "The railway must have a station within one circuit")
	return {}


func crossing_ahead_distance(target_edge: int, target_dist: float, reverse: bool, max_distance: float) -> float:
	var edge := _route[_index]
	var route_index := _index
	var distance := 0.0
	var position := _distance
	for step in 32:
		if edge == target_edge:
			var ahead := position - target_dist if reverse else target_dist - position
			if ahead >= 0.0 and distance + ahead <= max_distance:
				return distance + ahead
		distance += position if reverse else lengths[edge] - position
		if distance > max_distance:
			break
		route_index += -1 if reverse else 1
		edge = _route_edge(route_index, edge, reverse)
		position = lengths[edge] if reverse else 0.0
	return INF


func consist_distance_to(target_edge: int, target_dist: float) -> float:
	var start := _route_start()
	var nearest := INF
	for edge in _route:
		var end := start + lengths[edge]
		if edge == target_edge and end >= -rear_extent and start <= front_extent:
			var first := maxf(0.0, -rear_extent - start)
			var last := minf(lengths[edge], front_extent - start)
			nearest = minf(nearest, absf(target_dist - clampf(target_dist, first, last)))
		start = end
	return nearest


func find_diamond_crossings() -> Array[Dictionary]:
	if not _diamonds.is_empty():
		return _diamonds
	const STEP := 4.0
	const CELL := 24.0
	var samples: Array[PackedVector2Array] = []
	var buckets: Dictionary[Vector2i, Array] = {}
	for edge in curves.size():
		var junctions := [EDGE_START[edge], EDGE_END[edge]]
		var line := PackedVector2Array()
		for index in ceili(lengths[edge] / STEP) + 1:
			var point := curves[edge].sample_baked(minf(index * STEP, lengths[edge]))
			line.append(Vector2(point.x, point.z))
		samples.append(line)
		for index in line.size() - 1:
			var start := line[index]
			var end := line[index + 1]
			var low := Vector2i((start.min(end) / CELL).floor())
			var high := Vector2i((start.max(end) / CELL).floor())
			for x in range(low.x, high.x + 1):
				for z in range(low.y, high.y + 1):
					var key := Vector2i(x, z)
					if not buckets.has(key):
						buckets[key] = []
					var bucket: Array = buckets[key]
					for other: Vector2i in bucket:
						if other.x == edge or EDGE_START[other.x] in junctions or EDGE_END[other.x] in junctions:
							continue
						var other_start := samples[other.x][other.y]
						var other_end := samples[other.x][other.y + 1]
						var hit: Variant = Geometry2D.segment_intersects_segment(other_start, other_end, start, end)
						if hit == null or Vector2i((hit / CELL).floor()) != key:
							continue
						var position := Vector3(hit.x, TRACK_HEIGHT, hit.y)
						var near_junction := false
						for junction in JUNCTIONS:
							if position.distance_squared_to(junction) < 225.0:
								near_junction = true
								break
						var duplicate := false
						for crossing in _diamonds:
							if crossing.edge_a == other.x and crossing.edge_b == edge and position.distance_squared_to(crossing.position) < 0.01:
								duplicate = true
								break
						if not near_junction and not duplicate:
							_diamonds.append({
								"position": position, "edge_a": other.x, "edge_b": edge,
								"dist_a": curves[other.x].get_closest_offset(position),
								"dist_b": curves[edge].get_closest_offset(position)
							})
					bucket.append(Vector2i(edge, index))
	return _diamonds


func throw_points(reverse: bool) -> int:
	var point: int = upcoming(reverse).id
	selected[point] = not selected[point]
	return point


func junction_position(id: int) -> Vector3:
	return JUNCTIONS[id]


func branch_edges(id: int) -> Vector2i:
	return JUNCTION_BRANCHES[id]


func _forward_edge(edge: int) -> int:
	var point := EDGE_END[edge]
	if not JUNCTION_IS_SPLIT[point]:
		return JUNCTION_TRUNK[point]
	var branches := branch_edges(point)
	return branches.y if selected[point] else branches.x


func _backward_edge(edge: int) -> int:
	var point := EDGE_START[edge]
	if JUNCTION_IS_SPLIT[point]:
		return JUNCTION_TRUNK[point]
	var branches := branch_edges(point)
	return branches.y if selected[point] else branches.x


func _route_edge(index: int, edge: int, reverse: bool) -> int:
	if index >= 0 and index < _route.size():
		return _route[index]
	return _backward_edge(edge) if reverse else _forward_edge(edge)


func _route_start() -> float:
	var start := -_distance
	for index in _index:
		start -= lengths[_route[index]]
	return start


func _reserve_footprint() -> void:
	var start := _route_start()
	while start + lengths[_route[0]] < -rear_extent and _index > 0:
		start += lengths[_route.pop_front()]
		_index -= 1
	while start >= -rear_extent:
		_route.push_front(_backward_edge(_route[0]))
		start -= lengths[_route[0]]
		_index += 1
	var end := start
	for edge in _route:
		end += lengths[edge]
	while end - lengths[_route.back()] > front_extent and _index < _route.size() - 1:
		end -= lengths[_route.pop_back()]
	while end <= front_extent:
		_route.append(_forward_edge(_route.back()))
		end += lengths[_route.back()]
	for index in range(_route.size() - 1):
		_align_points(_route[index], _route[index + 1])


func _align_points(incoming_edge: int, outgoing_edge: int) -> void:
	var point := EDGE_END[incoming_edge]
	assert(EDGE_START[outgoing_edge] == point)
	var branch := outgoing_edge if JUNCTION_IS_SPLIT[point] else incoming_edge
	selected[point] = branch == branch_edges(point).y


func _point_occupied(point: int) -> bool:
	var boundary := _route_start()
	for edge in _route:
		if EDGE_START[edge] == point and boundary >= -rear_extent and boundary <= front_extent:
			return true
		boundary += lengths[edge]
	return false
