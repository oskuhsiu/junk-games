extends RefCounted

const SOUTH_MOUTH := Vector2(352, -108)
const EAST_MOUTH := Vector2(420, -141)
const CENTERLINE := [
	SOUTH_MOUTH, Vector2(352, -118), Vector2(353, -123), Vector2(355, -127),
	Vector2(358, -131), Vector2(362, -134), Vector2(366, -137), Vector2(371, -139),
	Vector2(376, -140), Vector2(382, -141), EAST_MOUTH
]
const ROUTES := [{"points": CENTERLINE, "width": 13.6, "color": Color("bd9d70")}]
const CUT_AREA := Rect2(336, -157, 75, 39.5)
const FLOOR_DEPTH := 3.8
const FLOOR_HALF_WIDTH := 6.2
const BANK_HALF_WIDTH := 14.6
const SIGN_FONT := preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const INK := Color("294c53")
const OCHRE := Color("ecc06e")
const BANK_STONES := [
	[Vector2(342.5, -128), Vector3(2.2, 1.4, 3.8)],
	[Vector2(346, -136), Vector3(3.3, 1.8, 3.2)],
	[Vector2(351, -142), Vector3(3.8, 2.2, 2.6)],
	[Vector2(360, -148), Vector3(4.2, 2.5, 3.3)],
	[Vector2(372, -150.5), Vector3(4.0, 2.1, 3.0)],
	[Vector2(385, -152), Vector3(4.8, 2.4, 3.2)],
	[Vector2(398, -151.5), Vector3(3.7, 1.9, 3.0)],
	[Vector2(365, -122), Vector3(2.8, 1.7, 3.1)],
	[Vector2(371, -128), Vector3(4.0, 2.6, 3.0)],
	[Vector2(381, -130.5), Vector3(4.3, 2.3, 3.1)],
	[Vector2(391, -129.5), Vector3(3.1, 1.6, 2.6)],
	[Vector2(402, -131), Vector3(3.6, 2.1, 2.8)]
]
const STONE_COLORS := [Color("947456"), Color("aa8765"), Color("c3a784"), Color("7b6e60")]


static func height_offset(point: Vector2) -> float:
	if not CUT_AREA.has_point(point):
		return 0.0
	var closest := _closest_route_point(point)
	var cross_section := 1.0 - smoothstep(FLOOR_HALF_WIDTH, BANK_HALF_WIDTH, point.distance_to(closest))
	var south_ramp := minf(smoothstep(117.5, 137.5, -closest.y), smoothstep(117.5, 124.0, -point.y))
	var east_ramp := 1.0 - smoothstep(389.0, 411.0, closest.x)
	return -FLOOR_DEPTH * cross_section * minf(south_ramp, east_ramp)


static func _closest_route_point(point: Vector2) -> Vector2:
	var closest: Vector2 = CENTERLINE[0]
	var distance_squared := INF
	for index in range(1, CENTERLINE.size()):
		var projected := Geometry2D.get_closest_point_to_segment(point, CENTERLINE[index - 1], CENTERLINE[index])
		var separation := point.distance_squared_to(projected)
		if separation < distance_squared:
			closest = projected
			distance_squared = separation
	return closest


static func build_landmarks(track: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7362
	var dark: Material = track._material("alder_gully_ink", INK)
	var ochre: Material = track._material("alder_gully_ochre", OCHRE)
	for side: float in [-1.0, 1.0]:
		_build_sign(track, SOUTH_MOUTH + Vector2(side * 9.8, -11.6), -side * 0.67, dark, ochre)
		_build_sign(track, EAST_MOUTH + Vector2(-11.6, side * 9.8), PI * 0.5 + side * 0.67, dark, ochre)
	for index in BANK_STONES.size():
		var point: Vector2 = BANK_STONES[index][0]
		var size: Vector3 = BANK_STONES[index][1]
		_build_stone(track, point, size, STONE_COLORS[index % STONE_COLORS.size()], rng)
		var outward := _closest_route_point(point).direction_to(point)
		_build_stone(track, point + outward * 2.3 + Vector2(0.8, 0), size * 0.54, STONE_COLORS[(index + 2) % STONE_COLORS.size()], rng)


static func _build_sign(track: Node3D, point: Vector2, yaw: float, dark: Material, ochre: Material) -> void:
	var signpost := StaticBody3D.new()
	signpost.name = "DryGullySign"
	signpost.position = Vector3(point.x, track.ground_height(point), point.y)
	signpost.rotation.y = yaw
	track.add_child(signpost)
	signpost.add_to_group("port_alder_landmarks")
	_sign_part(signpost, Vector3(0.23, 2.96, 0.23), Vector3.UP * 1.40, dark)
	_sign_part(signpost, Vector3(4.4, 1.15, 0.16), Vector3.UP * 2.58, ochre)
	for face: float in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "DRY GULLY"
		label.font = SIGN_FONT
		label.font_size = 64
		label.pixel_size = 0.0135
		label.position = Vector3(0, 2.58, face * 0.088)
		label.rotation.y = 0.0 if face > 0.0 else PI
		label.modulate = INK
		label.outline_size = 0
		label.shaded = true
		signpost.add_child(label)


static func _sign_part(signpost: StaticBody3D, size: Vector3, center: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var art := MeshInstance3D.new()
	art.mesh = box
	art.material_override = material
	art.position = center
	signpost.add_child(art)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	signpost.add_child(collider)


static func _build_stone(track: Node3D, point: Vector2, size: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var base := PackedVector3Array()
	var top := PackedVector3Array()
	for index in 6:
		var angle := -TAU * index / 6.0 + rng.randf_range(-0.13, 0.13)
		var radius := rng.randf_range(0.41, 0.53)
		var direction := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		base.append((direction + Vector3.DOWN * 0.76) * size)
		top.append((direction * rng.randf_range(0.55, 0.83) + Vector3.UP * rng.randf_range(0.37, 0.58)) * size)
	var crest := Vector3(rng.randf_range(-0.14, 0.14), 0.72, rng.randf_range(-0.17, 0.17)) * size
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for index in base.size():
		var next := (index + 1) % base.size()
		track._quad(vertices, normals, base[index], base[next], top[next], top[index])
		var normal := (top[index] - crest).cross(top[next] - crest).normalized()
		vertices.append_array(PackedVector3Array([crest, top[next], top[index]]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
	var stone: MeshInstance3D = track._mesh("DryGullyBankStone", vertices, normals, track._material(color.to_html(), color))
	stone.position = Vector3(point.x, track.ground_height(point), point.y)
	stone.rotation.y = rng.randf_range(0.0, TAU)
	stone.create_convex_collision(true, false)
