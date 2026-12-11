extends RefCounted

const PARTS = preload("res://assets/cars/rally_bodywork.gd")
const SIGN_FONT = preload("res://assets/type/BarlowCondensed-BlackItalic.ttf")
const PAVEMENT := Color("505b58")
const GRAVEL := Color("ad9478")
const CREAM := Color("fff0ce")
const TEAL := Color("315c58")
const WOOD := Color("746352")
const ROCK := Color("80776e")
const RIDGE_HEIGHT := 19.2
const RELIEF_AREA := Rect2(-163, 320, 197, 130)
const FORK := Vector2(-60, 333)
const LOOKOUT := Vector2(-46, 391)
const ACCESS := [Vector2(-54, 311.75), Vector2(-54, 320), Vector2(-57, 326), FORK]
const PAVED := [
	FORK, Vector2(-70, 336), Vector2(-90, 342), Vector2(-108, 348),
	Vector2(-119, 352), Vector2(-126, 358), Vector2(-128, 365), Vector2(-126, 372),
	Vector2(-119, 377), Vector2(-107, 379), Vector2(-90, 381), Vector2(-72, 384),
	Vector2(-55, 389), LOOKOUT
]
const ASCENT_GATES := [2, 6, 11]
const ROCK_CUT := [
	FORK, Vector2(-61, 341), Vector2(-61, 352), Vector2(-61, 365),
	Vector2(-61, 375), Vector2(-59, 383), Vector2(-53, 389), LOOKOUT
]
const TURNOUT := [LOOKOUT, Vector2(-34, 392), Vector2(-24, 395)]
const ROUTES := [
	{"points": PAVED, "width": 11.8, "color": PAVEMENT},
	{"points": ROCK_CUT, "width": 7.0, "color": GRAVEL},
	{"points": ACCESS, "width": 14.0, "color": PAVEMENT},
	{"points": TURNOUT, "width": 25.0, "color": PAVEMENT}
]
const PAVED_GRADE := [1.28, 2.32, 4.65, 6.99, 8.56, 9.90, 10.97, 12.02, 13.23, 14.93, 16.84, 18.46, 19.16, RIDGE_HEIGHT]
const ACCESS_GRADE := [0.0, 0.0, 0.44, 1.28]
const GRADED_PATHS := [[ACCESS, ACCESS_GRADE], [PAVED, PAVED_GRADE]]
const PAVED_BLEND_END := 14.75
const OUTCROPS := [
	[Vector2(-70, 352), Vector3(6.2, 3.0, 4.5)],
	[Vector2(-47, 336), Vector3(2.1, 1.2, 2.1)],
	[Vector2(-40, 348), Vector3(5.3, 3.4, 5.0)],
	[Vector2(-55, 356), Vector3(2.6, 1.9, 3.0)],
	[Vector2(-50, 359), Vector3(4.1, 2.3, 4.0)],
	[Vector2(-53, 367), Vector3(5.0, 3.0, 3.6)],
	[Vector2(-47, 370), Vector3(3.3, 2.1, 4.7)],
	[Vector2(-42, 378), Vector3(5.7, 2.6, 4.5)],
	[Vector2(-52, 375), Vector3(4.8, 3.2, 3.3)],
	[Vector2(-71, 366), Vector3(7.0, 3.4, 5.2)],
	[Vector2(-142, 360), Vector3(8.6, 4.0, 7.5)],
	[Vector2(-142, 371), Vector3(11.0, 4.9, 8.2)],
	[Vector2(-135, 381), Vector3(9.2, 3.6, 6.0)],
	[Vector2(-113, 391), Vector3(9.0, 3.9, 6.0)],
	[Vector2(-103, 396), Vector3(8.1, 4.8, 8.0)],
	[Vector2(-88, 395), Vector3(10.5, 3.6, 5.2)],
	[Vector2(-73, 403), Vector3(8.2, 3.0, 6.2)],
	[Vector2(-59, 410), Vector3(7.2, 2.7, 5.6)],
	[Vector2(-52, 416), Vector3(6.0, 3.0, 6.5)],
	[Vector2(-17, 414), Vector3(6.8, 3.2, 5.5)]
]


static func height_offset(point: Vector2) -> float:
	if not RELIEF_AREA.has_point(point):
		return 0.0
	var coast := 450.0 - absf(point.x + 62.0) * (0.775 if point.x < -62.0 else 33.0 / 78.0)
	var landform := smoothstep(-163.0, -134.0, point.x) * (1.0 - smoothstep(-8.0, 34.0, point.x))
	landform *= smoothstep(6.0, 24.0, coast - point.y)
	if landform == 0.0:
		return 0.0

	var run := clampf(point.y - 329.0, 0.0, 56.0)
	var start := minf(run, 15.0)
	var finish := maxf(run - 43.0, 0.0)
	var bluff := RIDGE_HEIGHT * (run - start + start * start / 30.0 - finish * finish / 26.0) / 42.0
	var roughness := 0.16 * sin((point.y - 339.0) * 0.44) + 0.13 * sin((point.y - 339.0) * 0.32 + point.x * 0.36)
	roughness *= smoothstep(340.0, 352.0, point.y) * (1.0 - smoothstep(370.0, 381.0, point.y))
	roughness *= 1.0 - smoothstep(5.0, 14.0, absf(point.x + 61.0))

	var nearest_distance_squared := PAVED_BLEND_END * PAVED_BLEND_END
	var nearest_grade := 0.0
	for path in GRADED_PATHS:
		var points: Array = path[0]
		var grades: Array = path[1]
		for index in range(points.size() - 1):
			var begin: Vector2 = points[index]
			var direction: Vector2 = points[index + 1] - begin
			var progress := clampf((point - begin).dot(direction) / direction.length_squared(), 0.0, 1.0)
			var distance_squared := point.distance_squared_to(begin + progress * direction)
			if distance_squared < nearest_distance_squared:
				nearest_distance_squared = distance_squared
				nearest_grade = lerpf(grades[index], grades[index + 1], progress)
	var paved_influence := 1.0 - smoothstep(7.25, PAVED_BLEND_END, sqrt(nearest_distance_squared))
	paved_influence *= 1.0 - smoothstep(336.0, 347.0, point.y) * smoothstep(-68.0, -59.0, point.x) * (1.0 - smoothstep(354.0, 376.0, point.y))
	return landform * lerpf(bluff + roughness, nearest_grade, paved_influence)


static func build_landmarks(track: Node3D) -> void:
	var landmarks := Node3D.new()
	landmarks.name = "AlderCoastLookout"
	track.add_child(landmarks)
	landmarks.add_to_group("port_alder_landmarks")

	var rng := RandomNumberGenerator.new()
	rng.seed = 41039
	var rock_material := StandardMaterial3D.new()
	rock_material.vertex_color_use_as_albedo = true
	rock_material.vertex_color_is_srgb = true
	rock_material.roughness = 1.0
	for index in OUTCROPS.size():
		var point: Vector2 = OUTCROPS[index][0]
		var size: Vector3 = OUTCROPS[index][1]
		var rock := _outcrop(size, rng, rock_material)
		rock.name = "CoastalOutcrop%02d" % index
		rock.position = Vector3(point.x, track.ground_height(point), point.y)
		rock.rotation.y = rng.randf_range(-PI, PI)
		landmarks.add_child(rock)
		rock.create_trimesh_collision()

	_sign(landmarks, track, Vector2(-43, 321), 2.27, ["COAST LOOKOUT"])
	_sign(landmarks, track, Vector2(-69, 346), 2.8, ["←  GRAVEL", "PAVED  →"])
	_sign(landmarks, track, Vector2(-24, 404.5), PI, ["ALDER SOUND"])
	_barrier(landmarks, track, [
		Vector2(-134, 353), Vector2(-137.5, 359), Vector2(-138.5, 365),
		Vector2(-136.5, 372.5), Vector2(-132, 379)
	])
	_barrier(landmarks, track, [
		Vector2(-35, 407), Vector2(-29, 407.5), Vector2(-23, 408),
		Vector2(-17, 408.5), Vector2(-12, 410)
	])


static func _outcrop(size: Vector3, rng: RandomNumberGenerator, material: Material) -> MeshInstance3D:
	var lower := PackedVector3Array()
	var middle := PackedVector3Array()
	var upper := PackedVector3Array()
	for index in 7:
		var angle := TAU * float(index) / 7.0 + rng.randf_range(-0.12, 0.12)
		var radius := rng.randf_range(0.79, 1.0)
		var edge := Vector3(cos(angle) * size.x * 0.5, 0.0, sin(angle) * size.z * 0.5) * radius
		lower.append(edge * 0.73 + Vector3.DOWN * size.y * 0.46)
		middle.append(edge + Vector3.UP * size.y * rng.randf_range(0.24, 0.48))
		upper.append(edge * 0.57 + Vector3(size.x * 0.08, size.y * rng.randf_range(0.78, 1.0), -size.z * 0.08))
	var crown := Vector3(size.x * 0.08, size.y * 0.97, -size.z * 0.08)
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	builder.set_material(material)
	for index in lower.size():
		var next := (index + 1) % lower.size()
		builder.set_color(ROCK.darkened(rng.randf_range(0.05, 0.23)))
		builder.add_vertex(lower[index])
		builder.add_vertex(lower[next])
		builder.add_vertex(middle[index])
		builder.add_vertex(lower[next])
		builder.add_vertex(middle[next])
		builder.add_vertex(middle[index])
		builder.set_color(ROCK.lightened(rng.randf_range(0.01, 0.20)))
		builder.add_vertex(middle[index])
		builder.add_vertex(middle[next])
		builder.add_vertex(upper[index])
		builder.add_vertex(middle[next])
		builder.add_vertex(upper[next])
		builder.add_vertex(upper[index])
		builder.set_color(ROCK.lightened(rng.randf_range(0.12, 0.29)))
		builder.add_vertex(crown)
		builder.add_vertex(upper[index])
		builder.add_vertex(upper[next])
	builder.generate_normals()
	var rock := MeshInstance3D.new()
	rock.mesh = builder.commit()
	return rock


static func _sign(parent: Node3D, track: Node3D, point: Vector2, yaw: float, lines: Array[String]) -> void:
	var post := Node3D.new()
	post.position = Vector3(point.x, track.ground_height(point), point.y)
	post.rotation.y = yaw
	parent.add_child(post)
	for x: float in [-2.25, 2.25]:
		var leg_point := point + Vector2(cos(yaw), -sin(yaw)) * x
		var foot: float = track.ground_height(leg_point) - post.position.y - 0.12
		var top := 2.98 if lines.size() > 1 else 2.2
		PARTS.block(post, Vector3(x, (top + foot) * 0.5, 0), Vector3(0.22, top - foot, 0.22), WOOD).create_convex_collision()
	for index in lines.size():
		var centre := Vector3(0.0, 1.94 + 0.81 * (lines.size() - 1 - index), 0.0)
		var board := PARTS.block(post, centre, Vector3(5.2, 0.76, 0.20), TEAL)
		board.create_convex_collision()
		var caption := Label3D.new()
		caption.text = lines[index]
		caption.font = SIGN_FONT
		caption.font_size = 64
		caption.pixel_size = 0.010
		caption.modulate = CREAM
		caption.outline_size = 0
		caption.position = centre + Vector3.BACK * 0.106
		post.add_child(caption)


static func _barrier(parent: Node3D, track: Node3D, points: Array[Vector2]) -> void:
	var previous := Vector3.ZERO
	for index in points.size():
		var point := points[index]
		var foot := Vector3(point.x, track.ground_height(point), point.y)
		PARTS.block(parent, foot + Vector3.UP * 0.37, Vector3(0.35, 1.05, 0.35), TEAL).create_convex_collision()
		if index > 0:
			var span := foot - previous
			var rail := PARTS.block(parent, (foot + previous) * 0.5 + Vector3.UP * 0.64, Vector3(0.19, 0.22, span.length()), CREAM)
			rail.basis = Basis.looking_at(span)
			rail.create_convex_collision()
		previous = foot
