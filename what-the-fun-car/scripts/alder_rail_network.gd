class_name AlderRailNetwork
extends RefCounted

const EDGE_NAMES := ["West Return", "Orchard Line", "Kiln Cut", "East Return", "Harbour Line", "Reed Cut"]
const POINT_NAMES := ["West Point", "Meadow East", "Harbour East", "Harbour West"]
const EDGE_START := [3, 0, 0, 1, 2, 2]
const EDGE_END := [0, 1, 1, 2, 3, 3]
const JUNCTIONS := [Vector3(-234, 0.32, 92), Vector3(234, 0.32, 92), Vector3(234, 0.32, -92), Vector3(-234, 0.32, -92)]
const REAR_EXTENT := 18.0
const FRONT_EXTENT := 6.0

class Station:
	var id: String
	var label: String
	var edge: int
	var stop_m: float
	var initial_destinations: Array[String]
	var refill_destinations: Array[String]

	func _init(station_id: String, station_label: String, station_edge: int, station_stop_m: float, initial: Array[String], refill: Array[String]) -> void:
		id = station_id
		label = station_label
		edge = station_edge
		stop_m = station_stop_m
		initial_destinations = initial
		refill_destinations = refill


var stations: Array[Station] = []
var curves: Array[Curve3D] = []
var lengths: Array[float] = []
var selected: Array[bool] = [false, false, false, false]

var _route: Array[int] = []
var _index := 0
var _distance := 0.0


func _init() -> void:
	var shapes: Array[Array] = [
		[Vector2(-234, -92), Vector2(-326, 0), Vector2(-234, 92)],
		[Vector2(-234, 92), Vector2(-162, 125), Vector2(0, 158), Vector2(162, 125), Vector2(234, 92)],
		[Vector2(-234, 92), Vector2(-162, 70), Vector2(-95, -40), Vector2(0, -65), Vector2(95, -40), Vector2(162, 70), Vector2(234, 92)],
		[Vector2(234, 92), Vector2(326, 0), Vector2(234, -92)],
		[Vector2(234, -92), Vector2(162, -125), Vector2(0, -158), Vector2(-162, -125), Vector2(-234, -92)],
		[Vector2(234, -92), Vector2(162, -70), Vector2(95, 40), Vector2(0, 65), Vector2(-95, 40), Vector2(-162, -70), Vector2(-234, -92)]
	]
	for edge in shapes.size():
		var points: Array = shapes[edge]
		var curve := Curve3D.new()
		curve.bake_interval = 0.35
		for index in points.size():
			var point: Vector2 = points[index]
			var tangent := Vector2.ZERO
			if edge == 0 or edge == 3:
				var side := -1.0 if edge == 0 else 1.0
				var directions := [Vector2(side, 0), Vector2(0, -side), Vector2(-side, 0)]
				tangent = directions[index] * 50.810196
			elif index == 0 or index == points.size() - 1:
				tangent = Vector2(28.0 if edge < 3 else -28.0, 0)
			else:
				var before: Vector2 = point - points[index - 1]
				var after: Vector2 = points[index + 1] - point
				tangent = (before.normalized() + after.normalized()).normalized() * minf(before.length(), after.length()) * 0.38
			var handle := Vector3(tangent.x, 0, tangent.y)
			curve.add_point(Vector3(point.x, 0.32, point.y), -handle, handle)
		curves.append(curve)
		lengths.append(curve.get_baked_length())
	stations.assign([
		Station.new("alder", "Alder Vale", 0, lengths[0] - 62.0, ["orchard", "east", "orchard"], ["kiln", "east", "orchard"]),
		Station.new("orchard", "Orchard", 1, lengths[1] * 0.5, ["east", "alder", "east"], ["east", "alder", "east"]),
		Station.new("kiln", "Kiln", 2, lengths[2] * 0.5, ["east", "alder", "east"], ["east", "alder", "east"]),
		Station.new("east", "East Return", 3, lengths[3] * 0.5, ["alder", "alder", "alder"], ["quay", "reed", "alder"]),
		Station.new("quay", "North Quay", 4, lengths[4] * 0.5 + 55.0, ["alder", "alder", "orchard"], ["east", "alder", "orchard"]),
		Station.new("reed", "Reed Cut", 5, lengths[5] * 0.5, ["east", "east", "alder"], ["kiln", "east", "alder"])
	])
	reset()


func reset() -> void:
	selected.fill(false)
	_route.assign([0])
	_index = 0
	_distance = lengths[0] - 62.0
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
	return _locate(offset)


func edge_frame(edge: int, distance: float) -> Transform3D:
	distance = clampf(distance, 0.0, lengths[edge])
	var curve := curves[edge]
	var position := curve.sample_baked(distance)
	var tangent := curve.sample_baked(minf(distance + 0.3, lengths[edge])) - curve.sample_baked(maxf(distance - 0.3, 0.0))
	return Transform3D(Basis.looking_at(tangent.normalized(), Vector3.UP), position)


func edge_at(offset: float = 0.0) -> int:
	return int(_locate(offset).x)


func upcoming(reverse: bool) -> Dictionary:
	var edge := _route[_index]
	var route_index := _index
	var distance := _distance if reverse else lengths[edge] - _distance
	for step in 12:
		var point: int = EDGE_START[edge] if reverse else EDGE_END[edge]
		var facing := point == 1 or point == 3 if reverse else point == 0 or point == 2
		if facing and not _point_occupied(point):
			var branches := branch_edges(point)
			return {"id": point, "distance": distance, "branch": branches.y if selected[point] else branches.x}
		route_index += -1 if reverse else 1
		if route_index >= 0 and route_index < _route.size():
			edge = _route[route_index]
		else:
			edge = _backward_edge(edge) if reverse else _forward_edge(edge)
		distance += lengths[edge]
	assert(false, "The railway must have an unoccupied facing turnout")
	return {}


func next_station(reverse: bool) -> Dictionary:
	var edge := _route[_index]
	var route_index := _index
	var distance := 0.0
	var position := _distance
	for step in 5:
		for station in stations:
			if station.edge != edge:
				continue
			var ahead := position - station.stop_m if reverse else station.stop_m - position
			if ahead > 0.0:
				return {"station_id": station.id, "distance_m": distance + ahead}
		distance += position if reverse else lengths[edge] - position
		route_index += -1 if reverse else 1
		if route_index >= 0 and route_index < _route.size():
			edge = _route[route_index]
		else:
			edge = _backward_edge(edge) if reverse else _forward_edge(edge)
		position = lengths[edge] if reverse else 0.0
	assert(false, "The railway must have a station within one circuit")
	return {}


func throw_points(reverse: bool) -> int:
	var point: int = upcoming(reverse).id
	selected[point] = not selected[point]
	return point


func junction_position(id: int) -> Vector3:
	return JUNCTIONS[id]


func branch_edges(id: int) -> Vector2i:
	return Vector2i(1, 2) if id < 2 else Vector2i(4, 5)


func _forward_edge(edge: int) -> int:
	match edge:
		0:
			return 2 if selected[0] else 1
		1, 2:
			return 3
		3:
			return 5 if selected[2] else 4
		4, 5:
			return 0
	assert(false, "Unknown railway edge")
	return -1


func _backward_edge(edge: int) -> int:
	match edge:
		0:
			return 5 if selected[3] else 4
		1, 2:
			return 0
		3:
			return 2 if selected[1] else 1
		4, 5:
			return 3
	assert(false, "Unknown railway edge")
	return -1


func _locate(offset: float) -> Vector2:
	var index := _index
	var edge := _route[index]
	var distance := _distance + offset
	while distance >= lengths[edge]:
		distance -= lengths[edge]
		index += 1
		edge = _route[index] if index < _route.size() else _forward_edge(edge)
	while distance < 0.0:
		index -= 1
		edge = _route[index] if index >= 0 else _backward_edge(edge)
		distance += lengths[edge]
	return Vector2(edge, distance)


func _reserve_footprint() -> void:
	var start := -_distance
	for index in _index:
		start -= lengths[_route[index]]
	while start + lengths[_route[0]] < -REAR_EXTENT and _index > 0:
		start += lengths[_route.pop_front()]
		_index -= 1
	while start >= -REAR_EXTENT:
		_route.push_front(_backward_edge(_route[0]))
		start -= lengths[_route[0]]
		_index += 1
	var end := start
	for edge in _route:
		end += lengths[edge]
	while end - lengths[_route.back()] > FRONT_EXTENT and _index < _route.size() - 1:
		end -= lengths[_route.pop_back()]
	while end <= FRONT_EXTENT:
		_route.append(_forward_edge(_route.back()))
		end += lengths[_route.back()]
	for index in range(_route.size() - 1):
		_align_points(_route[index], _route[index + 1])


func _align_points(incoming_edge: int, outgoing_edge: int) -> void:
	var point: int = EDGE_END[incoming_edge]
	var branch := outgoing_edge if incoming_edge == 0 or incoming_edge == 3 else incoming_edge
	selected[point] = branch == branch_edges(point).y


func _point_occupied(point: int) -> bool:
	var boundary := -_distance
	for index in _index:
		boundary -= lengths[_route[index]]
	for edge in _route:
		if EDGE_START[edge] == point and boundary >= -REAR_EXTENT and boundary <= FRONT_EXTENT:
			return true
		boundary += lengths[edge]
	return false
