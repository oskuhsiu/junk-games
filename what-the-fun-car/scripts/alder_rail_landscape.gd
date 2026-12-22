extends Node3D

const Stock = preload("res://scripts/alder_rail_stock.gd")
const Road = preload("res://scripts/alder_rail_road.gd")
const Water = preload("res://scripts/course_water.gdshader")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const CELL_SIZE := 128.0
const LANDSCAPE_CELL_SIZE := 256.0
const CLEARANCE_CELL := 24.0
const PLATFORM_CENTER := 18.0
const PLATFORM_LENGTH := 56.0
const ALDER_PLATFORM_LENGTH := 60.0
const CREAM := Color("fff0cc")
const INK := Color("203d43")
const TEAL := Color("3f7771")
const CORAL := Color("bc624e")
const OCHRE := Color("dbaf60")
const WOOD := Color("796451")
const LEAF := Color("517b59")
const STEEL := Color("b1bbb5")
const GAUGE_HALF := 0.7575
const CAMERA_CELL_SIZE := 64.0
const CAMERA_MASK := 1 << 19
const METRO_WALL := Color("34494d")
const METRO_TILE := Color("c5d3ca")
const METRO_LINE := Color("25857c")

var _trench_polygons: Array[PackedVector2Array] = []
var camera_bounds := AABB()
var _camera_bodies: Dictionary[Vector2i, StaticBody3D] = {}
var _box_shapes: Dictionary[Vector3, BoxShape3D] = {}
var road: Road
var _metro_glow_batches: Dictionary = {}
var _stop_lines: Dictionary[String, MeshInstance3D] = {}
var _stop_line_extents := Vector2(-1, -1)
var _stop_line_reverse := false

var _queue_frames: Dictionary[String, Transform3D] = {}
var _shore: PackedVector2Array
var _cells: Dictionary = {}
var _primitives: Dictionary = {}
var _clearance_grid: Dictionary[Vector2i, Array] = {}
var _footprint_grid: Dictionary[Vector2i, Array] = {}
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
var _smoke_pivots: Array[Node3D] = []
var _animation_clock := 0.0


func build(network: RefCounted, road_mode := false) -> void:
	_network = network
	_rng.seed = 76493
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.86
	_build_clearance_grid()
	road = Road.new(network)
	var length := road.path.get_baked_length()
	var steps := ceili(length / 8.0)
	for step in range(steps):
		var frame := road.path.sample_baked_with_rotation((step + 0.5) * length / steps)
		_register_footprint(frame, Vector2.ZERO, Vector2(4.65, 4.2))
	_register_footprint(road.bridge, Vector2.ZERO, Vector2(70.0, 32.0))
	_register_footprint(road.tunnel, Vector2.ZERO, Vector2(49.0, Road.TUNNEL_HALF_LENGTH + 16.0))
	_build_trench_polygons()
	_ground(road_mode)
	_road_connector(road_mode)
	_road_bridge(road_mode)
	_road_tunnel(road_mode)
	_tracks(network)
	_diamonds(network)
	_service_stations(network)
	_metro_corridor()
	_metro_portal(network.PORTAL_IN, false)
	_metro_portal(network.PORTAL_OUT, true)
	_rail_overpasses()
	_river()
	_landscape()
	_flush()
	_flush_metro_lights()
	update_stop_lines(network, false)
	_build_points(network)
	update_points(network, -1)
	set_active(false)


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY, detail := false) -> void:
	var key := Vector2i(kind, tint.to_rgba32())
	if not _primitives.has(key):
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
		var arrays := primitive.get_mesh_arrays()
		var colors := PackedColorArray()
		colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colors.fill(tint)
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_primitives[key] = mesh
	_append_mesh(_primitives[key], Transform3D(orientation * Basis.from_scale(size), center), detail)


func _append(source: Array, transform: Transform3D, tint: Color, detail: bool) -> void:
	var colors := PackedColorArray()
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var input_colors: PackedColorArray = source[Mesh.ARRAY_COLOR] if source[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	for index in vertices.size():
		colors.append(tint if input_colors.is_empty() else input_colors[index] * tint)
	source[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source)
	_append_mesh(mesh, transform, detail)


func _append_mesh(mesh: ArrayMesh, transform: Transform3D, detail: bool) -> void:
	var span := CELL_SIZE if detail else LANDSCAPE_CELL_SIZE
	var key := Vector3i(floori(transform.origin.x / span), floori(transform.origin.z / span), int(detail))
	if not _cells.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cells[key] = surface
	var origin := Vector3((key.x + 0.5) * span, 0, (key.y + 0.5) * span)
	transform.origin -= origin
	_cells[key].append_from(mesh, 0, transform)


func _flush() -> void:
	for key: Vector3i in _cells:
		var instance := MeshInstance3D.new()
		instance.name = "RailDetail_%d_%d" % [key.x, key.y] if key.z == 1 else "RailLandscape_%d_%d" % [key.x, key.y]
		var span := CELL_SIZE if key.z == 1 else LANDSCAPE_CELL_SIZE
		instance.position = Vector3((key.x + 0.5) * span, 0, (key.y + 0.5) * span)
		instance.mesh = _cells[key].commit()
		instance.material_override = _material
		if key.z == 1:
			instance.visibility_range_end = 205.0
			instance.visibility_range_end_margin = 25.0
		add_child(instance)
	_cells.clear()
	_primitives.clear()
	for body in _camera_bodies.values():
		add_child(body)
	_camera_bodies.clear()
	_box_shapes.clear()


func _beam(tint: Color, start: Vector3, finish: Vector3, width: float, depth: float, detail := false) -> void:
	var direction := finish - start
	_part(0, tint, (start + finish) * 0.5, Vector3(width, depth, direction.length()), Basis(Quaternion(Vector3.BACK, direction.normalized())), detail)


func shoreline() -> PackedVector2Array:
	return _shore


func _ground(road_mode: bool) -> void:
	_shore = PackedVector2Array([
		Vector2(-1320, -260), Vector2(-1250, -540), Vector2(-1040, -670), Vector2(-840, -720),
		Vector2(-650, -650), Vector2(-420, -730), Vector2(-130, -690), Vector2(100, -760),
		Vector2(360, -680), Vector2(570, -730), Vector2(830, -670), Vector2(980, -580),
		Vector2(1210, -500), Vector2(1320, -230), Vector2(1270, 30), Vector2(1320, 210),
		Vector2(1200, 480), Vector2(1040, 670), Vector2(800, 710), Vector2(570, 650),
		Vector2(330, 750), Vector2(80, 690), Vector2(-170, 760), Vector2(-390, 680),
		Vector2(-620, 730), Vector2(-870, 670), Vector2(-1060, 610), Vector2(-1180, 430),
		Vector2(-1290, 260), Vector2(-1230, 80)
	])
	_landform(_shore, Vector3.ZERO, Vector2(1.025, -2.6), Vector2(1.0, -0.08), Color("d2c29b"), Color("9ead7e"), false)
	_landform(_shore, Vector3.ZERO, Vector2(1.045, -3.7), Vector2(1.025, -2.6), Color("647c75"), Color("bcb18d"), false)
	_ocean_ring()
	_field_ground(_shore, road_mode)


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


func _field_ground(outline: PackedVector2Array, road_mode: bool) -> void:
	var faces := PackedVector3Array()
	var cuts := _trench_polygons.duplicate()
	cuts.append(road.gully_cut)
	for x in range(-1344, 1344, 48):
		for z in range(-768, 768, 48):
			var tile := PackedVector2Array([Vector2(x, z), Vector2(x + 48, z), Vector2(x + 48, z + 48), Vector2(x, z + 48)])
			var inside := 0
			for corner in tile:
				inside += int(Geometry2D.is_point_in_polygon(corner, outline))
			var polygons: Array[PackedVector2Array] = []
			if inside == 4:
				polygons.append(tile)
			else:
				polygons = Geometry2D.intersect_polygons(outline, tile)
			for trench in cuts:
				var clipped: Array[PackedVector2Array] = []
				for polygon in polygons:
					clipped.append_array(Geometry2D.clip_polygons(polygon, trench))
				polygons = clipped
			for polygon in polygons:
				var vertices := PackedVector3Array()
				var normals := PackedVector3Array()
				var colors := PackedColorArray()
				for point in polygon:
					var color := _ground_color(point)
					if inside < 4:
						var shore_distance := INF
						for edge in outline.size():
							shore_distance = minf(shore_distance, point.distance_to(Geometry2D.get_closest_point_to_segment(point, outline[edge], outline[(edge + 1) % outline.size()])))
						color = Color("d5c59e").lerp(color, smoothstep(8.0, 25.0, shore_distance))
					vertices.append(Vector3(point.x - x - 24, -0.08, point.y - z - 24))
					normals.append(Vector3.UP)
					colors.append(color)
				var arrays: Array = []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_NORMAL] = normals
				arrays[Mesh.ARRAY_COLOR] = colors
				var indices := Geometry2D.triangulate_polygon(polygon)
				arrays[Mesh.ARRAY_INDEX] = indices
				var origin := Vector3(x + 24, 0, z + 24)
				_append(arrays, Transform3D(Basis.IDENTITY, origin), Color.WHITE, false)
				if road_mode:
					for index in indices:
						faces.append(vertices[index] + origin)
	if road_mode:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var ground := StaticBody3D.new()
		ground.name = "ValeGround"
		ground.add_to_group(&"driving_terrain")
		ground.add_child(collider)
		add_child(ground)


func _ground_color(point: Vector2) -> Color:
	var color := Color("91a67c")
	if point.x < -860.0:
		color = Color("b7b798")
	elif point.y > 320.0:
		if point.x > 240.0 and point.x < 840.0:
			color = Color("c7b96f")
		elif point.x > -840.0 and point.x < -240.0:
			color = Color("93ad72")
		elif absf(point.x) <= 240.0:
			color = Color("b5b68d")
	elif point.y < -280.0:
		color = Color("668579") if point.x < -240.0 else Color("536f61")
	elif point.x > 540.0 and point.x < 920.0 and absf(point.y) < 220.0:
		color = Color("bc9d71")
	elif point.x < -540.0 and point.x > -860.0 and absf(point.y) < 220.0:
		color = Color("899b79")
	elif absf(point.x) < 220.0 and point.y < -70.0:
		color = Color("a99b7b")
	elif point.y > -80.0 and point.y < 220.0:
		color = Color("9cb48a")
	var variation := sin(point.x * 0.025) * cos(point.y * 0.033) * 0.025
	return color.lightened(variation)


func _road_connector(road_mode: bool) -> void:
	var asphalt := SurfaceTool.new()
	asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := road.path.get_baked_points()
	var previous := Transform3D(Basis.looking_at(road.path.get_point_out(0)), points[0])
	var previous_edges := road.start_edges
	for index in range(1, points.size()):
		var direction := points[mini(index + 1, points.size() - 1)] - points[index - 1]
		if index == points.size() - 1:
			direction = -road.path.get_point_in(road.path.point_count - 1)
		var next := Transform3D(Basis.looking_at(direction), points[index])
		var next_edges := PackedVector3Array([next.origin - next.basis.x * Road.ROAD_HALF_WIDTH, next.origin + next.basis.x * Road.ROAD_HALF_WIDTH])
		if index == points.size() - 1:
			next_edges = road.end_edges
		_road_quad(asphalt, Color("62686a"), previous_edges[0], previous_edges[1], next_edges[1], next_edges[0])
		for edge: float in [-3.45, 3.45]:
			_road_strip(paint, CREAM.darkened(0.08), previous, next, edge, 0.10, 0.015)
		previous = next
		previous_edges = next_edges
	for metre in range(8, floori(road.path.get_baked_length()) - 5, 8):
		var start := road.path.sample_baked_with_rotation(metre - 1.4, false, false)
		var end := road.path.sample_baked_with_rotation(metre + 1.4, false, false)
		_road_strip(paint, CREAM, start, end, 0.0, 0.15, 0.015)
	var deck := _road_mesh("OrchardConnector", asphalt)
	if road_mode:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(deck.mesh.get_faces() + road.crossing_faces)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.name = "RoadDeck"
		body.add_to_group(&"driving_terrain")
		body.add_child(collider)
		deck.add_child(body)
	_road_mesh("OrchardConnectorPaint", paint)


func _road_strip(surface: SurfaceTool, tint: Color, start: Transform3D, finish: Transform3D, shift: float, width: float, height: float) -> void:
	var left := Vector3(shift - width * 0.5, height, 0.0)
	var right := Vector3(shift + width * 0.5, height, 0.0)
	_road_quad(surface, tint, start * left, start * right, finish * right, finish * left)


func _road_bridge(road_mode: bool) -> void:
	var frame := road.bridge
	var half := Road.BRIDGE_HALF_LENGTH
	var banks := SurfaceTool.new()
	banks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Road.GULLY_EDGE.size():
		var a: Vector2 = Road.GULLY_EDGE[index]
		var b: Vector2 = Road.GULLY_EDGE[(index + 1) % Road.GULLY_EDGE.size()]
		var a_lip := frame * Vector3(a.x, -Road.HEIGHT - 0.08, a.y)
		var b_lip := frame * Vector3(b.x, -Road.HEIGHT - 0.08, b.y)
		var a_bank := frame * Vector3(a.x * 0.99, -1.4, a.y * 0.89)
		var b_bank := frame * Vector3(b.x * 0.99, -1.4, b.y * 0.89)
		var a_bottom := frame * Vector3(a.x * 0.97, -8.2, a.y * 0.34)
		var b_bottom := frame * Vector3(b.x * 0.97, -8.2, b.y * 0.34)
		_road_quad(banks, Color("83916a").lightened(float(index % 3) * 0.025), a_lip, a_bank, b_bank, b_lip)
		_road_quad(banks, Color("a49374").darkened(float(index % 4) * 0.035), a_bank, a_bottom, b_bottom, b_bank)
		if a.x != b.x:
			_road_quad(banks, Color("798783"), a_bottom, frame * Vector3(a.x * 0.97, -8.2, 0), frame * Vector3(b.x * 0.97, -8.2, 0), b_bottom)
	_road_mesh("OrchardGully", banks, road_mode)
	_part(0, Color("4f7f87"), frame * Vector3(0, -8.14, 0), Vector3(132.0, 0.05, 6.8), frame.basis)
	_part(0, Color("b9b5a4"), frame * Vector3(0, -0.47, 0), Vector3(8.8, 0.86, half * 2.0), frame.basis)
	for along: float in [-half + 1.0, half - 1.0, -7.8, 7.8]:
		_part(0, Color("9b9990"), frame * Vector3(0, -4.54, along), Vector3(6.2, 7.8, 1.95), frame.basis)
		_part(0, Color("bfc0b0"), frame * Vector3(0, -1.16, along), Vector3(8.0, 0.76, 2.4), frame.basis)
	for side: float in [-1.0, 1.0]:
		_part(0, Color("9e4f3c"), frame * Vector3(side * 4.12, -0.71, 0), Vector3(0.44, 1.16, half * 2.0), frame.basis)
		var rail := frame * Vector3(side * 4.12, 0.97, 0.0)
		_part(0, Color("b6bdb0"), rail, Vector3(0.23, 0.14, half * 2.0), frame.basis)
		_part(0, Color("8b9b93"), rail - Vector3.UP * 0.42, Vector3(0.16, 0.13, half * 2.0), frame.basis)
		if road_mode:
			_collision_box(frame * Vector3(side * 4.12, 0.48, 0.0), Vector3(0.22, 1.0, half * 2.0), frame.basis, 1)
		for along in range(-floori(half) + 1, floori(half), 3):
			_part(0, Color("637975"), frame * Vector3(side * 4.12, 0.42, along), Vector3(0.19, 1.04, 0.20), frame.basis)
		for along: float in [-half, half]:
			_part(0, CREAM, frame * Vector3(side * 4.15, 0.55, along), Vector3(0.46, 1.22, 0.44), frame.basis)
			_part(0, INK, frame * Vector3(side * 4.15, 0.85, along), Vector3(0.48, 0.24, 0.46), frame.basis)
			if side * along > 0.0:
				var facing := frame.basis if along > 0.0 else frame.basis.rotated(Vector3.UP, PI)
				_sign("Orchard Gully Bridge", frame * Vector3(side * 6.0, 1.35, along + signf(along) * 3.0), Vector2(4.2, 0.9), facing)


func _road_tunnel(road_mode: bool) -> void:
	var frame := road.tunnel
	var half := Road.TUNNEL_HALF_LENGTH
	var hill := SurfaceTool.new()
	hill.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mountain: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-42, -0.22, 13), Vector3(-23, 1.1, 7), Vector3(-12, 4.6, 3), Vector3(-7, 10.3, 0), Vector3(0, 12.7, 0), Vector3(8, 10.8, 0), Vector3(16, 5.1, 3), Vector3(30, 0.8, 11), Vector3(45, -0.22, 14)]),
		PackedVector3Array([Vector3(-47, -0.22, 0), Vector3(-30, 5.9, 0), Vector3(-18, 12.0, 4), Vector3(-9, 18.9, 3), Vector3(1, 24.3, 2), Vector3(12, 20.8, 0), Vector3(20, 14.2, -4), Vector3(37, 4.6, -1), Vector3(49, -0.22, 0)]),
		PackedVector3Array([Vector3(-44, -0.22, 0), Vector3(-34, 4.1, 1), Vector3(-22, 11.8, 0), Vector3(-12, 17.2, -3), Vector3(2, 26.0, -2), Vector3(12, 23.1, -1), Vector3(24, 12.8, 1), Vector3(34, 5.0, 3), Vector3(47, -0.22, 0)]),
		PackedVector3Array([Vector3(-41, -0.22, -14), Vector3(-26, 1.3, -10), Vector3(-15, 4.5, -4), Vector3(-8, 10.6, 0), Vector3(0, 13.0, 0), Vector3(7, 10.9, 0), Vector3(14, 4.4, -3), Vector3(28, 1.5, -7), Vector3(42, -0.22, -13)]),
	]
	var slices := [half, 13.0, -15.0, -half]
	for row in mountain.size():
		var profile := mountain[row]
		for index in profile.size():
			profile[index].z += slices[row]
		mountain[row] = profile
	for row in range(1, mountain.size()):
		for index in range(1, mountain[row].size()):
			var a := frame * mountain[row - 1][index - 1]
			var b := frame * mountain[row - 1][index]
			var c := frame * mountain[row][index]
			var d := frame * mountain[row][index - 1]
			var grass := Color("7c9666").darkened(float((row + index) % 4) * 0.055)
			_road_triangle(hill, grass, a, b, c)
			_road_triangle(hill, grass.lightened(0.055), a, c, d)
	var lining := SurfaceTool.new()
	lining.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1, Road.BORE.size()):
		var a: Vector2 = Road.BORE[index - 1]
		var b: Vector2 = Road.BORE[index]
		var shade := Color("b5b4a5") if index in [1, Road.BORE.size() - 1] else Color("8f9995")
		_road_quad(lining, shade, frame * Vector3(a.x, a.y, half), frame * Vector3(a.x, a.y, -half), frame * Vector3(b.x, b.y, -half), frame * Vector3(b.x, b.y, half))
	for side: float in [-1.0, 1.0]:
		var portal := half * side
		var profile := mountain[0] if side > 0.0 else mountain[-1]
		var face := PackedVector3Array(profile)
		for index in range(Road.BORE.size() - 1, -1, -1):
			var arch: Vector2 = Road.BORE[index]
			face.append(Vector3(arch.x, arch.y, portal))
		var outline := PackedVector2Array()
		for point in face:
			outline.append(Vector2(point.x, point.y))
		var indices := Geometry2D.triangulate_polygon(outline)
		for index in range(0, indices.size(), 3):
			var a := frame * face[indices[index]]
			var b := frame * face[indices[index + 1]]
			var c := frame * face[indices[index + 2]]
			_road_triangle(hill, Color("9d987e").darkened(float(index % 5) * 0.035), a, b if side > 0.0 else c, c if side > 0.0 else b)
		for index in range(1, Road.BORE.size()):
			var a: Vector2 = Road.BORE[index - 1]
			var b: Vector2 = Road.BORE[index]
			var ring := PackedVector2Array([a, b, Vector2(b.x * 1.20, (b.y + 0.24) * 1.15 - 0.24), Vector2(a.x * 1.20, (a.y + 0.24) * 1.15 - 0.24)])
			if side < 0.0:
				ring.reverse()
			var lip := portal + side * 0.025
			_road_quad(lining, Color("c9be9e").darkened(float(index % 3) * 0.05), frame * Vector3(ring[0].x, ring[0].y, lip), frame * Vector3(ring[1].x, ring[1].y, lip), frame * Vector3(ring[2].x, ring[2].y, lip), frame * Vector3(ring[3].x, ring[3].y, lip))
		var facing := frame.basis if side > 0.0 else frame.basis.rotated(Vector3.UP, PI)
		_sign("Apple Mill Tunnel", frame * Vector3(0, 10.55, portal + side * 1.10), Vector2(6.2, 1.0), facing)
		for edge: float in [-1.0, 1.0]:
			_part(0, OCHRE, frame * Vector3(edge * 4.90, 1.35, portal + side * 0.03), Vector3(0.38, 2.5, 0.13), facing)
			for stripe in 4:
				_part(0, INK, frame * Vector3(edge * 4.90, 0.45 + stripe * 0.49, portal + side * 0.11), Vector3(0.38, 0.25, 0.04), facing)
	_road_mesh("AppleMillHill", hill, road_mode)
	_road_mesh("AppleMillTunnel", lining, road_mode)
	for edge: float in [-1.0, 1.0]:
		_part(0, TEAL, frame * Vector3(edge * 5.16, 0.71, 0), Vector3(0.09, 0.38, half * 2.0), frame.basis)
	for along in range(-30, 31, 10):
		var fixture := frame * Vector3(0, 8.42, along)
		_part(0, INK, fixture + Vector3.UP * 0.15, Vector3(3.25, 0.26, 0.48), frame.basis)
		_metro_light_strip(fixture, Vector3(3.05, 0.09, 0.37), frame.basis, Color("ffebbf"))
		var light := OmniLight3D.new()
		light.position = fixture + Vector3.DOWN * 0.3
		light.light_color = Color("ffe6bc")
		light.light_energy = 1.7
		light.omni_range = 17.0
		light.omni_attenuation = 1.38
		add_child(light)


func _road_quad(surface: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_road_triangle(surface, tint, a, b, c)
	_road_triangle(surface, tint, a, c, d)


func _road_triangle(surface: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_color(tint)
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)


func _road_mesh(node_name: String, surface: SurfaceTool, road_mode := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = surface.commit()
	instance.material_override = _material
	add_child(instance)
	if road_mode:
		instance.create_trimesh_collision()
	return instance


func set_active(active: bool) -> void:
	set_process(active)


func _process(delta: float) -> void:
	_animation_clock += delta
	_sail_pivot.rotate_z(delta * 0.16)
	for index in _smoke_pivots.size():
		var puff := _smoke_pivots[index]
		puff.position.y = puff.get_meta("base_y") + fposmod(_animation_clock * 1.3 + index * 1.8, 12.0)
		puff.position.x = sin(_animation_clock * 0.3 + index) * 2.0
		puff.scale = Vector3.ONE * (1.0 + fposmod(_animation_clock * 0.16 + index * 0.2, 1.0))


func _tracks(network: RefCounted) -> void:
	var sleeper_positions: Dictionary[Vector3i, bool] = {}
	var sleeper_cells: Dictionary[Vector2i, Array] = {}
	var rail_cells: Dictionary[Vector2i, Array] = {}
	for edge in network.curves.size():
		var curve: Curve3D = network.curves[edge]
		var length: float = network.lengths[edge]
		var count := ceili(length / 4.0)
		var start := curve.sample_baked(0.0)
		for step in range(1, count + 1):
			var end := curve.sample_baked(step * length / count)
			var direction := end - start
			var basis := Basis.looking_at(direction.normalized()).scaled_local(Vector3(1, 1, direction.length()))
			_store_track_part(rail_cells, Transform3D(basis, (start + end) * 0.5))
			start = end
		var previous := curve.sample_baked(0.0)
		var current := previous
		for step in ceili(length / 0.84):
			var next := curve.sample_baked(minf((step + 1) * 0.84, length))
			var key := Vector3i(roundi(current.x * 2.0), roundi(current.y * 2.0), roundi(current.z * 2.0))
			if not sleeper_positions.has(key):
				sleeper_positions[key] = true
				var basis := Basis.looking_at((next - previous).normalized())
				_store_track_part(sleeper_cells, Transform3D(basis, current + Vector3.DOWN * 0.185))
			previous = current
			current = next
		for step in range(1, floori(length / 120.0)):
			var pose: Transform3D = network.edge_frame(edge, step * 120.0)
			_part(0, CREAM, pose * Vector3(3.0, 0.29, 0), Vector3(0.18, 1.2, 0.18), pose.basis, true)
			_part(0, INK, pose * Vector3(3.0, 0.80, 0), Vector3(0.22, 0.18, 0.22), pose.basis, true)

	var sleeper_mesh := BoxMesh.new()
	sleeper_mesh.size = Vector3(2.62, 0.14, 0.22)
	var sleeper_material := StandardMaterial3D.new()
	sleeper_material.albedo_color = WOOD
	sleeper_material.roughness = 0.88
	_flush_track_parts(rail_cells, _rail_section(), _material, "RailAlignment", 550.0 if OS.has_feature("android") else 0.0)
	_flush_track_parts(sleeper_cells, sleeper_mesh, sleeper_material, "RailSleepers", 205.0)


func _rail_section() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections: Array[Array] = [[Vector3(0, -0.22, 0), Vector3(3.4, 0.17, 1.015), Color("9b9d88")]]
	for side: float in [-1.0, 1.0]:
		sections.append([Vector3(GAUGE_HALF * side, -0.09, 0), Vector3(0.14, 0.11, 1.015), INK])
		sections.append([Vector3(GAUGE_HALF * side, -0.025, 0), Vector3(0.08, 0.05, 1.015), STEEL])
	for section in sections:
		var box := BoxMesh.new()
		box.size = section[1]
		var arrays := box.get_mesh_arrays()
		var colors := PackedColorArray()
		colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colors.fill(section[2])
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		surface.append_from(mesh, 0, Transform3D(Basis.IDENTITY, section[0]))
	return surface.commit()


func _store_track_part(cells: Dictionary[Vector2i, Array], pose: Transform3D) -> void:
	var cell := Vector2i(floori(pose.origin.x / CELL_SIZE), floori(pose.origin.z / CELL_SIZE))
	if not cells.has(cell):
		cells[cell] = []
	pose.origin -= Vector3((cell.x + 0.5) * CELL_SIZE, 0, (cell.y + 0.5) * CELL_SIZE)
	cells[cell].append(pose)


func _flush_track_parts(cells: Dictionary[Vector2i, Array], mesh: Mesh, material: StandardMaterial3D, node_name: String, view_distance: float) -> void:
	for cell in cells:
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		var transforms: Array = cells[cell]
		instances.instance_count = transforms.size()
		for index in transforms.size():
			instances.set_instance_transform(index, transforms[index])
		var batch := MultiMeshInstance3D.new()
		batch.name = "%s_%d_%d" % [node_name, cell.x, cell.y]
		batch.multimesh = instances
		batch.material_override = material
		batch.position = Vector3((cell.x + 0.5) * CELL_SIZE, 0, (cell.y + 0.5) * CELL_SIZE)
		batch.visibility_range_end = view_distance
		batch.visibility_range_end_margin = 25.0
		add_child(batch)


func _diamonds(network: RefCounted) -> void:
	for crossing: Dictionary in network.find_diamond_crossings():
		var first: Transform3D = network.edge_frame(crossing.edge_a, crossing.dist_a)
		var second: Transform3D = network.edge_frame(crossing.edge_b, crossing.dist_b)
		_part(0, WOOD, crossing.position + Vector3.DOWN * 0.16, Vector3(7.2, 0.12, 9.0), first.basis, true)
		for frame: Transform3D in [first, second]:
			for side: float in [-1.0, 1.0]:
				var center := frame.origin + frame.basis.x * side * 0.51 + Vector3.DOWN * 0.035
				_beam(STEEL, center + frame.basis.z * 3.1, center - frame.basis.z * 3.1, 0.07, 0.05, true)


func _service_stations(network: RefCounted) -> void:
	for station in network.stations:
		if station.kind == "metro_underground":
			_metro_station(station)
			continue
		var stop: Transform3D = network.edge_frame(station.edge, station.stop_m)
		var length := ALDER_PLATFORM_LENGTH if station.id == "alder" else PLATFORM_LENGTH
		for segment in ceili(length / 4.0):
			var along := PLATFORM_CENTER - length * 0.5 + (segment + 0.5) * 4.0
			var deck: Transform3D = network.edge_frame(station.edge, station.stop_m - along)
			_part(0, WOOD if station.kind in ["lagoon", "marsh"] else Color("b6ab8e"), deck * Vector3(5.35, -0.01, 0), Vector3(5.3, 0.62, 4.10), deck.basis)
			_part(0, CREAM, deck * Vector3(2.9, 0.325, 0), Vector3(0.4, 0.05, 4.10), deck.basis)
		var town: bool = station.kind in ["town", "harbour"]
		var tint := TEAL if town else WOOD
		var roof_tint := tint
		match station.kind:
			"industrial":
				tint = CORAL
				roof_tint = INK
			"quarry":
				tint = OCHRE
				roof_tint = INK
			"valley":
				tint = Color("a5a18c")
				roof_tint = WOOD
			"lagoon": roof_tint = TEAL
			"forest": roof_tint = Color("374d4a")
			"marsh": roof_tint = Color("8a9181")
		var canopy_length := 46.0 if town else 15.0
		var canopy_center := stop * Vector3(5.5, 4.25 if town else 3.7, 12.0)
		for along: float in [-0.4, 0.4]:
			for across: float in [-1.8, 1.8]:
				var leg := canopy_center + stop.basis * Vector3(across, 0, along * canopy_length)
				var leg_height := canopy_center.y - stop.origin.y - 0.30
				leg.y = stop.origin.y + 0.30 + leg_height * 0.5
				_part(1, tint, leg, Vector3(0.16, leg_height, 0.16), stop.basis)
		_part(0, roof_tint, canopy_center, Vector3(5.5, 0.25, canopy_length + 2.0), stop.basis)
		_part(0, CREAM, canopy_center + Vector3.DOWN * 0.16, Vector3(5.5, 0.10, canopy_length + 2.0), stop.basis)
		for along: float in [-8.0, 21.0]:
			var bench := stop * Vector3(6.3, 0.95, along)
			_part(0, WOOD, bench, Vector3(1.1, 0.18, 3.4), stop.basis, true)
			_part(0, tint, bench + stop.basis.x * 0.5 + Vector3.UP * 0.35, Vector3(0.14, 0.7, 3.4), stop.basis, true)
			for end: float in [-1.3, 1.3]:
				_part(0, INK, bench + stop.basis.z * end + Vector3.DOWN * 0.20, Vector3(0.65, 0.4, 0.14), stop.basis, true)
			_part(1, INK, stop * Vector3(7.6, 2.3, along + 4), Vector3(0.13, 4.0, 0.13), stop.basis)
			_part(1, CREAM, stop * Vector3(7.6, 4.4, along + 4), Vector3(0.65, 0.35, 0.65), stop.basis)
		_sign(station.label.to_upper(), stop * Vector3(6.2, 2.35, -10.0), Vector2(5.3, 0.8), stop.basis)
		_add_stop_line(station.id)
		var queue: Transform3D = network.edge_frame(station.edge, station.stop_m + Stock.COACH_OFFSET - Stock.SERVICE_DOOR_SILL.z)
		var mouth := queue * Vector3(3.25, 0.30, 0)
		_queue_frames[station.id] = Transform3D(queue.basis, mouth)
		var stripe := mouth + queue.basis.x * 1.25 + Vector3.UP * 0.025
		_part(0, INK, stripe, Vector3(2.8, 0.024, 0.44), queue.basis)
		_part(0, OCHRE, stripe + Vector3.UP * 0.014, Vector3(2.56, 0.024, 0.32), queue.basis)
		match station.kind:
			"town": _town(stop, station.id)
			"harbour": _harbour(stop)
			"rural": _farm(stop, station.id)
			"forest": _highland(stop)
			"lagoon": _lagoon(stop)
			"industrial": _brickworks(stop)
			"valley": _valley(stop)
			"marsh": _marsh(stop)
			"quarry": _quarry(stop)


func queue_mouth(station_id: String) -> Vector3:
	return global_transform * _queue_frames[station_id].origin


func queue_direction(station_id: String) -> Vector3:
	return (global_basis * _queue_frames[station_id].basis.x).normalized()


func _building(origin: Vector3, size: Vector3, tint: Color, roof: Color, orientation := Basis.IDENTITY) -> bool:
	if not Geometry2D.is_point_in_polygon(Vector2(origin.x, origin.z), _shore) or not _clearance(origin, Vector2(size.x, size.z).length() * 0.5 + 15.0):
		return false
	_part(0, tint, origin + Vector3.UP * size.y * 0.5, size, orientation)
	for side: float in [-1.0, 1.0]:
		var roof_basis := orientation * Basis(Vector3.FORWARD, side * 0.34)
		_part(0, roof, origin + orientation * Vector3(side * size.x * 0.25, size.y + size.x * 0.085, 0), Vector3(size.x * 0.56, 0.3, size.z + 0.8), roof_basis)
		for along: float in [-0.32, 0.0, 0.32]:
			_part(0, INK, origin + orientation * Vector3(side * (size.x * 0.5 + 0.03), size.y * 0.58, size.z * along), Vector3(0.08, minf(size.y * 0.35, 2.2), size.z * 0.15), orientation, true)
	return true


func _tree(origin: Vector3, height: float, species := "orchard") -> void:
	if not Geometry2D.is_point_in_polygon(Vector2(origin.x, origin.z), _shore) or not _clearance(origin, height * 0.48 + 10.0):
		return
	_part(1, Color("d1c9ad") if species == "birch" else WOOD, origin + Vector3.UP * height * 0.25, Vector3(0.45, height * 0.5, 0.45))
	match species:
		"pine":
			for layer in range(3):
				var breadth := height * (0.63 - layer * 0.14)
				_part(2, Color("284b45").lightened(layer * 0.055), origin + Vector3.UP * height * (0.42 + layer * 0.23), Vector3(breadth, height * 0.52, breadth))
		"birch":
			_part(1, OCHRE if int(origin.x) % 2 == 0 else CORAL, origin + Vector3.UP * height * 0.75, Vector3(height * 0.48, height * 0.7, height * 0.48))
			for band in range(4):
				_part(0, INK, origin + Vector3.UP * (1.0 + band * height * 0.1), Vector3(0.48, 0.10, 0.48), Basis.IDENTITY, true)
		"willow":
			_part(1, Color("708e74"), origin + Vector3.UP * height * 0.70, Vector3(height * 0.95, height * 0.55, height * 0.95))
			for side: float in [-1.0, 1.0]:
				_part(2, Color("8da584"), origin + Vector3(side * height * 0.31, height * 0.51, 0), Vector3(height * 0.4, height * 0.75, height * 0.45), Basis(Vector3.RIGHT, PI))
		_:
			_part(1, LEAF, origin + Vector3.UP * height * 0.70, Vector3(height * 0.8, height * 0.68, height * 0.8))
			_part(2, Color("769258"), origin + Vector3.UP * height * 1.04, Vector3(height * 0.68, height * 0.4, height * 0.68))
			for side: float in [-1.0, 1.0]:
				_part(1, OCHRE, origin + Vector3(side * height * 0.28, height * 0.69, height * 0.2), Vector3(0.35, 0.38, 0.35), Basis.IDENTITY, true)


func _town(frame: Transform3D, id: String) -> void:
	_building(frame * Vector3(38, -0.32, 12), Vector3(9, 5.5, 19), CREAM, CORAL, frame.basis)
	for street in range(2):
		var x := 57.0 + street * 42.0
		_part(0, Color("858982"), frame * Vector3(x, -0.28, 5), Vector3(9, 0.08, 150), frame.basis)
		for block in range(6):
			var at := frame * Vector3(x + 17.0, -0.32, -58 + block * 26)
			var height := 7.0 + float((block + street) % 3) * 3.8
			var size := Vector3(12, height, 16)
			if _building(at, size, [CREAM, Color("d5bb9c"), TEAL, Color("c7bd9e")][(block + street) % 4], INK, frame.basis):
				_part(0, CORAL if block % 2 == 0 else OCHRE, at + frame.basis * Vector3(-7, 3, 0), Vector3(3.2, 0.15, 13), frame.basis, true)
				_part(0, INK, at + frame.basis * Vector3(-6.1, 1.5, 0), Vector3(0.12, 2.4, 10), frame.basis, true)
			var parked := frame * Vector3(x - 2.6, 0.25, -52 + block * 25)
			if _clearance(parked, 13.0):
				_car(parked, CORAL if block % 2 == 0 else TEAL, frame.basis)
	var landmark := frame * Vector3(55, -0.32, 112)
	if not _clearance(landmark, 24.0):
		return
	if id == "east":
		_lighthouse(landmark)
	else:
		_part(0, CREAM, landmark + Vector3.UP * 13, Vector3(7, 26, 7), frame.basis)
		_part(2, INK, landmark + Vector3.UP * 28, Vector3(11, 7, 11), frame.basis)
		for side: float in [-1.0, 1.0]:
			var face := landmark + frame.basis * Vector3(0, 22, side * 3.58)
			_part(1, OCHRE, face, Vector3(3.4, 0.14, 3.4), frame.basis * Basis(Vector3.RIGHT, PI * 0.5))
			_part(0, INK, face + frame.basis.z * side * 0.09, Vector3(0.12, 1.25, 0.10), frame.basis)
			_part(0, INK, face + frame.basis.z * side * 0.10 + frame.basis.x * 0.4, Vector3(0.9, 0.12, 0.10), frame.basis)


func _car(at: Vector3, color: Color, orientation: Basis) -> void:
	_part(0, color, at + Vector3.UP * 0.6, Vector3(1.9, 0.8, 4.3), orientation, true)
	_part(0, Color("39585b"), at + Vector3.UP * 1.25, Vector3(1.6, 0.65, 2.25), orientation, true)
	for side: float in [-1.0, 1.0]:
		for along: float in [-1.35, 1.35]:
			_part(1, INK, at + orientation * Vector3(side * 0.93, 0.32, along), Vector3(0.65, 0.2, 0.65), orientation * Basis(Vector3.FORWARD, PI * 0.5), true)


func _farm(frame: Transform3D, id: String) -> void:
	var barn := frame * Vector3(47, -0.32, 28)
	_building(barn, Vector3(21, 8, 18), CORAL, INK, frame.basis)
	for silo in range(2):
		var at := frame * Vector3(49 + silo * 10, 4.4, 56)
		if _clearance(at, 20.0):
			_part(1, STEEL, at, Vector3(6.4, 9.4, 6.4))
			_part(2, INK, at + Vector3.UP * 5.3, Vector3(6.8, 1.8, 6.8))
	for row in range(6):
		for column in range(10):
			var at := frame * Vector3(35 + row * 15, -0.32, -65 - column * 14)
			if id == "orchard":
				_tree(at, 5.0 + float(column % 3) * 0.4)
			elif _clearance(at, 14.0):
				_part(0, OCHRE.lightened(row * 0.012), at + Vector3.UP * 0.3, Vector3(9, 0.6, 11), frame.basis, true)
	for index in range(8):
		var at := frame * Vector3(27, 0.38, -54 + index * 17)
		if _clearance(at, 13.0):
			_part(0, WOOD, at, Vector3(0.2, 1.5, 0.2), frame.basis)
			for height: float in [0.0, 0.5]:
				_part(0, CREAM, at + Vector3.UP * height, Vector3(0.12, 0.13, 15), frame.basis)
	for index in range(7):
		var at := frame * Vector3(77 + index * 6, 0.9, 25)
		if _clearance(at, 13.0):
			_part(1, OCHRE, at, Vector3(3.4, 2.2, 3.4), frame.basis * Basis(Vector3.RIGHT, PI * 0.5))
	if id == "orchard":
		_windmill(frame * Vector3(95, -0.32, 70))


func _windmill(at: Vector3) -> void:
	while not _clearance(at, 22.0):
		at.x += 24.0
	_part(1, CREAM, at + Vector3.UP * 7, Vector3(7, 14, 7))
	_part(2, CORAL, at + Vector3.UP * 15.5, Vector3(8.1, 3, 8.1))
	_sail_pivot = Node3D.new()
	_sail_pivot.name = "OrchardWindmillSails"
	_sail_pivot.position = at + Vector3(0, 11, -4.3)
	add_child(_sail_pivot)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in range(4):
		var box := BoxMesh.new()
		box.size = Vector3(1.15, 8.5, 0.2)
		var arrays := box.get_mesh_arrays()
		var colors := PackedColorArray()
		colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colors.fill(OCHRE)
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var orientation := Basis(Vector3.BACK, blade * PI * 0.5 + 0.28)
		surface.append_from(mesh, 0, Transform3D(orientation, orientation * Vector3(0, 4.3, 0)))
	var sails := MeshInstance3D.new()
	sails.mesh = surface.commit()
	sails.material_override = _material
	_sail_pivot.add_child(sails)


func _highland(frame: Transform3D) -> void:
	for index in range(12):
		var at := frame * Vector3(38 + index % 3 * 28, -0.32, -70 + index / 3 * 31)
		_building(at, Vector3(12, 5.8, 16), WOOD, Color("374d4a"), frame.basis)
	for index in range(65):
		var at := frame * Vector3(_rng.randf_range(18, 170), -0.32, _rng.randf_range(-160, 160))
		_tree(at, _rng.randf_range(11, 23), "pine")


func _lighthouse(at: Vector3) -> void:
	if not _clearance(at, 15.0):
		return
	for section in range(5):
		_part(1, CREAM if section % 2 == 0 else CORAL, at + Vector3.UP * (2 + section * 4), Vector3(6, 4, 6))
	_part(1, INK, at + Vector3.UP * 20.4, Vector3(8, 0.6, 8))
	_part(1, OCHRE, at + Vector3.UP * 22, Vector3(5.2, 2.5, 5.2))
	_part(2, INK, at + Vector3.UP * 24.3, Vector3(7.1, 2.2, 7.1))


func _harbour(frame: Transform3D) -> void:
	_town(frame, "quay")
	var basin := frame * Vector3(125, -0.355, -141)
	if _clearance(basin, 55.0):
		_part(0, Color("609fa1"), basin, Vector3(104, 0.08, 98), frame.basis)
		_part(0, Color("79b1ae"), basin + frame.basis.z * 46.0 + Vector3.UP * 0.012, Vector3(98, 0.08, 6), frame.basis)
	var at := frame * Vector3(73, -0.32, -105)
	if _clearance(at, 45.0):
		_part(0, WOOD, at, Vector3(65, 0.5, 20), frame.basis)
		for index in range(8):
			_part(1, INK, at + frame.basis * Vector3(-28 + index * 8, -1, 8), Vector3(0.6, 4, 0.6))
		_building(at + frame.basis * Vector3(0, 0, -18), Vector3(27, 6, 12), TEAL, INK, frame.basis)
		_lighthouse(at + frame.basis * Vector3(44, 0, 0))
	for index in range(4):
		var boat := frame * Vector3(100 + index * 15, -0.4, -130 - index * 12)
		if _clearance(boat, 18.0):
			_part(1, CREAM, boat, Vector3(4.7, 1.3, 13.5), frame.basis)
			_part(0, TEAL if index % 2 == 0 else CORAL, boat + Vector3.UP, Vector3(4.1, 0.9, 6.5), frame.basis)
			_beam(INK, boat + Vector3.UP, boat + Vector3.UP * 13, 0.13, 0.13)
			_part(0, CREAM, boat + frame.basis * Vector3(1.5, 8, 0), Vector3(3, 9, 0.12), frame.basis)


func _lagoon(frame: Transform3D) -> void:
	var at := frame * Vector3(53, -0.36, 30)
	if _clearance(at, 35.0):
		_part(1, Color("70a69b"), at, Vector3(75, 0.10, 47))
		_part(1, Color("87b7a6"), at + Vector3.UP * 0.02, Vector3(53, 0.10, 30))
		_part(0, WOOD, at + Vector3.UP * 0.35, Vector3(3.5, 0.3, 45), frame.basis)
		for index in range(8):
			_part(0, WOOD, at + frame.basis * Vector3(1.6, 1.1, -20 + index * 6), Vector3(0.12, 1.4, 0.12), frame.basis, true)
	_building(frame * Vector3(36, -0.32, -30), Vector3(8, 4, 11), WOOD, TEAL, frame.basis)


func _brickworks(frame: Transform3D) -> void:
	var at := frame * Vector3(64, -0.32, 18)
	_building(at, Vector3(30, 10, 19), CORAL, Color("754f43"), frame.basis)
	_building(at + frame.basis * Vector3(-28, 0, 5), Vector3(14, 6, 19), OCHRE, INK, frame.basis)
	for chimney in range(3):
		var point := at + frame.basis * Vector3(-16 + chimney * 17, 0, -25)
		if not _clearance(point, 18.0):
			continue
		var height := 22.0 + chimney * 5.0
		_part(1, CORAL, point + Vector3.UP * height * 0.5, Vector3(3.6, height, 3.6))
		for collar: float in [0.18, 0.77, 0.96]:
			_part(1, OCHRE, point + Vector3.UP * height * collar, Vector3(4, 0.42, 4))
		var smoke_root := Node3D.new()
		smoke_root.name = "KilnSmoke%d" % chimney
		smoke_root.position = point
		add_child(smoke_root)
		for index in range(3):
			var puff := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radius = 1.7 + index * 0.5
			shape.height = shape.radius * 1.6
			shape.radial_segments = 8
			shape.rings = 4
			puff.mesh = shape
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("b9b8a7")
			material.roughness = 1
			puff.material_override = material
			puff.set_meta("base_y", height + 1.0)
			puff.position.y = height + 1 + index * 3
			smoke_root.add_child(puff)
			_smoke_pivots.append(puff)
	for row in range(3):
		for column in range(6):
			var point := at + frame.basis * Vector3(-30 + column * 9, 1.2, 29 + row * 5)
			if _clearance(point, 14.0):
				_part(0, CORAL if column % 2 == 0 else OCHRE, point, Vector3(5, 2.4, 2.8), frame.basis)


func _valley(frame: Transform3D) -> void:
	_building(frame * Vector3(35, -0.32, 24), Vector3(12, 5, 12), Color("a5a18c"), WOOD, frame.basis)
	for index in range(32):
		var point := frame * Vector3(_rng.randf_range(20, 115), -0.32, _rng.randf_range(-90, 90))
		if _clearance(point, 12.0):
			_part(1, Color("819967"), point + Vector3.UP * 0.25, Vector3(2.1, 0.5, 1.6), Basis.IDENTITY, true)
			for flower in range(3):
				_part(1, [CREAM, OCHRE, CORAL][flower], point + Vector3(flower * 0.35 - 0.35, 0.6, 0.1), Vector3(0.2, 0.1, 0.2), Basis.IDENTITY, true)


func _marsh(frame: Transform3D) -> void:
	var at := frame * Vector3(48, -0.32, 35)
	if _clearance(at, 28.0):
		_part(1, Color("708e81"), at, Vector3(50, 0.10, 29))
		for index in range(40):
			var angle := TAU * index / 40.0
			var point := at + Vector3(cos(angle) * 27, 0, sin(angle) * 16)
			if _clearance(point, 11.0):
				_part(0, OCHRE, point + Vector3.UP, Vector3(0.08, 2.1, 0.08), Basis.IDENTITY, true)
				_part(1, WOOD, point + Vector3.UP * 1.9, Vector3(0.18, 0.5, 0.18), Basis.IDENTITY, true)
	var tower := frame * Vector3(46, -0.32, -40)
	if _clearance(tower, 21.0):
		for x: float in [-2.5, 2.5]:
			for z: float in [-2.5, 2.5]:
				_part(0, WOOD, tower + Vector3(x, 4.3, z), Vector3(0.4, 8.6, 0.4))
		_part(0, WOOD, tower + Vector3.UP * 8.5, Vector3(6.2, 0.4, 6.2))
		_part(2, TEAL, tower + Vector3.UP * 11, Vector3(8, 3, 8))
	for index in range(50):
		_tree(frame * Vector3(_rng.randf_range(20, 140), -0.32, _rng.randf_range(-120, 120)), _rng.randf_range(8, 15), "birch")


func _quarry(frame: Transform3D) -> void:
	var at := frame * Vector3(80, -0.32, 25)
	for terrace in range(4):
		var center := at + frame.basis * Vector3(terrace * 17, terrace * 6, 0)
		if _clearance(center, 90.0):
			_part(0, Color("c8b58c").darkened(terrace * 0.055), center, Vector3(26, 12, 140 - terrace * 16), frame.basis)
	_building(frame * Vector3(35, -0.32, -40), Vector3(16, 8, 24), Color("a89a7c"), INK, frame.basis)
	var conveyor := frame * Vector3(68, 3.5, -45)
	if _clearance(conveyor, 30.0):
		_part(0, INK, conveyor, Vector3(35, 0.5, 3.5), frame.basis * Basis(Vector3.FORWARD, -0.2))
		for x: float in [-11.0, 0.0, 11.0]:
			_part(0, STEEL, conveyor + frame.basis * Vector3(x, -2.0, 0), Vector3(0.35, 4, 0.35))


func _river() -> void:
	var previous := Vector3(75 + sin(-650.0 * 0.007) * 75, -0.035, -650)
	for z in range(-630, 651, 20):
		var point := Vector3(75 + sin(z * 0.007) * 75, -0.035, z)
		var river_point := Vector2((previous.x + point.x) * 0.5, (previous.z + point.z) * 0.5)
		var open_trench := false
		for trench in _trench_polygons:
			if Geometry2D.is_point_in_polygon(river_point, trench):
				open_trench = true
		if not open_trench:
			_beam(Color("569fba"), previous, point, 9.0, 0.035)
		var direction := (point - previous).normalized()
		var across := Vector3(-direction.z, 0, direction.x)
		for side: float in [-1.0, 1.0]:
			var bank := (previous + point) * 0.5 + across * side * 6.0
			if _clearance(bank, 10.0):
				_beam(Color("a5ad94"), previous + across * side * 6, point + across * side * 6, 2.6, 0.16)
			if z % 60 == 30:
				_tree(bank + across * side * 11, _rng.randf_range(8, 13), "willow")
		previous = point


func _landscape() -> void:
	for index in range(900):
		var point := Vector3(_rng.randf_range(-1210, 1210), 0, _rng.randf_range(-610, 610))
		var species := "orchard"
		if point.z < -280.0 and absf(point.x) < 380.0:
			species = "pine"
		elif point.x < -520.0 and absf(point.z) < 240.0:
			species = "birch"
		elif absf(point.z) < 220.0:
			species = "willow"
		if point.x > 540.0 and absf(point.z) < 220.0:
			if _clearance(point, 16.0):
				_part(1, Color("9c987e"), point + Vector3.UP * 1.5, Vector3(4.5, 3.7, 3.5), Basis(Vector3.UP, index * 0.6))
		else:
			_tree(point, _rng.randf_range(7, 16), species)
	for side: float in [-1.0, 1.0]:
		for index in range(12):
			var center := Vector3(-1650 + index * 300, -2.6, side * (1120 + sin(index * 1.7) * 150))
			_ridge(center, 450.0, 300.0, 170.0 + float(index % 4) * 48.0)
			_ridge(center + Vector3(130, 0, side * 180), 410.0, 270.0, 240.0 + float(index % 3) * 57.0)
	for index in range(10):
		var center := Vector3(-1610 - index % 3 * 150, -1.5, -650 + index * 155)
		var outline := PackedVector2Array([Vector2(-43, 0), Vector2(-17, -30), Vector2(26, -28), Vector2(47, 10), Vector2(9, 32)])
		_landform(outline, center, Vector2(1.7, 0), Vector2(0.50, 16 + index * 4), Color("8d9d8c"), Color("a2ad90"))
	for index in range(8):
		var center := Vector3(1450 + index % 3 * 90, -1.0, -450 + index * 120)
		_part(2, Color("8a9482"), center + Vector3.UP * (12 + index), Vector3(26, 26 + index * 2, 24))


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


func _build_clearance_grid() -> void:
	for edge in _network.curves.size():
		var length: float = _network.lengths[edge]
		for step in ceili(length / 4.0) + 1:
			var distance := minf(step * 4.0, length)
			if edge == _network.METRO_EDGE and _network.inside_tunnel(distance):
				continue
			var frame: Transform3D = _network.edge_frame(edge, distance)
			var point := Vector2(frame.origin.x, frame.origin.z)
			var key := Vector2i(floori(point.x / CLEARANCE_CELL), floori(point.y / CLEARANCE_CELL))
			if not _clearance_grid.has(key):
				_clearance_grid[key] = []
			_clearance_grid[key].append(point)
	for station in _network.stations:
		if station.kind == "metro_underground":
			continue
		var length := ALDER_PLATFORM_LENGTH if station.id == "alder" else PLATFORM_LENGTH
		for segment in ceili(length / 8.0):
			var along := PLATFORM_CENTER - length * 0.5 + (segment + 0.5) * 8.0
			var frame: Transform3D = _network.edge_frame(station.edge, station.stop_m - along)
			_register_footprint(frame, Vector2(5.35, 0), Vector2(2.8, 4.2))
	for crossing in _network.crossings:
		var frame: Transform3D = _network.edge_frame(crossing.edge, crossing.distance_m)
		_register_footprint(frame, Vector2.ZERO, Vector2(crossing.road_length * 0.5 + 3.0, 4.65))


func _register_footprint(frame: Transform3D, center: Vector2, half: Vector2) -> void:
	var at := frame * Vector3(center.x, 0.0, center.y)
	var bounds := frame.basis.x.abs() * half.x + frame.basis.z.abs() * half.y
	var low := Vector2i(floori((at.x - bounds.x) / CLEARANCE_CELL), floori((at.z - bounds.z) / CLEARANCE_CELL))
	var high := Vector2i(floori((at.x + bounds.x) / CLEARANCE_CELL), floori((at.z + bounds.z) / CLEARANCE_CELL))
	var footprint := {"inverse": frame.affine_inverse(), "center": center, "half": half}
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if not _footprint_grid.has(key):
				_footprint_grid[key] = []
			_footprint_grid[key].append(footprint)


func _clearance(point: Vector3, distance: float) -> bool:
	var at := Vector2(point.x, point.z)
	var radius := distance + 2.0
	var radius_squared := radius * radius
	var distance_squared := distance * distance
	var low := Vector2i(floori((point.x - radius) / CLEARANCE_CELL), floori((point.z - radius) / CLEARANCE_CELL))
	var high := Vector2i(floori((point.x + radius) / CLEARANCE_CELL), floori((point.z + radius) / CLEARANCE_CELL))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var key := Vector2i(x, z)
			if _clearance_grid.has(key):
				for sample: Vector2 in _clearance_grid[key]:
					if sample.distance_squared_to(at) < radius_squared:
						return false
			if _footprint_grid.has(key):
				for footprint in _footprint_grid[key]:
					var local: Vector3 = footprint.inverse * point
					var offset := (Vector2(local.x, local.z) - Vector2(footprint.center)).abs() - Vector2(footprint.half)
					if offset.max(Vector2.ZERO).length_squared() < distance_squared:
						return false
	return true


func _sign(text: String, center: Vector3, size: Vector2, orientation: Basis) -> void:
	_part(0, INK, center, Vector3(size.x, size.y, 0.14), orientation)
	var display := AppLocale.t(text)
	var sign_font := AppLocale.title_font()
	var width := maxf(sign_font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x, 1.0)
	var label := Label3D.new()
	label.text = display
	label.font = sign_font
	label.font_size = 64
	label.pixel_size = minf((size.x * 0.90) / width, size.y / 78.0)
	label.modulate = CREAM
	label.outline_size = 0
	label.no_depth_test = false
	label.position = center + orientation.z * 0.09
	label.basis = orientation
	label.visibility_range_end = 180.0
	label.visibility_range_end_margin = 15.0
	add_child(label)


func _build_points(network: RefCounted) -> void:
	for index in network.JUNCTIONS.size():
		var edges: Vector2i = network.branch_edges(index)
		var reverse: bool = not network.JUNCTION_IS_SPLIT[index]
		var frame: Transform3D = network.edge_frame(edges.x, network.lengths[edges.x] if reverse else 0.0)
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
		panel_mesh.size = Vector3(3.4, 1.2, 0.16)
		panel.mesh = panel_mesh
		var panel_material := StandardMaterial3D.new()
		panel_material.albedo_color = INK
		panel.material_override = panel_material
		paddle.add_child(panel)
		var label := Label3D.new()
		label.font = AppLocale.title_font()
		label.font_size = 56
		label.pixel_size = 0.009
		label.outline_size = 0
		label.position = Vector3(0, 0, 0.10)
		label.modulate = CREAM
		paddle.add_child(label)
		_point_labels.append(label)
	_selection.resize(network.JUNCTIONS.size())
	_selection.fill(false)
	_active = -2


func update_points(network: RefCounted, active_id: int) -> void:
	if _active == active_id and _selection == network.selected:
		return
	_active = active_id
	_selection.assign(network.selected)
	for index in network.JUNCTIONS.size():
		var edges: Vector2i = network.branch_edges(index)
		var branch := edges.y if network.selected[index] else edges.x
		var reverse: bool = not network.JUNCTION_IS_SPLIT[index]
		var sample: Transform3D = network.edge_frame(branch, network.lengths[branch] - 10.0 if reverse else 10.0)
		var target := _points[index].to_local(sample.origin)
		var direction := Vector3(target.x, 0, target.z).normalized()
		var basis := Basis.looking_at(direction)
		for side in range(2):
			var blade: MeshInstance3D = _blades[index][side]
			blade.basis = basis
			blade.position = direction * 5.1 + basis.x * GAUGE_HALF * (-1.0 if side == 0 else 1.0) + Vector3.UP * 0.025
		var label := _point_labels[index]
		label.text = AppLocale.t(network.EDGE_SHORT_NAMES[branch])
		label.modulate = OCHRE if index == active_id else CREAM
		_paddles[index].rotation.z = -0.15 if network.selected[index] else 0.0


func _metro_corridor() -> void:
	var boundaries: Array[float] = [_network.DESCENT_START, _network.PORTAL_IN, _network.PORTAL_OUT, _network.ASCENT_END]
	for station in _network.stations:
		if station.kind != "metro_underground":
			continue
		for metres: float in [station.stop_m - _network.METRO_HALL_BEFORE_STOP, station.stop_m + _network.METRO_HALL_AFTER_STOP]:
			boundaries.append(metres)
			var frame: Transform3D = _network.metro_frame(metres)
			var position := frame * Vector3(7.4, 2.7, 0)
			var dimensions := Vector3(6.8, 6.1, 1.8)
			_part(0, METRO_WALL, position, dimensions, frame.basis)
			_collision_box(position, dimensions, frame.basis)
	boundaries.sort()
	for index in boundaries.size() - 1:
		var start := boundaries[index]
		var finish := boundaries[index + 1]
		var midpoint := (start + finish) * 0.5
		var underground: bool = _network.inside_tunnel(midpoint)
		var station_zone: bool = _network.inside_metro_hall(midpoint)
		var count := ceili((finish - start) / 4.0)
		var length := (finish - start) / count
		for segment in count:
			var frame: Transform3D = _network.metro_frame(start + (segment + 0.5) * length)
			_metro_corridor_segment(frame, length + 0.8, underground, station_zone, segment % 12 == 6)


func _metro_corridor_segment(frame: Transform3D, length: float, underground: bool, station_zone: bool, lamp: bool) -> void:
	var right := 10.5 if station_zone else 4.3
	var wall_height := 6.1 if underground else maxf(0.3, 0.9 - frame.origin.y)
	var level_basis := Basis.looking_at((-frame.basis.z).slide(Vector3.UP).normalized(), Vector3.UP)
	_part(0, Color("4a5551"), frame * Vector3((right - 4.3) * 0.5, -0.42, 0), Vector3(right + 5.0, 0.30, length), frame.basis)
	for x: float in [-4.3, right]:
		var position := frame * Vector3(x, wall_height * 0.5 - 0.28, 0)
		var dimensions := Vector3(0.6, wall_height, length)
		var wall_basis := frame.basis
		if not underground:
			wall_basis = level_basis
			position.y = frame.origin.y - 0.28 + wall_height * 0.5
			var coping := position
			coping.y = 0.68
			_part(0, Color("b9c6b3"), coping, Vector3(0.82, 0.14, length), level_basis)
		_part(0, METRO_WALL if underground else Color("8f9b90"), position, dimensions, wall_basis)
		_collision_box(position, dimensions, wall_basis)
		_part(0, METRO_LINE, frame * Vector3(x - signf(x) * 0.33, 1.35, 0), Vector3(0.06, 0.19, length), frame.basis)
	if underground:
		var dimensions := Vector3(right + 5.0, 0.7, length)
		var roof := frame * Vector3((right - 4.3) * 0.5, 5.9, 0)
		_part(0, Color("2b3d42"), roof, dimensions, frame.basis)
		_collision_box(roof, dimensions, frame.basis)
		var cover := frame * Vector3((right - 4.3) * 0.5, 0, 0)
		cover.y = -0.65
		_part(0, Color("91a692"), cover, Vector3(right + 5.0, 0.6, length), level_basis)
		for x: float in [-2.9, 2.9]:
			_metro_light_strip(frame * Vector3(x, 5.36, 0), Vector3(0.13, 0.08, 2.6), frame.basis, Color("cfdfca"))
		if lamp and not station_zone:
			var light := OmniLight3D.new()
			light.position = frame * Vector3(0, 3.6, 0)
			light.light_color = Color("c9ded1")
			light.light_energy = 0.8
			light.omni_range = 24.0
			light.shadow_enabled = false
			add_child(light)


func _metro_portal(metres: float, exit_portal: bool) -> void:
	var frame: Transform3D = _network.metro_frame(metres)
	var header := frame * Vector3(0, 6.1, 0)
	var header_size := Vector3(11.2, 1.1, 2.0)
	_part(0, Color("c4bda5"), header, header_size, frame.basis)
	_collision_box(header, header_size, frame.basis)
	for side: float in [-1.0, 1.0]:
		var position := frame * Vector3(side * 4.8, 2.25, 0)
		var dimensions := Vector3(1.0, 6.4, 2.0)
		_part(0, Color("b2b6a4"), position, dimensions, frame.basis)
		_collision_box(position, dimensions, frame.basis)
		for stripe in 5:
			_part(0, METRO_LINE if stripe % 2 == 0 else CREAM, frame * Vector3(side * 4.8, 0.4 + stripe * 0.48, 1.03 if not exit_portal else -1.03), Vector3(0.9, 0.32, 0.035), frame.basis)
	_metro_light_strip(frame * Vector3(0, 5.59, 0), Vector3(8.0, 0.10, 0.25), frame.basis, Color("ffdda2"))


func _metro_station(station) -> void:
	for segment in 20:
		var along := -18.0 + segment * 4.0
		var frame: Transform3D = _network.metro_frame(station.stop_m - along)
		_part(0, METRO_TILE, frame * Vector3(6.15, -0.01, 0), Vector3(6.7, 0.62, 4.6), frame.basis)
		_part(0, CREAM, frame * Vector3(3.0, 0.32, 0), Vector3(0.28, 0.04, 4.5), frame.basis)
		_part(0, Color("99b0a6"), frame * Vector3(6.3, 0.325, 0), Vector3(6.15, 0.015, 0.025), frame.basis)
		_part(0, METRO_TILE, frame * Vector3(10.1, 2.4, 0), Vector3(0.25, 4.4, 4.8), frame.basis)
		_part(0, METRO_LINE, frame * Vector3(9.95, 1.65, 0), Vector3(0.04, 0.42, 4.8), frame.basis)
		_metro_light_strip(frame * Vector3(6.0, 5.15, 0), Vector3(0.3, 0.10, 3.6), frame.basis, Color("ffe7b5"))
		_metro_light_strip(frame * Vector3(9.9, 3.6, 0), Vector3(0.06, 0.07, 4.8), frame.basis, Color("ffe7b5"))
	_add_stop_line(station.id)
	var queue: Transform3D = _network.metro_frame(station.stop_m + Stock.COACH_OFFSET - Stock.SERVICE_DOOR_SILL.z)
	var mouth := queue * Vector3(3.25, 0.30, 0)
	_queue_frames[station.id] = Transform3D(queue.basis, mouth)
	_part(0, INK, mouth + queue.basis.x * 1.25 + Vector3.UP * 0.025, Vector3(2.8, 0.025, 0.44), queue.basis)
	_part(0, OCHRE, mouth + queue.basis.x * 1.25 + Vector3.UP * 0.042, Vector3(2.56, 0.025, 0.32), queue.basis)
	for along: float in [-10, 16, 42]:
		var frame: Transform3D = _network.metro_frame(station.stop_m - along)
		_part(0, INK, frame * Vector3(7.8, 0.83, 0), Vector3(1.1, 0.3, 3.2), frame.basis)
		_part(0, METRO_LINE, frame * Vector3(8.3, 1.2, 0), Vector3(0.15, 0.7, 3.2), frame.basis)
		var light := OmniLight3D.new()
		light.position = frame * Vector3(6.0, 3.7, 0)
		light.light_color = Color("ffead0")
		light.light_energy = 2.2
		light.omni_range = 22.0
		light.shadow_enabled = false
		add_child(light)
	for along: float in [-7, 32]:
		var frame: Transform3D = _network.metro_frame(station.stop_m - along)
		var orientation := frame.basis * Basis(Vector3.UP, -PI * 0.5)
		_sign(station.label, frame * Vector3(9.75, 2.8, 0), Vector2(9.5, 1.25), orientation)
	for along: float in [-16, 46]:
		var frame: Transform3D = _network.metro_frame(station.stop_m - along)
		_sign(station.label, frame * Vector3(4.5, 4.21, 0), Vector2(4.9, 0.78), frame.basis)
		for x: float in [2.35, 6.65]:
			_part(0, STEEL, frame * Vector3(x, 5.05, 0), Vector3(0.04, 0.9, 0.04), frame.basis)


func _collision_box(center: Vector3, dimensions: Vector3, orientation: Basis, layer := CAMERA_MASK) -> void:
	var shape: BoxShape3D = _box_shapes.get(dimensions)
	if shape == null:
		shape = BoxShape3D.new()
		shape.size = dimensions
		_box_shapes[dimensions] = shape
	if layer == CAMERA_MASK:
		var cell := Vector2i(floori(center.x / CAMERA_CELL_SIZE), floori(center.z / CAMERA_CELL_SIZE))
		var camera_body: StaticBody3D = _camera_bodies.get(cell)
		if camera_body == null:
			camera_body = StaticBody3D.new()
			camera_body.name = "CameraClearance_%d_%d" % [cell.x, cell.y]
			camera_body.collision_layer = CAMERA_MASK
			camera_body.collision_mask = 0
			_camera_bodies[cell] = camera_body
		var owner_id := camera_body.create_shape_owner(camera_body)
		camera_body.shape_owner_set_transform(owner_id, Transform3D(orientation, center))
		camera_body.shape_owner_add_shape(owner_id, shape)
		var extent := orientation.x.abs() * (dimensions.x * 0.5) + orientation.y.abs() * (dimensions.y * 0.5) + orientation.z.abs() * (dimensions.z * 0.5)
		var box_aabb := AABB(center - extent, extent * 2.0)
		camera_bounds = box_aabb if not camera_bounds.has_volume() else camera_bounds.merge(box_aabb)
		return
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.transform = Transform3D(orientation, center)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)


func _rail_overpasses() -> void:
	for center: float in _network.OVERPASS_CENTRES:
		var span: float = _network.OVERPASS_HALF_LENGTH + _network.OVERPASS_APPROACH_LENGTH
		var first: float = center - span
		var last: float = center + span
		for index in ceili((last - first) / 4.0):
			var metres := first + index * 4.0 + 2.0
			var frame: Transform3D = _network.edge_frame(_network.OVERPASS_EDGE, metres)
			var deck := frame * Vector3(0, -0.50, 0)
			var dimensions := Vector3(5.5, 0.4, 4.8)
			_part(0, Color("9daba2"), deck, dimensions, frame.basis)
			_collision_box(deck, dimensions, frame.basis)
			for side: float in [-1.0, 1.0]:
				_part(0, STEEL, frame * Vector3(side * 2.6, 0.7, 0), Vector3(0.13, 0.10, 4.8), frame.basis)
				_part(0, Color("667c78"), frame * Vector3(side * 2.6, 0.30, 0), Vector3(0.13, 0.75, 0.15), frame.basis)
			var clear_of_trench := true
			var at := Vector2(frame.origin.x, frame.origin.z)
			for trench in _trench_polygons:
				if Geometry2D.is_point_in_polygon(at, trench):
					clear_of_trench = false
				for edge in trench.size():
					if at.distance_to(Geometry2D.get_closest_point_to_segment(at, trench[edge], trench[(edge + 1) % trench.size()])) < 4.0:
						clear_of_trench = false
			if clear_of_trench:
				var height := maxf(0.1, deck.y - 0.12)
				var support := Vector3(deck.x, -0.08 + height * 0.5, deck.z)
				var level_basis := Basis.looking_at((-frame.basis.z).slide(Vector3.UP).normalized(), Vector3.UP)
				var support_size := Vector3(5.2, height, 4.8)
				_part(0, Color("7b8b82"), support, support_size, level_basis)
				_collision_box(support, support_size, level_basis)


func _metro_light_strip(center: Vector3, dimensions: Vector3, orientation: Basis, tint: Color) -> void:
	if not _metro_glow_batches.has(tint):
		var cells: Dictionary[Vector2i, Array] = {}
		_metro_glow_batches[tint] = cells
	_store_track_part(_metro_glow_batches[tint], Transform3D(orientation * Basis.from_scale(dimensions), center))


func _flush_metro_lights() -> void:
	for tint: Color in _metro_glow_batches:
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = 0.65
		var mesh := BoxMesh.new()
		_flush_track_parts(_metro_glow_batches[tint], mesh, material, "MetroLightStrip", 160.0)
	_metro_glow_batches.clear()


func _add_stop_line(station_id: String) -> void:
	var line := MeshInstance3D.new()
	line.name = station_id.to_pascal_case() + "StopLine"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.6, 0.024, 0.27)
	line.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	line.material_override = material
	_stop_lines[station_id] = line
	add_child(line)


func update_stop_lines(network: RefCounted, reverse: bool) -> void:
	var extents := Vector2(network.front_extent, network.rear_extent)
	if extents == _stop_line_extents and reverse == _stop_line_reverse:
		return
	_stop_line_extents = extents
	_stop_line_reverse = reverse
	for station in network.stations:
		var offset: float = -network.rear_extent if reverse else network.front_extent
		var frame: Transform3D = network.edge_frame(station.edge, station.stop_m + offset)
		_stop_lines[station.id].transform = Transform3D(frame.basis, frame * Vector3(5.0, 0.312, 0))


func alight_point(station_id: String, door_position: Vector3) -> Vector3:
	for station in _network.stations:
		if station.id == station_id:
			var frame: Transform3D = _network.edge_frame(station.edge, station.stop_m)
			var local := frame.affine_inverse() * door_position
			return frame * Vector3(6.6, 0.30, local.z - 1.2)
	assert(false, "Unknown passenger station")
	return Vector3.ZERO


func _build_trench_polygons() -> void:
	for limits: Vector2 in [Vector2(_network.DESCENT_START - 2.0, _network.PORTAL_IN), Vector2(_network.PORTAL_OUT, _network.ASCENT_END + 2.0)]:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var count := ceili((limits.y - limits.x) / 2.0)
		for index in count + 1:
			var frame: Transform3D = _network.metro_frame(lerpf(limits.x, limits.y, float(index) / count))
			var a := frame * Vector3(-4.5, 0, 0)
			var b := frame * Vector3(4.5, 0, 0)
			left.append(Vector2(a.x, a.z))
			right.append(Vector2(b.x, b.z))
		right.reverse()
		left.append_array(right)
		_trench_polygons.append(left)


func _ocean_ring() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in _shore.size():
		var a := _shore[index]
		var b := _shore[(index + 1) % _shore.size()]
		for point: Vector2 in [a, b * 4.5, b, a, a * 4.5, b * 4.5]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(point.x, -1.45, point.y))
	var sea := MeshInstance3D.new()
	sea.name = "AlderSound"
	sea.mesh = surface.commit()
	var material := ShaderMaterial.new()
	material.shader = Water
	sea.material_override = material
	add_child(sea)
