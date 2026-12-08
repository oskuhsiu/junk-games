extends "res://scripts/port_alder.gd"

const Network := preload("res://scripts/alder_rail_network.gd")
const Landscape := preload("res://scripts/alder_rail_landscape.gd")
const Crossings := preload("res://scripts/alder_rail_crossings.gd")
const Stock := preload("res://scripts/alder_rail_stock.gd")
const LINK_HEIGHT := Network.TRACK_HEIGHT + Crossings.ROAD_TOP
const TRAIN_SPEED := 18.0

var network := Network.new()
var landscape: Landscape
var crossings: Crossings
var stock: Stock
var _roads: Array = []
var _spawn: Transform3D


func _ready() -> void:
	var orchard: Network.LevelCrossingDef
	var sunbrook: Network.LevelCrossingDef
	for definition in network.crossings:
		if definition.id == "orchard_lane":
			orchard = definition
		elif definition.id == "sunbrook_rd":
			sunbrook = definition
		var frame := network.edge_frame(definition.edge, definition.distance_m)
		var half := frame.basis.x * definition.road_length * 0.5
		_roads.append([Vector2(frame.origin.x - half.x, frame.origin.z - half.z), Vector2(frame.origin.x + half.x, frame.origin.z + half.z)])
	var orchard_frame := network.edge_frame(orchard.edge, orchard.distance_m)
	var sunbrook_frame := network.edge_frame(sunbrook.edge, sunbrook.distance_m)
	_spawn = Transform3D(Basis.looking_at(orchard_frame.basis.x), orchard_frame * Vector3(-36.0, Crossings.ROAD_TOP + 0.75, 1.8))
	var start := orchard_frame * Vector3(orchard.road_length * 0.5 - 0.5, Crossings.ROAD_TOP, 0.0)
	var end := sunbrook_frame * Vector3(sunbrook.road_length * 0.5 - 0.5, Crossings.ROAD_TOP, 0.0)
	var link := _build_connector(start, end, orchard_frame.basis.x, -sunbrook_frame.basis.x)
	landscape = Landscape.new()
	landscape.name = "Vale"
	add_child(landscape)
	landscape.build(network, link)
	landscape.set_active(true)
	crossings = Crossings.new()
	crossings.name = "LevelCrossings"
	add_child(crossings)
	crossings.build(network, true)
	stock = Stock.new()
	stock.name = "RailTraffic"
	add_child(stock)
	stock.build()
	stock.reset_pose(network)
	_add_train_collision(stock.locomotive, Vector3(0.0, 1.96, -0.04), Vector3(2.62, 3.12, 11.60))
	_add_train_collision(stock.coach, Vector3(0.0, 2.07, -0.05), Vector3(2.68, 3.02, 11.30))


func _add_train_collision(car: Node3D, center: Vector3, size: Vector3) -> void:
	var body := AnimatableBody3D.new()
	body.name = "RoadCollision"
	body.sync_to_physics = false
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = center
	body.add_child(collider)
	car.add_child(body)


func _physics_process(delta: float) -> void:
	network.move_train(TRAIN_SPEED * delta)
	stock.update_pose(network, TRAIN_SPEED)
	crossings.listener_position = get_viewport().get_camera_3d().global_position
	crossings.update_crossings(delta, network, TRAIN_SPEED, false, true)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_DISABLED, NOTIFICATION_ENABLED] and is_node_ready():
		crossings.set_active(what == NOTIFICATION_ENABLED)


func reset_road_props() -> void:
	super.reset_road_props()
	network.reset()
	stock.reset_pose(network)
	crossings.reset(network)


func _build_connector(start: Vector3, end: Vector3, start_direction: Vector3, end_direction: Vector3) -> Curve3D:
	var points: Array[Vector3] = [
		start, Vector3(-790, LINK_HEIGHT, 498), Vector3(-750, LINK_HEIGHT, 549),
		Vector3(-536, LINK_HEIGHT, 570), Vector3(-301, LINK_HEIGHT, 533),
		Vector3(-189, LINK_HEIGHT, 491), end,
	]
	var path := Curve3D.new()
	path.bake_interval = 5.0
	for index in points.size():
		var tangent: Vector3
		if index == 0:
			tangent = start_direction * points[0].distance_to(points[1]) * 0.34
		elif index == points.size() - 1:
			tangent = end_direction * points[index - 1].distance_to(points[index]) * 0.34
		else:
			var before := points[index] - points[index - 1]
			var after := points[index + 1] - points[index]
			tangent = (before.normalized() + after.normalized()).normalized() * minf(before.length(), after.length()) * 0.38
		path.add_point(points[index], -tangent, tangent)
	var line: Array = []
	for point in path.get_baked_points():
		line.append(Vector2(point.x, point.z))
	_roads.append(line)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	_stroke(PackedVector2Array(line), Crossings.ROAD_HALF_WIDTH * 2.0, LINK_HEIGHT, vertices, normals)
	var surface := _mesh("OrchardConnector", vertices, normals, _material("vale_asphalt", Color("62686a")), true)
	surface.get_child(0).add_to_group(&"driving_terrain")
	vertices.clear()
	normals.clear()
	for metres in range(8, floori(path.get_baked_length()) - 5, 8):
		var point := path.sample_baked(metres)
		var direction := path.sample_baked(metres + 1.0) - path.sample_baked(metres - 1.0)
		_line_mark(Vector2(point.x, point.z), Vector2(direction.x, direction.z).normalized(), 2.8, 0.12, vertices, normals, LINK_HEIGHT + 0.008)
	_mesh("OrchardConnectorPaint", vertices, normals, _material("vale_road_paint", Crossings.CREAM))
	return path


func get_spawn_transform() -> Transform3D:
	return global_transform * _spawn


func get_airfield_spawn_transform() -> Transform3D:
	return get_spawn_transform()


func destination_lines() -> Array:
	return _roads


func destination_shore() -> Array:
	return Array(landscape.shoreline())


func destination_bounds() -> Rect2:
	var shore := landscape.shoreline()
	var bounds := Rect2(shore[0], Vector2.ZERO)
	for point in shore:
		bounds = bounds.expand(point)
	return bounds


func district_at(point: Vector2) -> String:
	var nearest := 90.0 * 90.0
	var district := "Alder Vale Railway"
	for crossing in crossings.crossings:
		var origin: Vector3 = crossing.world_position
		var distance := point.distance_squared_to(Vector2(origin.x, origin.z))
		if distance < nearest:
			nearest = distance
			district = crossing.definition.label
	return district
