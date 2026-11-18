extends RefCounted

const Water = preload("res://scripts/course_water.gdshader")
const IVORY := Color("fff1cf")
const PETROL := Color("182d35")
const RED := Color("e94c34")
const GOLD := Color("f4b94e")
const TEAL := Color("177980")
const LAPIS := Color("315b88")

var _track: Node3D
var _layout_scale := Vector3.ONE
var _batches: Dictionary = {}
var _terrain_surfaces: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func build(track: Node3D) -> void:
	_track = track
	_rng.seed = 4027
	if track.course_index == 0:
		_breakwater()
	else:
		_layout_scale = Vector3(0.84, 1, 0.84)
		_red_mesa()
		_layout_scale = Vector3.ONE
	_road_signs()
	for key: String in _terrain_surfaces:
		var surface: Dictionary = _terrain_surfaces[key]
		_track._mesh(key, surface.vertices, surface.normals, surface.material)
	for key: Vector2i in _batches:
		var batch: Dictionary = _batches[key]
		_track._multimesh("Scenery", batch.mesh, batch.transforms, batch.material)


func _part(kind: int, tint: Color, center: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	var key := Vector2i(kind, tint.to_rgba32())
	if not _batches.has(key):
		var primitive: Mesh
		if kind == 0:
			primitive = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 4 if kind == 3 else 8
			cylinder.top_radius = 0.0 if kind == 4 else (0.37 if kind == 2 else 0.5)
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			primitive = cylinder
		var transforms: Array[Transform3D] = []
		_batches[key] = {
			"transforms": transforms,
			"mesh": primitive,
			"material": _track._material(tint.to_html(), tint)
		}
	_batches[key].transforms.append(Transform3D(Basis.from_scale(_layout_scale) * orientation * Basis.from_scale(size), center * _layout_scale))


func _beam(tint: Color, start: Vector3, end: Vector3, width: float, depth: float, kind := 0) -> void:
	var direction := end - start
	var orientation := Basis(Quaternion(Vector3.UP, direction.normalized()))
	_part(kind, tint, (start + end) * 0.5, Vector3(width, direction.length(), depth), orientation)


func _landform(label: String, center: Vector3, outline: PackedVector2Array, levels: Array[Vector2], colors: Array[Color]) -> void:
	for level in range(1, levels.size()):
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var lower := levels[level - 1]
		var upper := levels[level]
		for index in range(outline.size()):
			var point := outline[index]
			var next := outline[(index + 1) % outline.size()]
			var a := (center + Vector3(point.x * lower.x, lower.y, point.y * lower.x)) * _layout_scale
			var b := (center + Vector3(next.x * lower.x, lower.y, next.y * lower.x)) * _layout_scale
			var c := (center + Vector3(next.x * upper.x, upper.y, next.y * upper.x)) * _layout_scale
			var d := (center + Vector3(point.x * upper.x, upper.y, point.y * upper.x)) * _layout_scale
			_track._quad(vertices, normals, a, b, c, d)
		var color := colors[level - 1]
		_terrain_surface(label, vertices, normals, color)
	var top: Vector2 = levels.back()
	var cap_vertices := PackedVector3Array()
	var cap_normals := PackedVector3Array()
	for index in range(outline.size()):
		var point := outline[index] * top.x
		var next := outline[(index + 1) % outline.size()] * top.x
		cap_vertices.append_array(PackedVector3Array([
			(center + Vector3(0, top.y, 0)) * _layout_scale, (center + Vector3(next.x, top.y, next.y)) * _layout_scale,
			(center + Vector3(point.x, top.y, point.y)) * _layout_scale
		]))
		cap_normals.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]))
	var cap_color: Color = colors.back()
	_terrain_surface(label + "Top", cap_vertices, cap_normals, cap_color)


func _terrain_surface(label: String, vertices: PackedVector3Array, normals: PackedVector3Array, color: Color) -> void:
	var key := label + "_" + color.to_html(false)
	if not _terrain_surfaces.has(key):
		_terrain_surfaces[key] = {
			"vertices": PackedVector3Array(),
			"normals": PackedVector3Array(),
			"material": _track._material(color.to_html(), color)
		}
	_terrain_surfaces[key].vertices.append_array(vertices)
	_terrain_surfaces[key].normals.append_array(normals)


func _outcrop(label: String, center: Vector3, width: float, depth: float, height: float, coastal: bool) -> void:
	var outline := PackedVector2Array()
	for index in range(9):
		var angle := -TAU * index / 9.0
		var radius := _rng.randf_range(0.83, 1.16)
		outline.append(Vector2(cos(angle) * width * radius, sin(angle) * depth * radius))
	var colors: Array[Color]
	colors.assign([
		Color("516772"), Color("a77464"), Color("7f7467"), Color("b59b76"), Color("526f53")
	] if coastal else [
		Color("633b4e"), Color("a45449"), Color("da7953"), Color("8e4b4d"), Color("de9262")
	])
	_landform(label, center, outline, [
		Vector2(1.0, -0.2), Vector2(0.81, height * 0.19), Vector2(0.76, height * 0.29),
		Vector2(0.58, height * 0.80), Vector2(0.54, height)
	], colors)


func _breakwater() -> void:
	var ocean := ShaderMaterial.new()
	ocean.shader = Water
	_track._box("TurquoiseSound", Vector3(1800, 0.40, 1600), Vector3(0, -5.2, 0), ocean)
	_landform("BreakwaterPeninsula", Vector3.ZERO, PackedVector2Array([
		Vector2(-239, 99), Vector2(-195, 97), Vector2(-159, 107), Vector2(-69, 109),
		Vector2(37, 106), Vector2(106, 110), Vector2(146, 124), Vector2(197, 119),
		Vector2(229, 63), Vector2(231, -48), Vector2(194, -102), Vector2(103, -130),
		Vector2(-38, -127), Vector2(-141, -140), Vector2(-210, -115), Vector2(-232, -42)
	]), [Vector2(1.05, -6), Vector2(1.02, -2), Vector2(1, -0.045)], [
		Color("57727b"), Color("9ba68a"), Color("a2b080")
	])
	for island: Vector3 in [Vector3(-181, -5.2, 206), Vector3(-45, -5.2, 193),
			Vector3(231, -5.2, 167), Vector3(309, -5.2, 109), Vector3(50, -5.2, -208)]:
		_outcrop("SeaStack", island, _rng.randf_range(27, 44), _rng.randf_range(18, 31), _rng.randf_range(13, 31), true)
	_outcrop("HarbourCliff", Vector3(-198, -0.04, -13), 17, 17, 16, true)
	_outcrop("BeaconSkerry", Vector3(161, -5.3, 153), 22, 14, 8.3, true)
	_lighthouse(Vector3(161, 3, 153), 0.85)
	_lighthouse(Vector3(-45, 9.0, 193), 0.63)
	_part(0, Color("9b8678"), Vector3(35, -1.25, 109), Vector3(69, 2.5, 9))
	for index in range(7):
		var x := -45.0 + index * 17
		var facade: Color = [IVORY, Color("f6c778"), Color("dc806d"), Color("9bd1be")][index % 4]
		_harbour_house(Vector3(x, 0, 61.5 + sin(index * 1.6) * 2.0), facade, 4.5 + (index % 3) * 0.65)
	for index in range(9):
		var x := -157.0 + index * 39.0
		var z := 132.0 + (index % 3) * 21.0
		_sailboat(Vector3(x, -4.6, z), [RED, IVORY, GOLD][index % 3], index * 2.24)
	for index in range(14):
		var x := 12 + index * 4.7
		_part(1, PETROL, Vector3(x, -2.8, 114), Vector3(0.6, 5.6, 0.6))
		_part(1, IVORY, Vector3(x, 0.2, 114), Vector3(0.65, 0.35, 0.65))
	for location: Vector3 in [Vector3(-98, 0, 64), Vector3(-132, 0, 39), Vector3(-134, 0, -30),
			Vector3(-107, 0, -29), Vector3(-93, 0, -36), Vector3(-116, 0, 20), Vector3(89, 0, -26),
			Vector3(107, 0, -31), Vector3(91, 0, 66), Vector3(114, 0, 57), Vector3(121, 0, 51)]:
		if _clear_of_road(location, 15.5):
			_cypress(location, _rng.randf_range(4.0, 8.0))

	_harbour_works(Vector3(118, 0, -18))
	_grove(Vector3(-105, 0, -5), 3)
	_grove(Vector3(31, 0, -33), 2)
	_pennant_string(_track.track_length * 0.09, -1.0)
	_pennant_string(_track.track_length * 0.33, 1.0)
	_pennant_string(_track.track_length * 0.85, -1.0)


func _harbour_works(origin: Vector3) -> void:
	_harbour_house(origin + Vector3(4, 0, -11), TEAL, 5.6)
	_harbour_house(origin + Vector3(-9, 0, -11), IVORY, 4.6)
	_part(0, Color("b59b76"), origin + Vector3(0, 0.03, 2), Vector3(24, 0.16, 15))
	for side: float in [-1.0, 1.0]:
		var foot := origin + Vector3(side * 2.6, 0.14, -0.3)
		_part(0, PETROL, foot + Vector3.UP * 0.25, Vector3(2.4, 0.5, 4.1))
		_beam(RED, foot, origin + Vector3(side * 1.25, 11.3, -0.3), 0.5, 0.51)
		_beam(RED, foot + Vector3(0, 0, -1.7), origin + Vector3(side * 1.25, 10.4, -0.3), 0.36, 0.34)
	_part(0, PETROL, origin + Vector3(0, 11.3, -0.3), Vector3(3.6, 0.7, 2.4))
	_beam(RED, origin + Vector3(0, 11.6, -4.3), origin + Vector3(0, 13.1, 9.5), 0.42, 0.71)
	_beam(IVORY, origin + Vector3(0, 11.7, -3.3), origin + Vector3(0, 15.1, 1.2), 0.15, 0.15)
	_beam(IVORY, origin + Vector3(0, 15.1, 1.2), origin + Vector3(0, 13.08, 9.0), 0.15, 0.15)
	_beam(PETROL, origin + Vector3(0, 12.95, 8.3), origin + Vector3(0, 7.8, 8.3), 0.065, 0.065)
	_part(0, GOLD, origin + Vector3(0, 7.22, 8.3), Vector3(3.0, 1.05, 1.65))
	for index in range(6):
		var x := (index % 3 - 1) * 2.9 - 6.5
		var z := 5.5 + floorf(index / 3.0) * 2.1
		var tint: Color = [RED, LAPIS, GOLD][index % 3]
		_part(0, tint, origin + Vector3(x, 0.84, z), Vector3(2.75, 1.48, 1.8))


func _grove(center: Vector3, rows: int) -> void:
	for row in range(rows):
		for tree in range(6):
			var point := center + Vector3(5.1 * (tree - 2.5), 0, 6.1 * (row - (rows - 1) * 0.5))
			point += Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.1, 1.1))
			if not _clear_of_road(point, 13):
				continue
			var height := _rng.randf_range(3.0, 9.1)
			if tree % 3 == 0:
				_cypress(point, height)
			else:
				_part(1, Color("805f4e"), point + Vector3.UP * height * 0.18, Vector3(0.42, height * 0.36, 0.42))
				_part(2, Color("467255"), point + Vector3.UP * height * 0.66, Vector3(4.1, height * 0.75, 3.8))
				_part(4, Color("648d55"), point + Vector3.UP * height * 1.02, Vector3(3.15, height * 0.48, 2.95))


func _pennant_string(distance: float, side: float) -> void:
	var center: Transform3D = _track._local_transform(distance)
	var start := center * Vector3(side * 12.8, 5.5, -9)
	var end := center * Vector3(side * 12.8, 5.5, 9)
	for index in range(13):
		var sample := start.lerp(end, index / 12.0)
		sample.y = 0
		if not _clear_of_road(sample, 10.4):
			return
	for top in [start, end]:
		_beam(IVORY, Vector3(top.x, 0, top.z), top, 0.18, 0.18, 1)
		_part(1, RED, top, Vector3(0.26, 0.23, 0.26))
	for index in range(12):
		var from := index / 12.0
		var to := (index + 1.0) / 12.0
		var a := start.lerp(end, from) - Vector3.UP * sin(from * PI) * 0.73
		var b := start.lerp(end, to) - Vector3.UP * sin(to * PI) * 0.73
		_beam(PETROL, a, b, 0.039, 0.039)
		var tint: Color = [RED, IVORY, GOLD, TEAL][index % 4]
		var c := (a + b) * 0.5 - Vector3.UP * 0.58 + center.basis.x * 0.17
		var left := a.lerp(b, 0.12)
		var right := a.lerp(b, 0.75)
		var normal := (right - left).cross(c - left).normalized()
		_terrain_surface("Pennants", PackedVector3Array([left, c, right, left, right, c]),
			PackedVector3Array([normal, normal, normal, -normal, -normal, -normal]), tint)


func _harbour_house(origin: Vector3, tint: Color, height: float) -> void:
	_part(0, tint, origin + Vector3(0, height * 0.5, 0), Vector3(12.4, height, 7))
	for side: float in [-1.0, 1.0]:
		var roof := Basis(Vector3.RIGHT, side * 0.43)
		_part(0, Color("a44739"), origin + Vector3(0, height + 0.71, side * 1.85), Vector3(13.1, 0.34, 4.4), roof)
	for window in range(3):
		var x := (window - 1) * 3.5
		_part(0, IVORY, origin + Vector3(x, height * 0.67, 3.53), Vector3(1.24, 1.55, 0.12))
		_part(0, TEAL, origin + Vector3(x, height * 0.67, 3.62), Vector3(0.89, 1.14, 0.11))
	_part(0, PETROL, origin + Vector3(0, 0.9, 3.56), Vector3(1.3, 1.8, 0.14))


func _cypress(origin: Vector3, height: float) -> void:
	_part(1, Color("805f4e"), origin + Vector3.UP * 1.3, Vector3(0.46, 2.6, 0.46))
	_part(2, Color("326454"), origin + Vector3.UP * (height * 0.5 + 1.2), Vector3(2.3, height, 2.3))
	_part(4, Color("3b7560"), origin + Vector3.UP * (height + 1.35), Vector3(1.7, 2.6, 1.7))


func _lighthouse(origin: Vector3, size := 1.0) -> void:
	for index in range(6):
		var width := 7.2 - index * 0.48
		var tint := IVORY if index % 2 == 0 else RED
		_part(1, tint, origin + Vector3.UP * (index * 2.55 + 1.275) * size, Vector3(width, 2.57, width) * size)
	_part(1, PETROL, origin + Vector3.UP * 15.45 * size, Vector3(5.9, 0.42, 5.9) * size)
	_part(1, GOLD, origin + Vector3.UP * 16.6 * size, Vector3(3.6, 2.2, 3.6) * size)
	for index in range(8):
		var angle := TAU * index / 8.0
		var offset := Vector3(sin(angle) * 1.79, 16.6, cos(angle) * 1.79)
		_part(0, PETROL, origin + offset * size, Vector3(0.17, 2.3, 0.17) * size)
	_part(4, RED, origin + Vector3.UP * 18.9 * size, Vector3(6, 2.7, 6) * size)
	_part(1, GOLD, origin + Vector3.UP * 20.6 * size, Vector3(0.42, 0.62, 0.42) * size)


func _sailboat(origin: Vector3, tint: Color, angle: float) -> void:
	var orientation := Basis(Vector3.UP, angle)
	_part(2, PETROL, origin, Vector3(2.45, 0.95, 6.9), orientation * Basis(Vector3.FORWARD, PI))
	_part(2, IVORY, origin + Vector3.UP * 0.49, Vector3(2.34, 0.20, 6.70), orientation)
	_part(1, PETROL, origin + Vector3.UP * 3.25, Vector3(0.13, 6.2, 0.13))
	var a := origin + orientation * Vector3(0, 0.84, -2.7)
	var b := origin + orientation * Vector3(0, 0.95, 0.0)
	var c := origin + orientation * Vector3(0, 6.0, 0.0)
	var d := origin + orientation * Vector3(0, 1.14, 2.15)
	_sail_face(a, b, c, tint)
	_sail_face(b, d, b.lerp(c, 0.64), IVORY)


func _sail_face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	_track._mesh("Sail", PackedVector3Array([a, c, b, a, b, c]),
		PackedVector3Array([normal, normal, normal, -normal, -normal, -normal]), _track._material(tint.to_html(), tint))


func _red_mesa() -> void:
	for entry: Vector4 in [
		Vector4(-212, 99, 28, 24), Vector4(-243, 58, 41, 37), Vector4(-227, -30, 28, 48),
		Vector4(-168, -55, 38, 30), Vector4(-156, -119, 32, 30), Vector4(-84, -151, 43, 24),
		Vector4(4, -164, 32, 43), Vector4(94, -151, 38, 29), Vector4(181, -104, 46, 37),
		Vector4(222, -28, 25, 48), Vector4(218, 56, 39, 29), Vector4(175, 114, 33, 43),
		Vector4(88, 142, 23, 30), Vector4(-22, 155, 43, 30), Vector4(-119, 146, 28, 26),
		Vector4(21, 52, 25, 22), Vector4(77, 49, 28, 39), Vector4(110, 19, 23, 31),
		Vector4(93, -22, 27, 24), Vector4(-42, -79, 17, 16)
	]:
		_outcrop("SandstoneButte", Vector3(entry.x, -0.04, entry.y), entry.z, minf(28.0, entry.z * 0.64), entry.w, false)
	_service_station(Vector3(-106, 0, 68))
	_windmill(Vector3(-122, 0, 63))
	var cactus := Color("3d6650")
	var sage := Color("5a875c")
	for index in range(180):
		var point := Vector3(_rng.randf_range(-268, 268), 0, _rng.randf_range(-180, 180))
		if not _clear_of_road(point, 13.0) or point.distance_to(Vector3(-106, 0, 68)) < 17.0:
			continue
		var height := _rng.randf_range(1.5, 4.6)
		var span := _rng.randf_range(0.85, 1.4)
		var angle := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		_beam(cactus, point, point + Vector3.UP * height, 0.44, 0.44, 2)
		for side: float in [-1.0, 1.0]:
			var knee := point + angle * Vector3(span * 0.65 * side, height * (0.40 + side * 0.09), 0.0)
			_beam(cactus, point + Vector3.UP * (knee.y - 0.31), knee, 0.3, 0.3, 1)
			_beam(sage, knee, knee + Vector3.UP * height * 0.31, 0.35, 0.35, 2)
		_part(1, GOLD, point + Vector3.UP * (height - 0.04), Vector3(0.15, 0.17, 0.14))
	for index in range(100):
		var point := Vector3(_rng.randf_range(-272, 272), 0, _rng.randf_range(-184, 184))
		if _clear_of_road(point, 11.0):
			var scale := _rng.randf_range(0.55, 2.4)
			_part(2, Color("bd875b"), point + Vector3.UP * scale * 0.18, Vector3(1.6, 0.45, 1.0) * scale, Basis(Vector3.UP, index))
	for location: Vector3 in [Vector3(-129, 0, 112), Vector3(58, 0, 119), Vector3(143, 0, -58),
			Vector3(-108, 0, -44), Vector3(8, 0, 18)]:
		if _clear_of_road(location, 15.0):
			_part(2, Color("ac644e"), location + Vector3.UP * 1.45, Vector3(4.5, 3.3, 3.1), Basis(Vector3.UP, 1.8))


func _service_station(origin: Vector3) -> void:
	_part(0, Color("c08a64"), origin + Vector3(2, 0.03, 4), Vector3(24, 0.17, 17.5))
	_part(0, IVORY, origin + Vector3(0, 1.61, 0), Vector3(13.5, 3.2, 5.9))
	_part(0, RED, origin + Vector3(0, 3.26, 0), Vector3(14, 0.37, 6.25))
	_part(0, TEAL, origin + Vector3(0, 3.16, 6.0), Vector3(14, 0.35, 7.1))
	_part(0, IVORY, origin + Vector3(0, 3.31, 9.54), Vector3(14.0, 0.58, 0.21))
	_part(0, RED, origin + Vector3(0, 3.67, 9.54), Vector3(14.0, 0.15, 0.21))
	_part(0, LAPIS, origin + Vector3(0, 4.10, 0), Vector3(12.1, 1.48, 0.3))
	for side: float in [-1.0, 1.0]:
		_part(0, TEAL, origin + Vector3(side * 6.0, 1.55, 8.9), Vector3(0.27, 3.1, 0.27))
		_part(0, PETROL, origin + Vector3(side * 3.1, 1.65, 2.96), Vector3(2.0, 1.45, 0.1))
		_part(0, RED, origin + Vector3(side * 1.5, 0.65, 7.6), Vector3(0.55, 1.3, 0.45))
		_part(0, IVORY, origin + Vector3(side * 1.5, 1.26, 7.86), Vector3(0.45, 0.40, 0.09))
	_part(0, PETROL, origin + Vector3(0.35, 1.19, 2.99), Vector3(1.13, 2.38, 0.14))
	_part(1, PETROL, origin + Vector3(9.7, 2.45, 8), Vector3(0.24, 4.9, 0.24))
	_part(0, RED, origin + Vector3(9.7, 5.1, 8), Vector3(3.4, 1.82, 0.23), Basis(Vector3.FORWARD, -0.12))
	_label("FUEL", origin + Vector3(9.7, 5.1, 8.14), Basis.IDENTITY, 0.016)
	_label("RED MESA MOTOR STOP", origin + Vector3(0, 4.12, 0.16), Basis.IDENTITY, 0.016)


func _windmill(origin: Vector3) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_beam(PETROL, origin + Vector3(x * 1.85, 0, z * 1.85), origin + Vector3(x * 0.34, 9.3, z * 0.34), 0.18, 0.19)
	for z: float in [-1.0, 1.0]:
		_beam(PETROL, origin + Vector3(-1.5, 2, z * 1.5), origin + Vector3(0.6, 7, z * 0.6), 0.13, 0.13)
		_beam(PETROL, origin + Vector3(1.5, 2, z * 1.5), origin + Vector3(-0.6, 7, z * 0.6), 0.13, 0.13)
	var rotor := origin + Vector3(0, 9.55, 0.65)
	_part(1, RED, rotor, Vector3(0.81, 0.27, 0.81), Basis(Vector3.RIGHT, PI * 0.5))
	for index in range(10):
		var angle := TAU * index / 10.0
		var direction := Vector3(sin(angle), cos(angle), 0)
		_beam(PETROL, rotor + direction * 0.31, rotor + direction * 2.8, 0.12, 0.15)
		_part(0, IVORY, rotor + direction * 2.16, Vector3(0.54, 1.46, 0.18), Basis(Vector3.FORWARD, angle - 0.20))
	_beam(PETROL, rotor - Vector3(0, 0.0, 0.45), rotor - Vector3(0, 0.0, 3.0), 0.14, 0.14)
	_part(0, RED, rotor - Vector3(0, 0, 3.0), Vector3(0.23, 0.92, 1.25))


func _clear_of_road(point: Vector3, margin: float) -> bool:
	point *= _layout_scale
	return point.distance_squared_to(_track.curve.get_closest_point(point)) > margin * margin


func _road_signs() -> void:
	var length: float = _track.track_length
	for index in range(15):
		var frame: Transform3D = _track._local_transform(length * index / 15.0 + 18)
		_part(0, PETROL, frame * Vector3(-10.1, 0.83, 0), Vector3(0.21, 1.66, 0.20), frame.basis)
		_part(0, IVORY, frame * Vector3(-10.1, 1.38, 0.02), Vector3(0.66, 0.83, 0.21), frame.basis)
		_label("%02d" % index, frame * Vector3(-10.1, 1.38, 0.135), frame.basis, 0.008, PETROL)
	for index in range(1, _track.curve.point_count - 1):
		var offset: float = _track.curve.get_closest_offset(_track.curve.get_point_position(index))
		var before: Transform3D = _track._local_transform(offset - 8.0)
		var after: Transform3D = _track._local_transform(offset + 8.0)
		var bend := before.basis.x.dot(-after.basis.z)
		if absf(bend) < 0.29:
			continue
		var direction := signf(bend)
		for marker in range(3):
			var frame: Transform3D = _track._local_transform(offset - 7.0 + marker * 4.25)
			var board := frame.translated_local(Vector3(-direction * 10.6, 1.62, 0))
			_part(0, PETROL, board * Vector3(0, -0.81, 0), Vector3(0.21, 1.62, 0.23), frame.basis)
			_part(0, GOLD, board.origin, Vector3(1.8, 1.0, 0.16), frame.basis)
			_beam(PETROL, board * Vector3(-direction * 0.33, 0.32, 0.09), board * Vector3(direction * 0.35, 0, 0.09), 0.19, 0.12)
			_beam(PETROL, board * Vector3(direction * 0.35, 0, 0.09), board * Vector3(-direction * 0.33, -0.32, 0.09), 0.19, 0.12)


func _label(caption: String, center: Vector3, orientation: Basis, pixel_size: float, tint := IVORY) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 29
	label.pixel_size = pixel_size
	label.modulate = tint
	label.outline_size = 0
	label.transform = Transform3D(orientation, center * _layout_scale)
	_track.add_child(label)
