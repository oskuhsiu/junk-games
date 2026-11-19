extends "res://scripts/course_scenery.gd"

const Layout = preload("res://scripts/port_alder_layout.gd")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const CHALK := Color("f5e5bd")
const SAGE := Color("95b49a")
const CORAL := Color("ca6650")
const OCHRE := Color("d5a24c")
const BRICK := Color("984d3d")
const ROOF := Color("753f38")
const SEA_GREEN := Color("427b74")
const WINDOW := Color("294c53")
const WOOD := Color("936846")
const LEAF := Color("477457")
const LEAF_LIGHT := Color("64855b")
const HOME_PAINTS := [CHALK, SAGE, SEA_GREEN, CORAL]

const CELL_SIZE := 96.0
const DETAIL_RANGE := 190.0

class CrashableFarmhouse extends StaticBody3D:
	const COLLAPSE_STRENGTH := 65000.0
	var broken := false
	var intact_visual: Node3D
	var rubble_visual: Node3D
	var intact_collision: CollisionShape3D
	var rubble_collisions: Array[CollisionShape3D] = []

	func apply_crash_impact(strength: float) -> void:
		if not broken and strength >= COLLAPSE_STRENGTH:
			_set_broken(true)

	func reset() -> void:
		if broken:
			_set_broken(false)

	func _set_broken(collapsed: bool) -> void:
		broken = collapsed
		intact_visual.visible = not broken
		rubble_visual.visible = broken
		intact_collision.set_deferred("disabled", broken)
		for collision: CollisionShape3D in rubble_collisions:
			collision.set_deferred("disabled", not broken)

var _pose := Transform3D.IDENTITY
var _near_detail := false
var _primitive_arrays: Dictionary[int, Array] = {}
var _cell_meshes: Dictionary[Vector3i, Dictionary] = {}


func build(track: Node3D) -> void:
	_track = track
	var lots: Array[Dictionary] = Layout.lots()
	var farmhouse: CrashableFarmhouse
	var farmhouse_lot: Dictionary
	for index in lots.size():
		var lot := lots[index]
		var point: Vector2 = lot.point
		var size: Vector3 = lot.size
		var variant: int = lot.variant
		_pose = Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(point.x, _track.ground_height(point), point.y))
		var body: StaticBody3D
		if point == Layout.CRASHABLE_FARMHOUSE_POINT and not track.for_flight:
			farmhouse = CrashableFarmhouse.new()
			farmhouse_lot = lot
			body = farmhouse
		else:
			body = StaticBody3D.new()
		body.name = "Building_%02d_%s" % [index, lot.kind]
		body.transform = _pose
		body.set_meta("kind", lot.kind)
		body.set_meta("footprint_size", size)
		_track.add_child(body)
		body.add_to_group("port_alder_buildings")
		if body == farmhouse:
			continue
		match lot.kind:
			"shop":
				_box_collision(body, size, Vector3.UP * size.y * 0.5)
				_shop(size, variant, body)
			"home":
				_box_collision(body, size, Vector3.UP * size.y * 0.5)
				_home(size, variant)
			"cannery":
				_box_collision(body, size, Vector3.UP * size.y * 0.5)
				_cannery(size, variant)
			"barn":
				_box_collision(body, size, Vector3.UP * size.y * 0.5)
				_barn(size)
			"market_hall":
				_box_collision(body, size, Vector3.UP * size.y * 0.5)
				_market_hall(size, body)
			"water_tower":
				_water_tower(size, body)
			"grain_silo":
				_silo(size, body, variant)
	_orchard()
	_district_sign()
	_wharf_crane()
	_airfield()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	_add_cell_meshes(_track, material)
	if farmhouse != null:
		_build_crashable_farmhouse(farmhouse, farmhouse_lot.size, farmhouse_lot.variant, material)
		track.road_objects_reset.connect(farmhouse.reset)
	_primitive_arrays.clear()


func _add_cell_meshes(parent: Node3D, material: StandardMaterial3D) -> void:
	for key: Vector3i in _cell_meshes:
		var cell: Dictionary = _cell_meshes[key]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cell.vertices
		arrays[Mesh.ARRAY_NORMAL] = cell.normals
		arrays[Mesh.ARRAY_COLOR] = cell.colors
		arrays[Mesh.ARRAY_INDEX] = cell.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance := MeshInstance3D.new()
		instance.name = "TownDetail_%d_%d" % [key.x, key.y] if key.z == 1 else "TownBuildings_%d_%d" % [key.x, key.y]
		instance.position = Vector3((key.x + 0.5) * CELL_SIZE, 0, (key.y + 0.5) * CELL_SIZE)
		instance.mesh = mesh
		instance.material_override = material
		if key.z == 1:
			instance.visibility_range_end = DETAIL_RANGE
			instance.visibility_range_end_margin = 15.0
		parent.add_child(instance)
	_cell_meshes.clear()


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	if not _primitive_arrays.has(kind):
		var primitive: PrimitiveMesh
		if kind == 0:
			primitive = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 4 if kind == 3 else 8
			cylinder.rings = 0
			cylinder.top_radius = 0.0 if kind == 4 else (0.37 if kind == 2 else 0.5)
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			primitive = cylinder
		_primitive_arrays[kind] = primitive.get_mesh_arrays()
	var transform := Transform3D(orientation * Basis.from_scale(size), center)
	_append_geometry(_primitive_arrays[kind], transform, tint)


func _append_geometry(source: Array, transform: Transform3D, tint: Color) -> void:
	var key := Vector3i(floori(transform.origin.x / CELL_SIZE), floori(transform.origin.z / CELL_SIZE), int(_near_detail))
	if not _cell_meshes.has(key):
		_cell_meshes[key] = {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}
	var cell: Dictionary = _cell_meshes[key]
	var vertices: PackedVector3Array = cell.vertices
	var normals: PackedVector3Array = cell.normals
	var colors: PackedColorArray = cell.colors
	var indices: PackedInt32Array = cell.indices
	var offset := vertices.size()
	var cell_origin := Vector3((key.x + 0.5) * CELL_SIZE, 0, (key.y + 0.5) * CELL_SIZE)
	var normal_basis := transform.basis.inverse().transposed()
	var source_vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	for index in source_vertices.size():
		vertices.append(transform * source_vertices[index] - cell_origin)
		normals.append((normal_basis * source_normals[index]).normalized())
		colors.append(tint)
	var source_indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for index in source_indices:
		indices.append(offset + index)
	cell.vertices = vertices
	cell.normals = normals
	cell.colors = colors
	cell.indices = indices


func _section(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	_part(kind, tint, _pose * center, size, _pose.basis * orientation)


func _strut(tint: Color, start: Vector3, finish: Vector3, thickness: float) -> void:
	_beam(tint, _pose * start, _pose * finish, thickness, thickness)


func _box_collision(body: StaticBody3D, size: Vector3, center: Vector3, orientation := Basis.IDENTITY) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(orientation, center)
	body.add_child(collision)
	return collision


func _cylinder_collision(body: StaticBody3D, diameter: float, height: float, center: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = diameter * 0.5
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	body.add_child(collision)


func _sign(text: String, center: Vector3, width: float, height: float, background: Color, ink := CHALK) -> void:
	_section(0, background, center, Vector3(width, height, 0.12))
	var label := Label3D.new()
	label.text = text
	label.font = SIGN_FONT
	label.font_size = 64
	label.pixel_size = minf(height * 0.72 / 64.0, width / maxf(text.length() * 36.0, 1.0))
	label.modulate = ink
	label.outline_size = 0
	label.no_depth_test = false
	label.visibility_range_end = DETAIL_RANGE
	label.visibility_range_end_margin = 15.0
	label.transform = Transform3D(_pose.basis, _pose * (center + Vector3(0, 0, 0.073)))
	_track.add_child(label)


func _window(center: Vector3, size: Vector2, shutter := false, orientation := Basis.IDENTITY) -> void:
	var previous_detail := _near_detail
	_near_detail = true
	_section(0, CHALK, center, Vector3(size.x + 0.25, size.y + 0.25, 0.12), orientation)
	_section(0, WINDOW, center + orientation * Vector3(0, 0, 0.075), Vector3(size.x, size.y, 0.10), orientation)
	_section(0, CHALK, center + orientation * Vector3(0, 0, 0.14), Vector3(0.08, size.y, 0.05), orientation)
	_section(0, CHALK, center + orientation * Vector3(0, 0, 0.14), Vector3(size.x, 0.08, 0.05), orientation)
	_section(0, CHALK, center + orientation * Vector3(0, -size.y * 0.5 - 0.17, 0.18), Vector3(size.x + 0.45, 0.15, 0.35), orientation)
	if shutter:
		for side: float in [-1.0, 1.0]:
			_section(0, SEA_GREEN, center + orientation * Vector3(side * (size.x * 0.5 + 0.41), 0, 0.02), Vector3(0.48, size.y + 0.21, 0.12), orientation)
	_near_detail = previous_detail


func _triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([a, b, c, a, c, b])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([normal, normal, normal, -normal, -normal, -normal])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 3, 4, 5])
	_append_geometry(arrays, _pose, tint)


func _gable(size: Vector3, tint: Color, rise: float) -> void:
	var angle := atan2(rise, size.x * 0.5)
	var slope_length := sqrt(pow(size.x * 0.5, 2) + rise * rise) + 0.5
	for side: float in [-1.0, 1.0]:
		_section(0, ROOF, Vector3(side * size.x * 0.25, size.y + rise * 0.5, 0), Vector3(slope_length, 0.23, size.z + 0.65), Basis(Vector3.BACK, -side * angle))
		_triangle(Vector3(-size.x * 0.5, size.y, side * size.z * 0.5), Vector3(size.x * 0.5, size.y, side * size.z * 0.5), Vector3(0, size.y + rise, side * size.z * 0.5), tint)
	_section(0, ROOF, Vector3(0, size.y + rise + 0.07, 0), Vector3(0.35, 0.23, size.z + 0.8))


func _shop(size: Vector3, variant: int, body: StaticBody3D) -> void:
	var colors := [CHALK, SAGE, CORAL, OCHRE]
	var tint: Color = colors[posmod(variant, colors.size())]
	var front := size.z * 0.5
	_section(0, tint, Vector3.UP * size.y * 0.5, size)
	_section(0, WINDOW, Vector3(0, 0.32, 0), Vector3(size.x + 0.03, 0.64, size.z + 0.03))
	_section(0, CHALK, Vector3(0, size.y, 0), Vector3(size.x + 0.42, 0.3, size.z + 0.42))
	_section(0, ROOF, Vector3(0, size.y + 0.22, 0), Vector3(size.x - 0.24, 0.15, size.z - 0.24))
	_near_detail = true
	for side: float in [-1.0, 1.0]:
		_section(0, CHALK, Vector3(side * (size.x * 0.5 - 0.22), size.y * 0.5, front + 0.07), Vector3(0.34, size.y, 0.22))
		_window(Vector3(side * size.x * 0.26, size.y * 0.72, front + 0.08), Vector2(1.45, 1.85))
		_section(0, CHALK, Vector3(side * size.x * 0.30, 1.66, front + 0.09), Vector3(size.x * 0.32, 2.14, 0.13))
		_section(0, WINDOW, Vector3(side * size.x * 0.30, 1.68, front + 0.17), Vector3(size.x * 0.29, 1.92, 0.11))
		_window(Vector3(side * (size.x * 0.5 + 0.08), size.y * 0.72, 0), Vector2(1.45, 1.85), false, Basis(Vector3.UP, side * PI * 0.5))
		_window(Vector3(side * size.x * 0.26, size.y * 0.72, -front - 0.08), Vector2(1.45, 1.85), false, Basis(Vector3.UP, PI))
	_section(0, WINDOW, Vector3(0, 1.30, front + 0.1), Vector3(1.36, 2.6, 0.17))
	_section(0, CHALK, Vector3(0.42, 1.17, front + 0.22), Vector3(0.09, 0.20, 0.08))
	var count := maxi(6, roundi(size.x / 0.7))
	for index in count:
		var stripe := CHALK if index % 2 == 0 else SEA_GREEN
		if variant % 2 == 1:
			stripe = CHALK if index % 2 == 0 else CORAL
		var x := -size.x * 0.5 + (index + 0.5) * size.x / count
		_section(0, stripe, Vector3(x, 3.62, front + 0.80), Vector3(size.x / count, 0.13, 1.68), Basis(Vector3.RIGHT, 0.11))
		_section(0, stripe, Vector3(x, 3.38, front + 1.62), Vector3(size.x / count, 0.42, 0.11))
	_section(0, CHALK, Vector3(0, 4.08, front + 0.09), Vector3(size.x, 0.20, 0.18))
	var names := ["ALDER FRUIT", "BAKERY", "GENERAL STORE", "POST OFFICE", "CAFÉ", "FRESH FRUIT"]
	if variant < 18 or variant % 4 == 0:
		_sign(names[posmod(variant, names.size())], Vector3(0, 4.57, front + 0.12), size.x * 0.86, 0.78, WINDOW)
	if variant % 6 == 0 or variant == 5:
		var counter := Vector3(-size.x * 0.28, 0.46, front + 0.68)
		_section(0, WOOD, counter, Vector3(2.9, 0.92, 0.86))
		_box_collision(body, Vector3(2.9, 0.92, 0.86), counter)
		for side: float in [-1.0, 1.0]:
			_section(0, CHALK, counter + Vector3(side * 1.35, 0.16, 0), Vector3(0.12, 0.65, 0.90))
			_section(0, CHALK, counter + Vector3(0, 0.16, side * 0.40), Vector3(2.75, 0.14, 0.08))
		for row in range(3):
			for column in range(8):
				var fruit := counter + Vector3((column - 3.5) * 0.30, 0.57, (row - 1) * 0.24)
				_section(1, OCHRE if column < 5 else CORAL, fruit, Vector3(0.25, 0.26, 0.25))
		_sign("FRESH FRUIT", counter + Vector3(0, -0.05, 0.48), 2.35, 0.40, SEA_GREEN)
	_near_detail = false


func _home(size: Vector3, variant: int) -> void:
	var tint: Color = HOME_PAINTS[posmod(variant, HOME_PAINTS.size())]
	var front := size.z * 0.5
	_section(0, tint, Vector3.UP * size.y * 0.5, size)
	_section(0, CHALK, Vector3(0, 0.20, 0), Vector3(size.x + 0.04, 0.40, size.z + 0.04))
	_gable(size, tint, size.x * 0.25)
	_near_detail = true
	for side: float in [-1.0, 1.0]:
		_window(Vector3(side * size.x * 0.29, size.y * 0.57, front + 0.08), Vector2(1.30, 1.52), true)
		_window(Vector3(side * (size.x * 0.5 + 0.08), size.y * 0.57, 0), Vector2(1.30, 1.52), true, Basis(Vector3.UP, side * PI * 0.5))
		_window(Vector3(side * size.x * 0.29, size.y * 0.57, -front - 0.08), Vector2(1.30, 1.52), false, Basis(Vector3.UP, PI))
	_section(0, CHALK, Vector3(0, 1.25, front + 0.07), Vector3(1.58, 2.5, 0.15))
	_section(0, WOOD, Vector3(0, 1.20, front + 0.16), Vector3(1.28, 2.4, 0.10))
	_section(0, OCHRE, Vector3(0.39, 1.11, front + 0.24), Vector3(0.12, 0.12, 0.08))
	_section(0, CHALK, Vector3(size.x * 0.27, size.y + size.x * 0.22, -size.z * 0.22), Vector3(0.76, 1.8, 0.90))
	_section(0, ROOF, Vector3(size.x * 0.27, size.y + size.x * 0.22 + 0.94, -size.z * 0.22), Vector3(0.93, 0.20, 1.05))
	_near_detail = false


func _build_crashable_farmhouse(farmhouse: CrashableFarmhouse, size: Vector3, variant: int, material: StandardMaterial3D) -> void:
	_pose = Transform3D.IDENTITY
	farmhouse.intact_visual = Node3D.new()
	farmhouse.intact_visual.name = "Intact"
	farmhouse.add_child(farmhouse.intact_visual)
	farmhouse.intact_collision = _box_collision(farmhouse, size, Vector3.UP * size.y * 0.5)
	_home(size, variant)
	_add_cell_meshes(farmhouse.intact_visual, material)

	farmhouse.rubble_visual = Node3D.new()
	farmhouse.rubble_visual.name = "Rubble"
	farmhouse.rubble_visual.hide()
	farmhouse.add_child(farmhouse.rubble_visual)
	var wall: Color = HOME_PAINTS[posmod(variant, HOME_PAINTS.size())]
	_add_farmhouse_rubble(farmhouse, wall, Vector3(-4.65, 0.83, 1.9), Vector3(1.65, 1.72, 3.15), Vector3(0.05, -0.10, -0.08))
	_add_farmhouse_rubble(farmhouse, CHALK, Vector3(-4.45, 0.34, -2.7), Vector3(1.74, 0.75, 2.8), Vector3(0.08, 0.16, -0.07))
	_add_farmhouse_rubble(farmhouse, ROOF, Vector3(-4.7, 1.20, -0.72), Vector3(2.25, 0.25, 4.5), Vector3(0.49, -0.08, 0.18))
	_add_farmhouse_rubble(farmhouse, WOOD, Vector3(-4.24, 0.37, 3.7), Vector3(0.25, 0.24, 2.4), Vector3(0.16, 0.25, 0.11))
	_add_farmhouse_rubble(farmhouse, wall, Vector3(4.68, 0.60, -2.15), Vector3(1.75, 1.36, 2.9), Vector3(-0.18, -0.2, -0.12))
	_add_farmhouse_rubble(farmhouse, CHALK, Vector3(4.50, 0.29, 2.49), Vector3(1.62, 0.64, 3.05), Vector3(0.13, 0.16, 0.15))
	_add_farmhouse_rubble(farmhouse, ROOF, Vector3(4.69, 0.92, 0.36), Vector3(2.38, 0.23, 4.05), Vector3(-0.32, 0.06, -0.16))
	_add_farmhouse_rubble(farmhouse, WOOD, Vector3(4.32, 0.52, -3.95), Vector3(0.27, 0.28, 2.0), Vector3(0.28, -0.4, 0.12))
	_add_cell_meshes(farmhouse.rubble_visual, material)
	farmhouse.add_to_group("port_alder_crashable_farmhouse")


func _add_farmhouse_rubble(farmhouse: CrashableFarmhouse, tint: Color, center: Vector3, size: Vector3, angles: Vector3) -> void:
	var orientation := Basis.from_euler(angles)
	_section(0, tint, center, size, orientation)
	var collision := _box_collision(farmhouse, size, center, orientation)
	collision.disabled = true
	farmhouse.rubble_collisions.append(collision)


func _cannery(size: Vector3, variant: int) -> void:
	var tint := BRICK if variant % 2 == 0 else SEA_GREEN
	var front := size.z * 0.5
	_section(0, tint, Vector3.UP * size.y * 0.5, size)
	_section(0, CHALK, Vector3(0, 0.35, 0), Vector3(size.x + 0.08, 0.7, size.z + 0.08))
	var bays := maxi(2, roundi(size.x / 8.0))
	var span := size.x / bays
	for index in bays:
		var x := -size.x * 0.5 + (index + 0.5) * span
		_near_detail = true
		_section(0, CHALK, Vector3(x, 2.4, front + 0.08), Vector3(span * 0.77, 4.8, 0.14))
		_section(0, WINDOW, Vector3(x, 2.3, front + 0.17), Vector3(span * 0.70, 4.6, 0.12))
		for stripe in range(1, 9):
			_section(0, SEA_GREEN, Vector3(x, stripe * 0.48, front + 0.26), Vector3(span * 0.70, 0.055, 0.05))
		_section(0, OCHRE, Vector3(x, 5.04, front + 0.19), Vector3(span * 0.83, 0.28, 0.18))
		_section(0, CHALK, Vector3(x, size.y - 1.1, front + 0.11), Vector3(span * 0.67, 0.88, 0.12))
		_section(0, WINDOW, Vector3(x, size.y - 1.1, front + 0.20), Vector3(span * 0.61, 0.66, 0.10))
		_near_detail = false
		var rise := 2.0
		var slope := atan2(rise, span)
		_section(0, ROOF, Vector3(x, size.y + rise * 0.5, 0), Vector3(sqrt(span * span + rise * rise), 0.20, size.z + 0.40), Basis(Vector3.BACK, slope))
		_section(0, WINDOW, Vector3(x + span * 0.5 - 0.12, size.y + rise * 0.5, 0), Vector3(0.16, rise, size.z))
		for side: float in [-1.0, 1.0]:
			_triangle(Vector3(x - span * 0.5, size.y, side * front), Vector3(x + span * 0.5, size.y, side * front), Vector3(x + span * 0.5, size.y + rise, side * front), tint)
	if variant % 4 == 0:
		_sign("ALDER CANNERY" if variant % 8 == 0 else "PACKING HOUSE", Vector3(0, size.y * 0.70, front + 0.32), minf(size.x * 0.8, 16.0), 1.15, OCHRE, WINDOW)


func _barn(size: Vector3) -> void:
	var front := size.z * 0.5
	_section(0, BRICK, Vector3.UP * size.y * 0.5, size)
	_gable(size, BRICK, size.x * 0.38)
	_near_detail = true
	for side: float in [-1.0, 1.0]:
		_section(0, CHALK, Vector3(side * (size.x * 0.5 - 0.13), size.y * 0.5, front + 0.08), Vector3(0.25, size.y, 0.16))
	_section(0, CHALK, Vector3(0, 2.3, front + 0.1), Vector3(size.x * 0.58 + 0.3, 4.6, 0.20))
	_section(0, WINDOW, Vector3(0, 2.16, front + 0.23), Vector3(size.x * 0.58, 4.32, 0.14))
	_section(0, CHALK, Vector3(0, 2.16, front + 0.33), Vector3(0.16, 4.32, 0.10))
	for side: float in [-1.0, 1.0]:
		_strut(CHALK, Vector3(0, 0.1, front + 0.34), Vector3(side * size.x * 0.28, 4.25, front + 0.34), 0.15)
	_window(Vector3(0, size.y + size.x * 0.12, front + 0.10), Vector2(1.7, 1.1))
	_sign("ALDER ORCHARDS", Vector3(0, size.y * 0.78, front + 0.18), size.x * 0.77, 0.95, CHALK, WINDOW)
	_near_detail = false


func _market_hall(size: Vector3, body: StaticBody3D) -> void:
	var front := size.z * 0.5
	_section(0, OCHRE, Vector3.UP * size.y * 0.5, size)
	_section(0, CHALK, Vector3(0, 0.38, 0), Vector3(size.x + 0.08, 0.76, size.z + 0.08))
	_gable(size, OCHRE, size.x * 0.16)
	for index in range(5):
		var x := (index - 2) * size.x * 0.18
		_window(Vector3(x, 2.7, front + 0.11), Vector2(size.x * 0.125, 3.5))
	_section(0, WINDOW, Vector3(0, 1.8, front + 0.25), Vector3(2.3, 3.6, 0.18))
	_sign("PORT ALDER MARKET", Vector3(0, size.y * 0.79, front + 0.20), size.x * 0.85, 1.25, WINDOW)
	var tower_width := minf(6.2, size.x * 0.29)
	var tower_height := 8.6
	var tower_center := Vector3(0, size.y + tower_height * 0.5, -size.z * 0.18)
	var tower_size := Vector3(tower_width, tower_height, tower_width)
	_section(0, OCHRE, tower_center, tower_size)
	_box_collision(body, tower_size, tower_center)
	_section(0, CHALK, tower_center + Vector3.UP * (tower_height * 0.5 - 0.15), Vector3(tower_width + 0.5, 0.3, tower_width + 0.5))
	_section(4, SEA_GREEN, tower_center + Vector3.UP * (tower_height * 0.5 + 2.1), Vector3(tower_width + 1.25, 4.0, tower_width + 1.25))
	var clock := tower_center + Vector3(0, 1.9, tower_width * 0.5 + 0.12)
	_section(1, WINDOW, clock, Vector3(3.72, 0.16, 3.72), Basis(Vector3.RIGHT, PI * 0.5))
	_section(1, CHALK, clock + Vector3(0, 0, 0.11), Vector3(3.35, 0.15, 3.35), Basis(Vector3.RIGHT, PI * 0.5))
	for index in range(12):
		var angle := TAU * index / 12.0
		var direction := Vector3(sin(angle), cos(angle), 0)
		_strut(WINDOW, clock + direction * 1.37 + Vector3(0, 0, 0.22), clock + direction * 1.54 + Vector3(0, 0, 0.22), 0.10)
	_strut(WINDOW, clock + Vector3(0, 0, 0.26), clock + Vector3(0, 1.20, 0.26), 0.13)
	_strut(WINDOW, clock + Vector3(0, 0, 0.27), clock + Vector3(0.81, -0.43, 0.27), 0.18)


func _water_tower(size: Vector3, body: StaticBody3D) -> void:
	var tank_height := size.y * 0.32
	var leg_height := size.y - tank_height
	var half_span := size.x * 0.34
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var center := Vector3(x * half_span, leg_height * 0.5, z * half_span)
			_section(0, WINDOW, center, Vector3(0.46, leg_height, 0.46))
			_box_collision(body, Vector3(0.46, leg_height, 0.46), center)
			_section(0, CHALK, Vector3(center.x, 0.19, center.z), Vector3(0.92, 0.38, 0.92))
			_box_collision(body, Vector3(0.92, 0.38, 0.92), Vector3(center.x, 0.19, center.z))
	for side: float in [-1.0, 1.0]:
		_strut(WINDOW, Vector3(-half_span, leg_height * 0.42, side * half_span), Vector3(half_span, leg_height * 0.93, side * half_span), 0.21)
		_strut(WINDOW, Vector3(half_span, leg_height * 0.42, side * half_span), Vector3(-half_span, leg_height * 0.93, side * half_span), 0.21)
	var tank_center := Vector3.UP * (leg_height + tank_height * 0.5)
	_section(1, SEA_GREEN, tank_center, Vector3(size.x, tank_height, size.x))
	_cylinder_collision(body, size.x, tank_height, tank_center)
	for level: float in [leg_height + 0.18, size.y - 0.18]:
		_section(1, CHALK, Vector3.UP * level, Vector3(size.x + 0.1, 0.20, size.x + 0.1))
	_section(4, WINDOW, Vector3.UP * (size.y + size.x * 0.15), Vector3(size.x + 0.35, size.x * 0.3, size.x + 0.35))
	_sign("ALDER", tank_center + Vector3(0, 0, size.x * 0.51), size.x * 0.76, tank_height * 0.38, SEA_GREEN)


func _silo(size: Vector3, body: StaticBody3D, variant: int) -> void:
	var diameter := minf(size.x * 0.46, size.z)
	for side: float in [-1.0, 1.0]:
		var x := side * size.x * 0.25
		var tint := CHALK if variant % 2 == 0 else SAGE
		_section(1, tint, Vector3(x, size.y * 0.5, 0), Vector3(diameter, size.y, diameter))
		_cylinder_collision(body, diameter, size.y, Vector3(x, size.y * 0.5, 0))
		for level in range(1, 5):
			_section(1, SEA_GREEN, Vector3(x, size.y * level / 5.0, 0), Vector3(diameter + 0.05, 0.14, diameter + 0.05))
		_section(4, ROOF, Vector3(x, size.y + diameter * 0.16, 0), Vector3(diameter + 0.34, diameter * 0.32, diameter + 0.34))
		_sign("ALDER", Vector3(x, size.y * 0.65, diameter * 0.51), diameter * 0.72, 1.1, SEA_GREEN)


func _orchard() -> void:
	const TreeBody = preload("res://scripts/fellable_tree.gd")
	_pose = Transform3D.IDENTITY
	var stand := TreeBody.Stand.new(_track, CELL_SIZE)
	var trees: PackedVector2Array = Layout.orchard_trees()
	for index in trees.size():
		var point := trees[index]
		var origin := Vector3(point.x, _track.ground_height(point), point.y)
		var height := 5.1 + float(index % 3) * 0.35
		var trunk: StaticBody3D
		var draw: Callable
		if _track.for_flight:
			trunk = StaticBody3D.new()
			trunk.position = origin
			_track.add_child(trunk)
			_cylinder_collision(trunk, 0.36, 3.7, Vector3.UP * 1.85)
			draw = _section
		else:
			var tree := TreeBody.new()
			tree.plant(_track, &"orchard", origin, 0.36, 3.7, 16500.0 + (height - 5.1) * 5000.0)
			trunk = tree
			draw = func(kind: int, tint: Color, center: Vector3, size: Vector3):
				stand.orchard_part(tree, kind, tint, center, size, DETAIL_RANGE if _near_detail else 0.0)
		trunk.name = "OrchardTree%02d" % index
		trunk.add_to_group("port_alder_tree_trunks")
		draw.call(1, WOOD, origin + Vector3.UP * 1.85, Vector3(0.36, 3.7, 0.36))
		draw.call(2, LEAF, origin + Vector3.UP * height, Vector3(4.9, 3.3, 4.9))
		draw.call(2, LEAF_LIGHT, origin + Vector3(-0.67, height + 0.65, 0.18), Vector3(3.7, 2.7, 3.7))
		_near_detail = true
		for fruit in range(3):
			var angle := float(fruit) * TAU / 3.0 + float(index)
			draw.call(1, OCHRE, origin + Vector3(cos(angle) * 2.15, height - 0.30 + fruit * 0.40, sin(angle) * 2.15), Vector3(0.35, 0.36, 0.35))
		_near_detail = false
	stand.finish()


func _district_sign() -> void:
	_pose = Transform3D(Basis.IDENTITY, Vector3(12.8, 0, 12.4))
	var post := StaticBody3D.new()
	post.name = "MarketDirectionPost"
	post.transform = _pose
	_track.add_child(post)
	post.add_to_group("port_alder_street_furniture")
	_section(1, WINDOW, Vector3(0, 2.25, 0), Vector3(0.24, 4.50, 0.24))
	_cylinder_collision(post, 0.24, 4.50, Vector3(0, 2.25, 0))
	_section(0, CHALK, Vector3(0, 0.16, 0), Vector3(0.48, 0.32, 0.48))
	_box_collision(post, Vector3(0.48, 0.32, 0.48), Vector3(0, 0.16, 0))
	for back: bool in [false, true]:
		_pose.basis = Basis(Vector3.UP, PI if back else 0.0)
		_sign("ORCHARD  >" if back else "<  ORCHARD", Vector3(0, 4.09, 0.085), 5.8, 0.66, SEA_GREEN)
		_sign("<  CANNERY" if back else "CANNERY  >", Vector3(0, 3.34, 0.085), 5.8, 0.66, WINDOW)
	for level: float in [3.34, 4.09]:
		_box_collision(post, Vector3(5.8, 0.66, 0.29), Vector3(0, level, 0))


func _airfield() -> void:
	_pose = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(82, 0, -294.5))
	var hangar := StaticBody3D.new()
	hangar.name = "AlderHangar"
	hangar.transform = _pose
	_track.add_child(hangar)
	hangar.add_to_group("port_alder_buildings")
	var size := Vector3(24, 7.8, 18)
	var roof_rise := 2.5
	_box_collision(hangar, size, Vector3.UP * size.y * 0.5)
	var roof := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for end: float in [-1.0, 1.0]:
		var z := end * size.z * 0.5
		corners.append_array(PackedVector3Array([
			Vector3(-size.x * 0.5, size.y, z),
			Vector3(size.x * 0.5, size.y, z),
			Vector3(0, size.y + roof_rise, z)
		]))
	roof.points = corners
	var roof_collision := CollisionShape3D.new()
	roof_collision.shape = roof
	hangar.add_child(roof_collision)
	_section(0, SAGE, Vector3.UP * size.y * 0.5, size)
	_section(0, SEA_GREEN, Vector3(0, 0.5, 0), Vector3(24.06, 1, 18.06))
	_gable(size, SAGE, roof_rise)
	_section(0, CHALK, Vector3(0, 3.55, 9.04), Vector3(20.2, 7.1, 0.12))
	_section(0, SEA_GREEN, Vector3(0, 3.42, 9.13), Vector3(19.7, 6.84, 0.13))
	for panel in range(1, 8):
		_section(0, WINDOW, Vector3(-9.85 + panel * 2.4625, 3.42, 9.21), Vector3(0.09, 6.8, 0.08))
	for side: float in [-1.0, 1.0]:
		_window(Vector3(side * 7.3, 5.8, 9.24), Vector2(3, 0.85))
	_sign("ALDER AIRFIELD", Vector3(0, 7.52, 9.14), 10.4, 1.1, WINDOW)

	_pose = Transform3D(Basis.IDENTITY, Vector3(-22, 0, -300))
	var mast := StaticBody3D.new()
	mast.name = "AirfieldWindsock"
	mast.transform = _pose
	_track.add_child(mast)
	mast.add_to_group("port_alder_landmarks")
	_cylinder_collision(mast, 0.20, 8.9, Vector3.UP * 4.45)
	_cylinder_collision(mast, 1.3, 0.46, Vector3.UP * 0.23)
	_section(1, CHALK, Vector3.UP * 0.23, Vector3(1.3, 0.46, 1.3))
	_section(1, WINDOW, Vector3.UP * 4.45, Vector3(0.20, 8.9, 0.20))
	var sock := Basis(Vector3.UP, -0.35) * Basis(Vector3.FORWARD, 1.72)
	var fabric := CylinderMesh.new()
	fabric.height = 1.0
	fabric.radial_segments = 8
	fabric.rings = 0
	fabric.cap_top = false
	fabric.cap_bottom = false
	fabric.flip_faces = true
	for stripe in 5:
		fabric.bottom_radius = 0.88 - stripe * 0.135
		fabric.top_radius = fabric.bottom_radius - 0.135
		var center := _pose.origin + Vector3.UP * 8.9 + sock.y * (stripe + 0.5) * 0.83
		var pose := Transform3D(sock.scaled_local(Vector3(1, 0.83, 1)), center)
		var tint := CORAL if stripe % 2 == 0 else CHALK
		_append_geometry(fabric.get_mesh_arrays(), pose, tint)
		fabric.flip_faces = false
		_append_geometry(fabric.get_mesh_arrays(), pose, tint)
		fabric.flip_faces = true

	_pose = Transform3D(Basis.IDENTITY, Vector3(-14, 0, -281))
	var signpost := StaticBody3D.new()
	signpost.name = "AirfieldDirectionPost"
	signpost.transform = _pose
	_track.add_child(signpost)
	signpost.add_to_group("port_alder_street_furniture")
	for x: float in [-2.8, 2.8]:
		var center := Vector3(x, 1.35, 0)
		var post_size := Vector3(0.18, 2.7, 0.18)
		_section(0, WINDOW, center, post_size)
		_box_collision(signpost, post_size, center)
	_box_collision(signpost, Vector3(7.6, 1.04, 0.25), Vector3(0, 2.55, 0))
	_sign("ALDER AIRFIELD", Vector3(0, 2.55, 0.065), 7.6, 1.04, WINDOW)
	_pose.basis = Basis(Vector3.UP, PI)
	_sign("TOWN", Vector3(0, 2.55, 0.065), 7.6, 1.04, OCHRE, WINDOW)


func _wharf_crane() -> void:
	_pose = Transform3D(Basis.IDENTITY, Vector3(522, 0, -24))
	var crane := StaticBody3D.new()
	crane.name = "AlderWharfCrane"
	crane.transform = _pose
	_track.add_child(crane)
	crane.add_to_group("port_alder_landmarks")
	_section(0, CHALK, Vector3(0, 0.55, 0), Vector3(8, 1.1, 8))
	_box_collision(crane, Vector3(8, 1.1, 8), Vector3(0, 0.55, 0))
	_section(0, OCHRE, Vector3(0, 11.0, 0), Vector3(2.4, 20, 2.4))
	_box_collision(crane, Vector3(2.4, 20, 2.4), Vector3(0, 11.0, 0))
	_section(0, WINDOW, Vector3(0, 21.4, 0), Vector3(5.1, 1.6, 4.5))
	_section(0, OCHRE, Vector3(1.1, 23.0, 0), Vector3(3.2, 2.1, 3.2))
	_section(0, WINDOW, Vector3(1.1, 23.1, 1.64), Vector3(2.5, 1.25, 0.12))
	for side: float in [-1.0, 1.0]:
		_strut(WINDOW, Vector3(side * 1.27, 1.2, 1.27), Vector3(side * 1.27, 20.9, 1.27), 0.19)
		for level in range(5):
			var y := 1.4 + level * 3.8
			_strut(WINDOW, Vector3(-1.28, y, side * 1.28), Vector3(1.28, y + 3.6, side * 1.28), 0.16)
	var boom_start := Vector3(-1.0, 23.0, 0)
	var boom_tip := Vector3(-9.0, 32.0, -28.0)
	_strut(OCHRE, boom_start, boom_tip, 0.52)
	_strut(OCHRE, boom_start + Vector3(0, 1.65, 0), boom_tip + Vector3(0, 0.6, 0), 0.35)
	for index in range(8):
		var a := boom_start.lerp(boom_tip, index / 8.0)
		var b := boom_start.lerp(boom_tip, (index + 1) / 8.0)
		_strut(WINDOW, a, b + Vector3.UP * lerpf(1.65, 0.6, (index + 1) / 8.0), 0.18)
	_strut(WINDOW, boom_tip, boom_tip + Vector3.DOWN * 21.0, 0.075)
	_section(0, OCHRE, boom_tip + Vector3.DOWN * 21.2, Vector3(0.78, 0.6, 0.55))
	_strut(OCHRE, Vector3(0, 23.1, 0), Vector3(2.5, 23.3, 8.0), 0.5)
	_section(0, WINDOW, Vector3(2.2, 22.4, 7.2), Vector3(4.1, 2.4, 3.2))
