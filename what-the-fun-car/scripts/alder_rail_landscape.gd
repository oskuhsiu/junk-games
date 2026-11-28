extends Node3D

const Stock = preload("res://scripts/alder_rail_stock.gd")
const Water = preload("res://scripts/course_water.gdshader")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const CELL_SIZE := 96.0
const CREAM := Color("fff0cc")
const INK := Color("203d43")
const TEAL := Color("3f7771")
const CORAL := Color("bc624e")
const OCHRE := Color("dbaf60")
const WOOD := Color("796451")
const LEAF := Color("517b59")
const STEEL := Color("b1bbb5")
const GAUGE_HALF := 0.7575

var _queue_frames: Dictionary[String, Transform3D] = {}
var _orchard_platform: Transform3D
var _cells: Dictionary = {}
var _primitives: Dictionary = {}
var _points: Array[Node3D] = []
var _blades: Array[Array] = []
var _paddles: Array[Node3D] = []
var _point_labels: Array[Label3D] = []
var _active := -2
var _selection: Array[bool] = []
var _network: RefCounted
var _material: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _sail_pivot: Node3D


func build(network: RefCounted) -> void:
	_network = network
	_rng.seed = 76493
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.86
	_ground()
	_tracks(network)
	_diamonds(network)
	_station(network.curves[0])
	_service_stations(network)
	_orchard()
	_brickworks()
	_harbour()
	_marsh()
	_landscape()
	_farm_details()
	_flush()
	_build_points(network)
	update_points(network, -1)
	set_active(false)


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY, detail := false) -> void:
	if not _primitives.has(kind):
		var primitive: PrimitiveMesh
		if kind == 0:
			primitive = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 8
			cylinder.rings = 0
			cylinder.top_radius = 0.0 if kind == 2 else 0.5
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			primitive = cylinder
		_primitives[kind] = primitive.get_mesh_arrays()
	_append(_primitives[kind], Transform3D(orientation * Basis.from_scale(size), center), tint, detail)


func _append(source: Array, transform: Transform3D, tint: Color, detail: bool) -> void:
	var key := Vector3i(floori(transform.origin.x / CELL_SIZE), floori(transform.origin.z / CELL_SIZE), int(detail))
	if not _cells.has(key):
		_cells[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var cell: Dictionary = _cells[key]
	var vertices: PackedVector3Array = cell.v
	var normals: PackedVector3Array = cell.n
	var colors: PackedColorArray = cell.c
	var indices: PackedInt32Array = cell.i
	var offset := vertices.size()
	var origin := Vector3((key.x + 0.5) * CELL_SIZE, 0, (key.y + 0.5) * CELL_SIZE)
	var normal_basis := transform.basis.inverse().transposed()
	var input_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var input_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var input_colors: PackedColorArray = source[Mesh.ARRAY_COLOR] if source[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	for index in input_vertices.size():
		vertices.append(transform * input_vertices[index] - origin)
		normals.append((normal_basis * input_normals[index]).normalized())
		colors.append(tint if input_colors.is_empty() else input_colors[index] * tint)
	var input_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for index in input_indices:
		indices.append(offset + index)
	cell.v = vertices
	cell.n = normals
	cell.c = colors
	cell.i = indices


func _flush() -> void:
	for key: Vector3i in _cells:
		var cell: Dictionary = _cells[key]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cell.v
		arrays[Mesh.ARRAY_NORMAL] = cell.n
		arrays[Mesh.ARRAY_COLOR] = cell.c
		arrays[Mesh.ARRAY_INDEX] = cell.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance := MeshInstance3D.new()
		instance.name = "RailDetail_%d_%d" % [key.x, key.y] if key.z == 1 else "RailLandscape_%d_%d" % [key.x, key.y]
		instance.position = Vector3((key.x + 0.5) * CELL_SIZE, 0, (key.y + 0.5) * CELL_SIZE)
		instance.mesh = mesh
		instance.material_override = _material
		if key.z == 1:
			instance.visibility_range_end = 165.0
			instance.visibility_range_end_margin = 18.0
		add_child(instance)
	_cells.clear()
	_primitives.clear()


func _beam(tint: Color, start: Vector3, finish: Vector3, width: float, depth: float, detail := false) -> void:
	var direction := finish - start
	_part(0, tint, (start + finish) * 0.5, Vector3(width, depth, direction.length()), Basis(Quaternion(Vector3.BACK, direction.normalized())), detail)


func _ground() -> void:
	var ocean := ShaderMaterial.new()
	ocean.shader = Water
	var sea := MeshInstance3D.new()
	sea.name = "AlderSound"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 2100)
	sea.mesh = plane
	sea.material_override = ocean
	sea.position.y = -1.45
	add_child(sea)
	var outline := PackedVector2Array([
		Vector2(-438, -166), Vector2(-388, -210), Vector2(-218, -221), Vector2(-84, -200),
		Vector2(59, -209), Vector2(229, -220), Vector2(389, -201), Vector2(438, -132),
		Vector2(445, 18), Vector2(428, 174), Vector2(341, 239), Vector2(143, 248),
		Vector2(-39, 237), Vector2(-228, 246), Vector2(-385, 225), Vector2(-445, 132)
	])
	_landform(outline, Vector3.ZERO, Vector2(1.025, -2.6), Vector2(1.0, -0.08), Color("d2c29b"), Color("9ead7e"), false)
	_landform(outline, Vector3.ZERO, Vector2(1.045, -3.7), Vector2(1.025, -2.6), Color("647c75"), Color("bcb18d"))
	_field_ground(outline)


func _landform(outline: PackedVector2Array, center: Vector3, lower: Vector2, upper: Vector2, side: Color, top: Color, cap := true) -> void:
	var source: Array = []
	source.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for index in outline.size():
		var a := Vector3(outline[index].x * lower.x, lower.y, outline[index].y * lower.x)
		var b := Vector3(outline[(index + 1) % outline.size()].x * lower.x, lower.y, outline[(index + 1) % outline.size()].y * lower.x)
		var c := Vector3(outline[(index + 1) % outline.size()].x * upper.x, upper.y, outline[(index + 1) % outline.size()].y * upper.x)
		var d := Vector3(outline[index].x * upper.x, upper.y, outline[index].y * upper.x)
		var normal := (d - a).cross(b - a).normalized()
		var offset := vertices.size()
		vertices.append_array(PackedVector3Array([a, d, c, b]))
		normals.append_array(PackedVector3Array([normal, normal, normal, normal]))
		indices.append_array(PackedInt32Array([offset, offset + 2, offset + 1, offset, offset + 3, offset + 2]))
	source[Mesh.ARRAY_VERTEX] = vertices
	source[Mesh.ARRAY_NORMAL] = normals
	source[Mesh.ARRAY_INDEX] = indices
	_append(source, Transform3D(Basis.IDENTITY, center), side, false)
	if not cap:
		return
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	indices = PackedInt32Array()
	var polygon := PackedVector2Array()
	for point in outline:
		polygon.append(point * upper.x)
		vertices.append(Vector3(point.x * upper.x, upper.y, point.y * upper.x))
		normals.append(Vector3.UP)
	var triangulation := Geometry2D.triangulate_polygon(polygon)
	for index in range(0, triangulation.size(), 3):
		indices.append_array(PackedInt32Array([triangulation[index], triangulation[index + 1], triangulation[index + 2]]))
	source[Mesh.ARRAY_VERTEX] = vertices
	source[Mesh.ARRAY_NORMAL] = normals
	source[Mesh.ARRAY_INDEX] = indices
	_append(source, Transform3D(Basis.IDENTITY, center), top, false)


func _field_ground(outline: PackedVector2Array) -> void:
	var parcels := [
		[PackedVector2Array([Vector2(-206, 165), Vector2(-67, 120), Vector2(122, 166), Vector2(178, 239), Vector2(-202, 237)]), Color("c0b579")],
		[PackedVector2Array([Vector2(-146, 83), Vector2(-36, 21), Vector2(77, 58), Vector2(103, 129), Vector2(-22, 149)]), Color("85986c")],
		[PackedVector2Array([Vector2(174, -140), Vector2(341, -164), Vector2(409, -85), Vector2(390, 127), Vector2(252, 141), Vector2(215, 24)]), Color("b3b77d")],
		[PackedVector2Array([Vector2(-401, -128), Vector2(-272, -171), Vector2(-167, -112), Vector2(-189, -42), Vector2(-324, -32)]), Color("829a7b")],
		[PackedVector2Array([Vector2(-122, -171), Vector2(30, -186), Vector2(173, -137), Vector2(117, -77), Vector2(-30, -93)]), Color("a5b68d")],
		[PackedVector2Array([Vector2(-72, -40), Vector2(103, -54), Vector2(142, 38), Vector2(9, 54), Vector2(-82, 11)]), Color("b4ac7f")]
	]
	for x in range(-450, 450, 18):
		for z in range(-234, 252, 18):
			var tile := PackedVector2Array([Vector2(x,z), Vector2(x + 18,z), Vector2(x + 18,z + 18), Vector2(x,z + 18)])
			for polygon: PackedVector2Array in Geometry2D.intersect_polygons(outline, tile):
				var vertices := PackedVector3Array()
				var normals := PackedVector3Array()
				var colors := PackedColorArray()
				for point in polygon:
					var color := Color("9ead7e")
					for parcel: Array in parcels:
						if Geometry2D.is_point_in_polygon(point, parcel[0]):
							color = parcel[1]
					var shore_distance := 10000.0
					for edge in outline.size():
						shore_distance = minf(shore_distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, outline[edge], outline[(edge + 1) % outline.size()])))
					color = Color("d5c59e").lerp(color, smoothstep(5.0, 18.0, shore_distance))
					vertices.append(Vector3(point.x, -0.08, point.y))
					normals.append(Vector3.UP)
					colors.append(color)
				var arrays: Array = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_NORMAL] = normals
				arrays[Mesh.ARRAY_COLOR] = colors
				arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(polygon)
				_append(arrays, Transform3D.IDENTITY, Color.WHITE, false)


func set_active(active: bool) -> void:
	set_process(active)


func _process(delta: float) -> void:
	_sail_pivot.rotate_z(delta * 0.16)


func _frame(curve: Curve3D, distance: float) -> Transform3D:
	var length := curve.get_baked_length()
	var position := curve.sample_baked(clampf(distance, 0, length), true)
	var ahead := curve.sample_baked(clampf(distance + 0.5, 0, length), true)
	var behind := curve.sample_baked(clampf(distance - 0.5, 0, length), true)
	return Transform3D(Basis.looking_at((ahead - behind).normalized()), position)


func _tracks(network: RefCounted) -> void:
	var sleeper_positions: Dictionary = {}
	for edge in network.curves.size():
		var curve: Curve3D = network.curves[edge]
		var length := curve.get_baked_length()
		var count := ceili(length / 2.5)
		for step in count:
			var a := _frame(curve, float(step) * length / count)
			var b := _frame(curve, float(step + 1) * length / count)
			_beam(Color("9b9d88"), a.origin + Vector3.DOWN * 0.22, b.origin + Vector3.DOWN * 0.22, 3.4, 0.17)
			for side: float in [-1.0, 1.0]:
				var from := a.origin + a.basis.x * GAUGE_HALF * side
				var to := b.origin + b.basis.x * GAUGE_HALF * side
				_beam(INK, from + Vector3.DOWN * 0.09, to + Vector3.DOWN * 0.09, 0.14, 0.11)
				_beam(STEEL, from + Vector3.DOWN * 0.025, to + Vector3.DOWN * 0.025, 0.08, 0.05)
		for step in ceili(length / 0.84):
			var pose := _frame(curve, step * 0.84)
			var key := Vector2i(roundi(pose.origin.x * 2.0), roundi(pose.origin.z * 2.0))
			if sleeper_positions.has(key):
				continue
			sleeper_positions[key] = true
			_part(0, WOOD, pose.origin + Vector3.DOWN * 0.185, Vector3(2.62, 0.14, 0.22), pose.basis, true)
		for step in range(1, floori(length / 90.0)):
			var pose := _frame(curve, step * 90.0)
			_part(0, CREAM, pose * Vector3(3.0, 0.29, 0), Vector3(0.18, 1.2, 0.18), pose.basis, true)
			_part(0, INK, pose * Vector3(3.0, 0.80, 0), Vector3(0.22, 0.18, 0.22), pose.basis, true)


func _diamonds(network: RefCounted) -> void:
	var first: Curve3D = network.curves[2]
	var second: Curve3D = network.curves[5]
	var previous := Vector3.INF
	for metre in ceili(first.get_baked_length()):
		var frame := _frame(first, float(metre))
		var other := second.get_closest_point(frame.origin)
		if frame.origin.distance_to(other) > 0.65 or frame.origin.distance_to(previous) < 30.0:
			continue
		previous = frame.origin
		_part(0, WOOD, frame.origin + Vector3.DOWN * 0.16, Vector3(5.5, 0.12, 7.5), frame.basis, true)
		var second_frame := _frame(second, second.get_closest_offset(other))
		for path_frame: Transform3D in [frame, second_frame]:
			for side: float in [-1.0, 1.0]:
				var center := path_frame.origin + path_frame.basis.x * side * 0.51 + Vector3.DOWN * 0.035
				_beam(STEEL, center + path_frame.basis.z * 2.2, center - path_frame.basis.z * 2.2, 0.07, 0.05, true)


func _station(curve: Curve3D) -> void:
	var pose := _frame(curve, curve.get_baked_length() - 62.0)
	var origin := pose * Vector3(7.0, -0.32, 0)
	_part(0, Color("b6ab8e"), origin + Vector3.UP * 0.31, Vector3(9.0, 0.62, 54.0), pose.basis)
	_part(0, CREAM, origin + pose.basis.x * -4.24 + Vector3.UP * 0.65, Vector3(0.40, 0.09, 54.0), pose.basis)
	var canopy := origin + pose.basis.x * 2.55
	for distance: float in [-20.0, -6.0, 8.0, 20.0]:
		_part(1, TEAL, canopy + pose.basis.z * distance + Vector3.UP * 2.6, Vector3(0.22, 4.0, 0.22))
	_part(0, TEAL, canopy + Vector3.UP * 4.72, Vector3(3.5, 0.28, 47.0), pose.basis)
	_part(0, CREAM, canopy + Vector3.UP * 4.47, Vector3(3.5, 0.12, 47.0), pose.basis)
	var house := origin + pose.basis.x * 5.8 + pose.basis.z * 7.0
	_building(house, Vector3(9.0, 5.0, 14.0), CREAM, CORAL, pose.basis)
	for distance: float in [-17.0, 15.0]:
		_part(0, WOOD, origin + pose.basis.z * distance + pose.basis.x * 1.5 + Vector3.UP * 1.05, Vector3(1.4, 0.16, 3.3), pose.basis, true)
		for end: float in [-1.2, 1.2]:
			_part(0, INK, origin + pose.basis.z * (distance + end) + pose.basis.x * 1.5 + Vector3.UP * 0.85, Vector3(0.15, 0.6, 0.15), pose.basis, true)
	var tower := house + pose.basis.z * 21.0
	for side: float in [-1.0, 1.0]:
		for back: float in [-1.0, 1.0]:
			_part(0, INK, tower + Vector3(side * 2.1, 3.4, back * 2.1), Vector3(0.26, 6.8, 0.26))
	_part(1, TEAL, tower + Vector3.UP * 8.1, Vector3(6.1, 3.0, 6.1))
	_part(2, INK, tower + Vector3.UP * 10.2, Vector3(6.5, 1.3, 6.5))


func _service_stations(network: RefCounted) -> void:
	var boarding_paint := StandardMaterial3D.new()
	boarding_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	boarding_paint.albedo_color = OCHRE
	var boarding_line := PlaneMesh.new()
	boarding_line.size = Vector2(2.56, 0.32)
	boarding_line.material = boarding_paint
	for station in network.stations:
		var stop: Transform3D = network.edge_frame(station.edge, station.stop_m)
		if station.id != "alder":
			var platform := stop * Vector3(5.35, -0.01, 0)
			_part(0, Color("b6ab8e"), platform, Vector3(5.3, 0.62, 36.0), stop.basis)
			_part(0, CREAM, stop * Vector3(2.9, 0.345, 0), Vector3(0.4, 0.05, 36.0), stop.basis)
			for along: float in [-13.0, 13.0]:
				_part(0, TEAL, stop * Vector3(7.3, 1.15, along), Vector3(0.14, 2.3, 0.14), stop.basis)
			if station.id == "orchard":
				_orchard_platform = stop
		_sign(station.label.to_upper(), stop * Vector3(6.2, 2.35, -10.0), Vector2(4.1, 0.8), stop.basis)
		var line: Transform3D = network.edge_frame(station.edge, station.stop_m + network.FRONT_EXTENT)
		var line_center := line * Vector3(5.0, 0.312, 0)
		line_center.y = 0.632
		_part(0, Color.WHITE, line_center, Vector3(3.6, 0.024, 0.27), line.basis)
		var queue: Transform3D = network.edge_frame(station.edge, station.stop_m + Stock.COACH_OFFSET - Stock.SERVICE_DOOR_SILL.z)
		_queue_frames[station.id] = Transform3D(queue.basis, queue * Vector3(3.25, 0.30, 0))
		var queue_center := _queue_frames[station.id] * Vector3(1.25, 0.012, 0)
		_part(0, INK, queue_center, Vector3(2.8, 0.024, 0.44), queue.basis)
		var stripe := MeshInstance3D.new()
		stripe.mesh = boarding_line
		stripe.transform = Transform3D(queue.basis, queue_center + Vector3.UP * 0.016)
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stripe)


func queue_mouth(station_id: String) -> Vector3:
	return global_transform * _queue_frames[station_id].origin


func queue_direction(station_id: String) -> Vector3:
	return (global_basis * _queue_frames[station_id].basis.x).normalized()


func _building(origin: Vector3, size: Vector3, tint: Color, roof: Color, orientation := Basis.IDENTITY) -> void:
	_part(0, tint, origin + Vector3.UP * size.y * 0.5, size, orientation)
	for side: float in [-1.0, 1.0]:
		var roof_basis := orientation * Basis(Vector3.FORWARD, side * 0.34)
		_part(0, roof, origin + orientation * Vector3(side * size.x * 0.25, size.y + size.x * 0.085, 0), Vector3(size.x * 0.56, 0.3, size.z + 0.8), roof_basis)
		for along: float in [-0.32, 0.0, 0.32]:
			_part(0, INK, origin + orientation * Vector3(side * (size.x * 0.5 + 0.03), size.y * 0.58, size.z * along), Vector3(0.08, size.y * 0.35, size.z * 0.15), orientation, true)


func _tree(origin: Vector3, height: float, fruit := false) -> void:
	_part(1, WOOD, origin + Vector3.UP * height * 0.25, Vector3(0.4, height * 0.5, 0.4))
	_part(1, LEAF, origin + Vector3.UP * height * 0.70, Vector3(height * 0.8, height * 0.68, height * 0.8))
	_part(2, Color("769258"), origin + Vector3.UP * height * 1.04, Vector3(height * 0.68, height * 0.4, height * 0.68))
	if fruit:
		for side: float in [-1.0, 1.0]:
			_part(1, OCHRE, origin + Vector3(side * height * 0.28, height * 0.69, height * 0.2), Vector3(0.35, 0.38, 0.35), Basis.IDENTITY, true)


func _orchard() -> void:
	for row in range(5):
		for column in range(12):
			var origin := Vector3(-124.0 + column * 18.0, 0, 181.0 + row * 10.0)
			_tree(origin, 5.0 + float((row + column) % 3) * 0.5, true)
	_building(Vector3(145, 0, 205), Vector3(23, 8, 17), CORAL, INK)
	_sign("ALDER ORCHARDS", Vector3(145, 5, 196.3), Vector2(13, 1.65), Basis.IDENTITY)
	var mill := Vector3(-167, 0, 199)
	_part(1, CREAM, mill + Vector3.UP * 7.0, Vector3(7.0, 14.0, 7.0))
	_part(2, CORAL, mill + Vector3.UP * 15.5, Vector3(8.1, 3.0, 8.1))
	_part(1, INK, mill + Vector3(0, 11, -3.8), Vector3(0.4, 1.2, 0.4), Basis(Vector3.RIGHT, PI * 0.5))
	_sail_pivot = Node3D.new()
	_sail_pivot.name = "OrchardWindmillSails"
	_sail_pivot.position = mill + Vector3(0, 11, -4.3)
	add_child(_sail_pivot)
	var sail_surface := SurfaceTool.new()
	sail_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in range(4):
		var angle := TAU * blade / 4.0 + 0.28
		var basis := Basis(Vector3.BACK, angle)
		for frame in [false, true]:
			var box := BoxMesh.new()
			box.size = Vector3(0.35, 9.2, 0.28) if frame else Vector3(1.3, 7.0, 0.15)
			var source := box.get_mesh_arrays()
			var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
			var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
			var offset := basis * Vector3(0 if frame else 0.6, 4.3, 0)
			for index: int in source[Mesh.ARRAY_INDEX]:
				sail_surface.set_color(INK if frame else OCHRE)
				sail_surface.set_normal(basis * source_normals[index])
				sail_surface.add_vertex(basis * source_vertices[index] + offset)
	var sails := MeshInstance3D.new()
	sails.mesh = sail_surface.commit()
	sails.material_override = _material
	_sail_pivot.add_child(sails)
	for x: float in [-192.0, -174.0, 188.0]:
		_part(1, OCHRE, Vector3(x, 1.25, 176), Vector3(3.8, 2.5, 3.8), Basis(Vector3.RIGHT, PI * 0.5))


func _brickworks() -> void:
	var origin := Vector3(60, 0, 0)
	_part(0, Color("b6ad88"), origin + Vector3.DOWN * 0.015, Vector3(82, 0.10, 52))
	_building(origin + Vector3(5, 0, 5), Vector3(30, 10, 19), CORAL, Color("754f43"))
	_building(origin + Vector3(-23, 0, 6), Vector3(14, 6.0, 19), OCHRE, INK)
	for chimney in range(3):
		var point := origin + Vector3(-16 + chimney * 17, 0, -14)
		var height := 22.0 + chimney * 5.0
		_part(1, CORAL, point + Vector3.UP * height * 0.5, Vector3(3.6, height, 3.6))
		for collar: float in [0.18, 0.77, 0.96]:
			_part(1, OCHRE, point + Vector3.UP * height * collar, Vector3(4.0, 0.42, 4.0))
	for row in range(3):
		for column in range(5):
			_part(0, CORAL if column % 2 == 0 else OCHRE, origin + Vector3(-30 + column * 8, 1.2, 25 + row * 4), Vector3(5, 2.4, 2.8))
	_sign("ALDER BRICK & TILE", origin + Vector3(4, 7, 14.7), Vector2(24, 2), Basis.IDENTITY)


func _harbour() -> void:
	var beacon := Vector3(194, -0.08, -209)
	_part(1, Color("a8a087"), beacon + Vector3.DOWN * 1.0, Vector3(34, 3.0, 28))
	for section in range(5):
		_part(1, CREAM if section % 2 == 0 else CORAL, beacon + Vector3.UP * (2.0 + section * 4.0), Vector3(6.0, 4.0, 6.0))
	_part(1, INK, beacon + Vector3.UP * 20.4, Vector3(8.0, 0.6, 8.0))
	_part(1, OCHRE, beacon + Vector3.UP * 22.0, Vector3(5.2, 2.5, 5.2))
	_part(2, INK, beacon + Vector3.UP * 24.3, Vector3(7.1, 2.2, 7.1))
	for side: float in [-1.0, 1.0]:
		_part(0, INK, beacon + Vector3(side * 2.55, 22.0, 0), Vector3(0.18, 2.5, 5.2))
	var wharf := Vector3(-58, -0.24, -212)
	_part(0, WOOD, wharf, Vector3(78, 0.5, 20))
	for index in range(9):
		var x := wharf.x - 36 + index * 9
		_part(1, INK, Vector3(x, -1.1, -220), Vector3(0.65, 4, 0.65))
		_part(1, CREAM, Vector3(x, 0.65, -220), Vector3(0.8, 0.4, 0.8))
	_building(Vector3(-58, 0, -192), Vector3(26, 6, 10), TEAL, INK)
	_sign("NORTH QUAY", Vector3(-58, 3.7, -186.8), Vector2(17, 1.4), Basis.IDENTITY)
	for index in range(5):
		var origin := Vector3(-187 + index * 68.0, -0.9, -259 - (index % 2) * 31)
		_part(1, CREAM, origin, Vector3(4.7, 1.3, 13.5), Basis.IDENTITY)
		_part(0, TEAL if index % 2 == 0 else CORAL, origin + Vector3.UP * 1.05, Vector3(4.1, 0.9, 6.5))
		_beam(INK, origin + Vector3.UP * 1.2, origin + Vector3.UP * 13.4, 0.13, 0.13)
		_part(0, CREAM, origin + Vector3(1.55, 8, 0), Vector3(3.1, 9.5, 0.12), Basis(Vector3.UP, 0.38))


func _marsh() -> void:
	_part(1, Color("708e81"), Vector3(-228, 0.13, -1), Vector3(106, 0.05, 49))
	_part(1, Color("779f94"), Vector3(-229, 0.19, 0), Vector3(79, 0.04, 33))
	for index in range(85):
		var angle := TAU * index / 85.0
		var point := Vector3(-229 + cos(angle) * _rng.randf_range(40, 53), 0, sin(angle) * _rng.randf_range(18, 25))
		for stalk in range(3):
			var center := point + Vector3(stalk * 0.28, 0.6 + stalk * 0.15, 0)
			_part(0, Color("929967"), center, Vector3(0.07, 1.2 + stalk * 0.3, 0.07), Basis(Vector3.FORWARD, 0.12), true)
			_part(1, WOOD, center + Vector3.UP * (0.48 + stalk * 0.08), Vector3(0.14, 0.31, 0.14), Basis.IDENTITY, true)


func _landscape() -> void:
	for index in range(30):
		var point := Vector3(_rng.randf_range(-390, 390), 0, _rng.randf_range(-175, 207))
		if not _clearance(point, 15.0):
			continue
		if point.distance_to(Vector3(60, 0, 0)) < 65.0 or point.distance_to(Vector3(-229, 0, 0)) < 65.0:
			continue
		_tree(point, _rng.randf_range(6, 11))
	for index in range(9):
		var center := Vector3(-573 + index * 149.0, -2.6, 420 + sin(index * 1.7) * 80)
		var outline := PackedVector2Array()
		for corner in range(9):
			var angle := TAU * corner / 9.0
			outline.append(Vector2(cos(angle) * _rng.randf_range(65, 110), sin(angle) * _rng.randf_range(60, 90)))
		if index % 3 == 0:
			_ridge(center, 140.0, 82.0, 56.0 + index * 4.0)
		else:
			_landform(outline, center, Vector2(1, 0), Vector2(0.25 + index * 0.015, _rng.randf_range(35, 63)), Color("788e7b"), Color("8fa084"))
	for index in range(6):
		var center := Vector3(-400 + index * 173.0, -1.5, -451 - index % 3 * 47)
		var outline := PackedVector2Array([Vector2(-43, 0), Vector2(-17, -30), Vector2(26, -28), Vector2(47, 10), Vector2(9, 32)])
		_landform(outline, center, Vector2(1, 0), Vector2(0.50, 16 + index * 3), Color("8d9d8c"), Color("a2ad90"))


func _ridge(center: Vector3, width: float, depth: float, height: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step in range(5):
		var x := width * (step / 4.0 - 0.5)
		var peak := [0.0, 0.59, 1.0, 0.68, 0.0][step] as float
		rows.append(PackedVector3Array([Vector3(x,0,-depth * 0.5), Vector3(x,peak * height,sin(step * 2.0) * depth * 0.16), Vector3(x,0,depth * 0.5)]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for x in range(4):
		for z in range(2):
			for corners: Array in [[rows[x][z], rows[x + 1][z], rows[x + 1][z + 1]], [rows[x][z], rows[x + 1][z + 1], rows[x][z + 1]]]:
				var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
				for corner: Vector3 in corners:
					indices.append(vertices.size())
					vertices.append(corner)
					normals.append(normal)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_append(arrays, Transform3D(Basis.IDENTITY, center), Color("7e947e"), false)


func _farm_details() -> void:
	for strip in range(8):
		var z := 164.0 + strip * 2.2
		for section in range(8):
			var point := Vector3(-111 + section * 12.0, 0, z)
			var footprint := PackedVector2Array()
			for corner: Vector3 in [Vector3(-5.8, 0, -0.325), Vector3(5.8, 0, -0.325), Vector3(5.8, 0, 0.325), Vector3(-5.8, 0, 0.325)]:
				var local := _orchard_platform.affine_inverse() * (point + corner)
				footprint.append(Vector2(local.x, local.z))
			var platform := PackedVector2Array([Vector2(2.7, -18), Vector2(8.0, -18), Vector2(8.0, 18), Vector2(2.7, 18)])
			if _clearance(point, 5.5) and Geometry2D.intersect_polygons(footprint, platform).is_empty():
				_part(0, Color("a1985e") if strip % 2 == 0 else Color("b4ab6c"), point + Vector3.UP * 0.04, Vector3(11.6, 0.24, 0.65), Basis.IDENTITY, true)
	for fence: Array in [[Vector3(-183,0,139), Vector3(-134,0,155)], [Vector3(126,0,167), Vector3(191,0,167)], [Vector3(-85,0,-178), Vector3(-4,0,-185)]]:
		var start: Vector3 = fence[0]
		var finish: Vector3 = fence[1]
		var count := ceili(start.distance_to(finish) / 4.5)
		for step in count:
			var a := start.lerp(finish, float(step) / count)
			var b := start.lerp(finish, float(step + 1) / count)
			if not _clearance(a, 6.0) or not _clearance(b, 6.0):
				continue
			_part(0, WOOD, a + Vector3.UP * 0.65, Vector3(0.19, 1.45, 0.19))
			for level: float in [0.52, 1.02]:
				_beam(Color("b5a581"), a + Vector3.UP * level, b + Vector3.UP * level, 0.13, 0.15)
	for beat: Vector3 in [Vector3(-203,0,119), Vector3(112,0,146), Vector3(-93,0,-127), Vector3(207,0,-133), Vector3(-282,0,55)]:
		for clump in range(8):
			var point := beat + Vector3(_rng.randf_range(-9,9),0,_rng.randf_range(-5,5))
			if not _clearance(point, 6.0):
				continue
			_part(1, Color("718b61"), point + Vector3.UP * 0.42, Vector3(2.3,0.95,1.7), Basis.IDENTITY, true)
			for flower in range(3):
				_part(1, CREAM if flower % 2 == 0 else OCHRE, point + Vector3(flower * 0.35 - 0.35,0.95,0.1), Vector3(0.15,0.08,0.15), Basis.IDENTITY, true)


func _clearance(point: Vector3, distance: float) -> bool:
	for curve: Curve3D in _network.curves:
		if curve.get_closest_point(point).distance_squared_to(point) < distance * distance:
			return false
	return true


func _sign(text: String, center: Vector3, size: Vector2, orientation: Basis) -> void:
	_part(0, INK, center, Vector3(size.x, size.y, 0.14), orientation)
	var label := Label3D.new()
	label.text = text
	label.font = SIGN_FONT
	label.font_size = 64
	label.pixel_size = minf(size.x / maxf(float(text.length()) * 35.0, 1.0), size.y / 75.0)
	label.modulate = CREAM
	label.outline_size = 0
	label.no_depth_test = false
	label.position = center + orientation.z * 0.09
	label.basis = orientation
	label.visibility_range_end = 180.0
	label.visibility_range_end_margin = 15.0
	add_child(label)


func _build_points(network: RefCounted) -> void:
	for index in range(4):
		var edges: Vector2i = network.branch_edges(index)
		var curve: Curve3D = network.curves[edges.x]
		var reverse := index == 1 or index == 3
		var frame := _frame(curve, curve.get_baked_length() if reverse else 0.0)
		if reverse:
			frame.basis = frame.basis.rotated(Vector3.UP, PI)
		var point := Node3D.new()
		point.name = "Turnout_%d" % index
		point.transform = frame
		add_child(point)
		_points.append(point)
		var blades: Array = []
		for side: float in [-1.0, 1.0]:
			var blade := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.09, 0.075, 9.0)
			blade.mesh = mesh
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("e2d19f")
			material.metallic = 0.45
			material.roughness = 0.34
			blade.material_override = material
			blade.position = Vector3(GAUGE_HALF * side, 0.025, -5.1)
			point.add_child(blade)
			blades.append(blade)
		_blades.append(blades)
		var pole := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.height = 3.7
		pole_mesh.top_radius = 0.10
		pole_mesh.bottom_radius = 0.12
		pole_mesh.radial_segments = 8
		pole.mesh = pole_mesh
		pole.position = Vector3(-3.15, 1.6, 5.5)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = INK
		pole.material_override = dark
		point.add_child(pole)
		var paddle := Node3D.new()
		paddle.position = Vector3(-3.15, 3.0, 5.5)
		point.add_child(paddle)
		_paddles.append(paddle)
		var panel := MeshInstance3D.new()
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(2.6, 1.2, 0.16)
		panel.mesh = panel_mesh
		var panel_material := StandardMaterial3D.new()
		panel_material.albedo_color = INK
		panel.material_override = panel_material
		paddle.add_child(panel)
		var label := Label3D.new()
		label.font = SIGN_FONT
		label.font_size = 56
		label.pixel_size = 0.011
		label.outline_size = 0
		label.position = Vector3(0, 0, 0.10)
		label.modulate = CREAM
		paddle.add_child(label)
		_point_labels.append(label)
	_selection = [false, false, false, false]
	_active = -2


func update_points(network: RefCounted, active_id: int) -> void:
	if _active == active_id and _selection == network.selected:
		return
	_active = active_id
	_selection.assign(network.selected)
	for index in range(4):
		var edges: Vector2i = network.branch_edges(index)
		var branch := edges.y if network.selected[index] else edges.x
		var curve: Curve3D = network.curves[branch]
		var reverse := index == 1 or index == 3
		var sample := _frame(curve, curve.get_baked_length() - 10.0 if reverse else 10.0)
		var target := _points[index].to_local(sample.origin)
		var direction := Vector3(target.x, 0, target.z).normalized()
		var basis := Basis.looking_at(direction)
		for side in range(2):
			var blade: MeshInstance3D = _blades[index][side]
			blade.basis = basis
			blade.position = direction * 5.1 + basis.x * GAUGE_HALF * (-1.0 if side == 0 else 1.0) + Vector3.UP * 0.025
		var label := _point_labels[index]
		label.text = "CUT" if network.selected[index] else ("ORCHARD" if index < 2 else "HARBOUR")
		label.modulate = OCHRE if index == active_id else CREAM
		_paddles[index].rotation.z = -0.15 if network.selected[index] else 0.0
