extends RefCounted

const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const Network := preload("res://scripts/alder_rail_network.gd")
const HEIGHT := Network.TRACK_HEIGHT + Crossings.ROAD_TOP
const ROAD_HALF_WIDTH := Crossings.ROAD_HALF_WIDTH
const BRIDGE_HALF_LENGTH := 24.0
const TUNNEL_HALF_LENGTH := 34.0
const BRIDGE_APPROACH := Vector3(-714.0, HEIGHT, 559.0)
const BRIDGE_EXIT := Vector3(-609.0, HEIGHT, 569.0)
const TUNNEL_APPROACH := Vector3(-434.0, HEIGHT, 560.0)
const TUNNEL_EXIT := Vector3(-259.0, HEIGHT, 521.0)
const GULLY_EDGE: Array[Vector2] = [
	Vector2(-68, -23), Vector2(-46, -28), Vector2(-24, -23), Vector2(0, -19), Vector2(25, -21),
	Vector2(49, -30), Vector2(70, -23), Vector2(70, 26), Vector2(49, 32), Vector2(25, 24),
	Vector2(0, 19), Vector2(-24, 21), Vector2(-46, 26), Vector2(-68, 22),
]
const BORE: Array[Vector2] = [
	Vector2(-5.2, -0.24), Vector2(-5.2, 6.4), Vector2(-4.25, 7.75), Vector2(-2.35, 8.57),
	Vector2(0.0, 8.9), Vector2(2.35, 8.57), Vector2(4.25, 7.75), Vector2(5.2, 6.4), Vector2(5.2, -0.24),
]

var path := Curve3D.new()
var connected_crossings: Array[String] = ["orchard_lane", "sunbrook_rd"]
var crossing_faces := PackedVector3Array()
var start_edges := PackedVector3Array()
var end_edges := PackedVector3Array()
var bridge := Transform3D(Basis.looking_at(BRIDGE_EXIT - BRIDGE_APPROACH), (BRIDGE_APPROACH + BRIDGE_EXIT) * 0.5)
var tunnel := Transform3D(Basis.looking_at(TUNNEL_EXIT - TUNNEL_APPROACH), (TUNNEL_APPROACH + TUNNEL_EXIT) * 0.5)
var gully_cut := PackedVector2Array()
var map_line: Array[Vector2] = []


func _init(network: Network) -> void:
	var orchard: Network.LevelCrossingDef
	var sunbrook: Network.LevelCrossingDef
	for crossing in network.crossings:
		if crossing.id == connected_crossings[0]:
			orchard = crossing
		elif crossing.id == connected_crossings[1]:
			sunbrook = crossing
	var west := network.edge_frame(orchard.edge, orchard.distance_m)
	var east := network.edge_frame(sunbrook.edge, sunbrook.distance_m)
	var west_limit := orchard.road_length * 0.5
	var east_limit := sunbrook.road_length * 0.5
	start_edges = PackedVector3Array([
		west * Vector3(west_limit, Crossings.ROAD_TOP, -ROAD_HALF_WIDTH),
		west * Vector3(west_limit, Crossings.ROAD_TOP, ROAD_HALF_WIDTH),
	])
	end_edges = PackedVector3Array([
		east * Vector3(east_limit, Crossings.ROAD_TOP, ROAD_HALF_WIDTH),
		east * Vector3(east_limit, Crossings.ROAD_TOP, -ROAD_HALF_WIDTH),
	])
	for point in Crossings.road_collision_faces(orchard.road_length):
		crossing_faces.append(west * point)
	for point in Crossings.road_collision_faces(sunbrook.road_length):
		crossing_faces.append(east * point)
	var points: Array[Vector3] = [
		west * Vector3(west_limit, Crossings.ROAD_TOP, 0.0),
		Vector3(-790, HEIGHT, 498), Vector3(-750, HEIGHT, 549), BRIDGE_APPROACH, BRIDGE_EXIT,
		TUNNEL_APPROACH, TUNNEL_EXIT, Vector3(-189, HEIGHT, 491),
		east * Vector3(east_limit, Crossings.ROAD_TOP, 0.0),
	]
	path.bake_interval = 3.0
	for index in points.size():
		var tangent: Vector3
		if index == 0:
			tangent = west.basis.x * points[0].distance_to(points[1]) * 0.34
		elif index == points.size() - 1:
			tangent = -east.basis.x * points[index - 1].distance_to(points[index]) * 0.34
		else:
			var before := points[index] - points[index - 1]
			var after := points[index + 1] - points[index]
			var direction := (before.normalized() + after.normalized()).normalized()
			if points[index] in [BRIDGE_APPROACH, BRIDGE_EXIT]:
				direction = -bridge.basis.z
			elif points[index] in [TUNNEL_APPROACH, TUNNEL_EXIT]:
				direction = -tunnel.basis.z
			tangent = direction * minf(before.length(), after.length()) * 0.38
		path.add_point(points[index], -tangent, tangent)
	for point in path.get_baked_points():
		map_line.append(Vector2(point.x, point.z))
	for point in GULLY_EDGE:
		var world := bridge * Vector3(point.x, 0.0, point.y)
		gully_cut.append(Vector2(world.x, world.z))
